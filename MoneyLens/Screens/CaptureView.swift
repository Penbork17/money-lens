import SwiftData
import SwiftUI
import UIKit
import CoreImage

struct CaptureView: View {
    @Environment(\.modelContext) private var context

    private let camera = CameraCaptureService()
    private let importer = PhotoLibraryImportService()
    private let detector = VisionRectangleDetector()
    private let corrector = CIPerspectiveCorrector()
    private let recognizer = VisionTextRecognizer()
    private let imageStore = ImageStore()

    @State private var status: CaptureStatus = .idle
    @State private var errorMessage: String?
    @State private var reviewReceipt: Receipt?
    @State private var showReview = false
    @State private var recoveryImageFilename: String?
    @State private var showRecovery = false

    enum CaptureStatus: Equatable {
        case idle
        case processing
        case failed
    }

    var body: some View {
        VStack(spacing: Theme.space(3)) {
            Text("Capture")
                .font(Jost.title(size: 28))
                .foregroundColor(Theme.color.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, Theme.space(2))

            Text("Scan a receipt to turn it into categorized spending.")
                .font(Jost.body(size: 17))
                .foregroundColor(Theme.color.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)

            VStack(spacing: Theme.space(2)) {
                Button(action: takePhoto) {
                    Label("Take Photo", systemImage: "camera")
                        .font(Jost.body(size: 17))
                        .foregroundColor(Theme.color.base)
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .background(Theme.color.ink)
                        .cornerRadius(Theme.radius)
                }
                .disabled(status == .processing)

                Button(action: importPhoto) {
                    Label("Import from Library", systemImage: "photo.on.rectangle")
                        .font(Jost.body(size: 17))
                        .foregroundColor(Theme.color.ink)
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .background(Theme.color.base)
                        .cornerRadius(Theme.radius)
                        .overlay(
                            RoundedRectangle(cornerRadius: Theme.radius)
                                .stroke(Theme.color.ink, lineWidth: 2)
                        )
                }
                .disabled(status == .processing)
            }

            statusView
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            Spacer(minLength: 0)
        }
        .padding(.horizontal, Theme.space(2))
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Theme.color.base)
        .scrollContentBackground(.hidden)
        .navigationDestination(isPresented: $showReview) {
            if let receipt = reviewReceipt {
                ReviewView(receipt: receipt)
            }
        }
        .sheet(isPresented: $showRecovery, onDismiss: discardRecoveryImageIfUnused) {
            ManualEntryView(
                isRecovery: true,
                onRetake: { showRecovery = false },
                attachedImageFilename: recoveryImageFilename
            )
        }
    }

    @ViewBuilder
    private var statusView: some View {
        switch status {
        case .idle:
            VStack(spacing: Theme.space(1)) {
                Image(systemName: "doc.viewfinder")
                    .font(.system(size: 40))
                    .foregroundColor(Theme.color.ink.opacity(0.5))
                Text("One photo, one scan. The receipt appears in Review for correction.")
                    .font(Jost.body(size: 17))
                    .foregroundColor(Theme.color.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding(.top, Theme.space(4))
            .accessibilityElement(children: .combine)

        case .processing:
            VStack(spacing: Theme.space(2)) {
                ProgressView()
                    .tint(Theme.color.ink)
                Text("Reading receipt…")
                    .font(Jost.body(size: 17))
                    .foregroundColor(Theme.color.secondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

        case .failed:
            VStack(spacing: Theme.space(2)) {
                Label("Couldn't capture that one.", systemImage: "exclamationmark.triangle")
                    .font(Jost.body(size: 17))
                    .foregroundColor(Theme.color.ink)
                Text(errorMessage ?? "Something went wrong.")
                    .font(Jost.body(size: 17))
                    .foregroundColor(Theme.color.secondary)
                    .multilineTextAlignment(.center)
                Button("Try Again", action: { status = .idle })
                    .font(Jost.body(size: 17))
                    .foregroundColor(Theme.color.ink)
                    .frame(minHeight: 44)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func takePhoto() {
        guard status != .processing else { return }
        status = .processing
        Task {
            do {
                let image = try await camera.captureSingleImage()
                process(image)
            } catch {
                resetAfter(error)
            }
        }
    }

    private func importPhoto() {
        guard status != .processing else { return }
        status = .processing
        Task {
            do {
                let image = try await importer.importSingleImage()
                process(image)
            } catch {
                resetAfter(error)
            }
        }
    }

    @MainActor
    private func resetAfter(_ error: Error) {
        if Self.isCancellation(error) {
            status = .idle
            return
        }
        errorMessage = error.localizedDescription
        status = .failed
    }

    private static func isCancellation(_ error: Error) -> Bool {
        if case .cancelled = error as? CameraCaptureError { return true }
        if case .cancelled = error as? PhotoLibraryImportError { return true }
        return false
    }

    @MainActor
    private func process(_ image: UIImage) {
        Task {
            do {
                guard let input = CIImage(image: image) else { throw CapturePipelineError.imageConversion }
                var ciImage = input
                if let quad = try await detector.detect(in: input) {
                    ciImage = try corrector.correct(input, quadrilateral: quad)
                }
                guard let cgImage = CIContext().createCGImage(ciImage, from: ciImage.extent) else {
                    throw CapturePipelineError.imageConversion
                }
                let lines = try await recognizer.recognizeText(in: cgImage)
                let currency = AppSettings.shared.defaultCurrencyCode
                let parsed = try RegexReceiptParser(currencyCode: currency).parse(lines: lines)

                let filename = "\(UUID().uuidString).jpg"
                try imageStore.save(UIImage(cgImage: cgImage), filename: filename)

                // Never record money we could not read. Hold the image for
                // recovery, but persist no receipt until the parse yields a total.
                guard let total = parsed.total else {
                    recoveryImageFilename = filename
                    status = .idle
                    showRecovery = true
                    return
                }

                let receipt = makeReceipt(
                    from: parsed,
                    total: total,
                    rawText: lines.joined(separator: "\n"),
                    imageFilename: filename,
                    currencyCode: currency
                )
                context.insert(receipt)
                try context.save()

                status = .idle
                reviewReceipt = receipt
                showReview = true
            } catch is CapturePipelineError {
                errorMessage = "Could not read that image. Try again or use a receipt with clear text."
                status = .failed
            } catch {
                errorMessage = error.localizedDescription
                status = .failed
            }
        }
    }

    private func discardRecoveryImageIfUnused() {
        guard let filename = recoveryImageFilename else { return }
        defer { recoveryImageFilename = nil }
        let referenced = ((try? context.fetch(FetchDescriptor<Receipt>())) ?? [])
            .contains { $0.imageFilename == filename }
        if !referenced {
            try? imageStore.delete(filename: filename)
        }
    }

    private func makeReceipt(from parsed: ParsedReceipt, total: Decimal, rawText: String, imageFilename: String, currencyCode: String) -> Receipt {
        let overrides = (try? context.fetch(FetchDescriptor<Override>())) ?? []
        let categories = (try? context.fetch(FetchDescriptor<Category>())) ?? []
        let classifier = ClassifierService(
            classifier: CoreMLItemClassifier.loadFromBundle() ?? FallbackItemClassifier(),
            overrides: overrides,
            categories: categories
        )
        let lineItems = parsed.lines.map { line in
            LineItem(
                name: line.name,
                quantity: line.quantity,
                unitPrice: line.unitPrice,
                category: classifier.category(for: line.name)
            )
        }
        // Non-itemized receipts carry one receipt-level category; itemized ones
        // derive their dashboard totals from line-item categories.
        let receiptCategory = lineItems.isEmpty
            ? parsed.merchant.flatMap { classifier.category(for: $0) }
            : nil
        return Receipt(
            merchant: parsed.merchant ?? "",
            total: total,
            currencyCode: currencyCode,
            receiptCategory: receiptCategory,
            imageFilename: imageFilename,
            rawText: rawText,
            lineItems: lineItems
        )
    }
}

enum CapturePipelineError: Error {
    case imageConversion
}
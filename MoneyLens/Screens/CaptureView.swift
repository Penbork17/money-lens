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
        .sheet(isPresented: $showRecovery) {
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
                try imageStore.save(image, filename: filename)

                let receipt = makeReceipt(from: parsed, rawText: lines.joined(separator: "\n"), imageFilename: filename, currencyCode: currency)
                context.insert(receipt)
                try context.save()

                status = .idle
                if parsed.total == nil {
                    recoveryImageFilename = filename
                    showRecovery = true
                } else {
                    reviewReceipt = receipt
                    showReview = true
                }
            } catch is CapturePipelineError {
                errorMessage = "Could not read that image. Try again or use a receipt with clear text."
                status = .failed
            } catch {
                errorMessage = error.localizedDescription
                status = .failed
            }
        }
    }

    private func makeReceipt(from parsed: ParsedReceipt, rawText: String, imageFilename: String, currencyCode: String) -> Receipt {
        let overrides = (try? context.fetch(FetchDescriptor<Override>())) ?? []
        let classifier = ClassifierService(
            classifier: CoreMLItemClassifier.loadFromBundle() ?? FallbackItemClassifier(),
            overrides: overrides
        )
        let categories = (try? context.fetch(FetchDescriptor<Category>())) ?? []
        let lineItems = parsed.lines.compactMap { line -> LineItem? in
            let category = categories.first(where: { $0.builtInID == classifier.category(for: line.name) })
            return LineItem(
                name: line.name,
                quantity: line.quantity,
                unitPrice: line.unitPrice,
                category: category
            )
        }
        return Receipt(
            merchant: "",
            total: parsed.total ?? 0,
            currencyCode: currencyCode,
            imageFilename: imageFilename,
            rawText: rawText,
            lineItems: lineItems
        )
    }
}

enum CapturePipelineError: Error {
    case imageConversion
}
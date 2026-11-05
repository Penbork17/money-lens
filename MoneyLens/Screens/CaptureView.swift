import SwiftData
import SwiftUI
import UIKit
import PhotosUI
import CoreImage

struct CaptureView: View {
    @Environment(\.modelContext) private var context

    private let detector = VisionRectangleDetector()
    private let corrector = CIPerspectiveCorrector()
    private let recognizer = VisionTextRecognizer()
    private let enhancer = CoreImageEnhancer()
    private let ciContext = CIContext(options: [.cacheIntermediates: false])
    private let imageStore = ImageStore()

    @State private var status: CaptureStatus = .idle
    @State private var errorMessage: String?
    @State private var reviewReceipt: Receipt?
    @State private var showReview = false
    @State private var recoveryImageFilename: String?
    @State private var showRecovery = false
    @State private var showCamera = false
    @State private var showLibrary = false
    @State private var libraryItem: PhotosPickerItem?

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
        .fullScreenCover(isPresented: $showCamera) {
            DocumentScanner { image in
                showCamera = false
                guard let image else { return }
                status = .processing
                process(image, isScanned: true)
            }
            .ignoresSafeArea()
        }
        .photosPicker(isPresented: $showLibrary, selection: $libraryItem, matching: .images)
        .onChange(of: libraryItem) { _, item in
            guard let item else { return }
            libraryItem = nil
            status = .processing
            Task {
                guard
                    let data = try? await item.loadTransferable(type: Data.self),
                    let image = UIImage(data: data)
                else {
                    resetAfter(CapturePipelineError.imageConversion)
                    return
                }
                process(image)
            }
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
        guard DocumentScanner.isSupported else {
            errorMessage = "Scanning a document is not available on this device."
            status = .failed
            return
        }
        showCamera = true
    }

    private func importPhoto() {
        guard status != .processing else { return }
        libraryItem = nil
        showLibrary = true
    }

    @MainActor
    private func resetAfter(_ error: Error) {
        errorMessage = error.localizedDescription
        status = .failed
    }

    @MainActor
    private func process(_ image: UIImage, isScanned: Bool = false) {
        Task {
            do {
                guard let input = CIImage(image: image) else { throw CapturePipelineError.imageConversion }
                let currency = AppSettings.shared.defaultCurrencyCode
                let parser = RegexReceiptParser(currencyCode: currency)

                // A scanned page is already cropped and deskewed. A library photo
                // is not, so try a perspective-corrected copy first, then the
                // original — the pass that reads a total (or the most text) wins.
                var candidates: [CIImage] = [input]
                if !isScanned,
                   let quad = try await detector.detect(in: input),
                   let corrected = try? corrector.correct(input, quadrilateral: quad) {
                    candidates.insert(corrected, at: 0)
                }

                var best: (lines: [String], parsed: ParsedReceipt, colorImage: CGImage)?
                for candidate in candidates {
                    guard let colorImage = ciContext.createCGImage(candidate, from: candidate.extent) else { continue }
                    // OCR reads the high-contrast gray copy first and falls back
                    // to the raw color image if the enhanced pass finds no total.
                    let ocrInputs = [enhancer.enhance(candidate), candidate].compactMap { $0 }
                    for ocrInput in ocrInputs {
                        guard let cgImage = ciContext.createCGImage(ocrInput, from: ocrInput.extent) else { continue }
                        let lines = try await recognizer.recognizeText(in: cgImage)
                        let parsed = try parser.parse(lines: lines)
                        if best == nil || parsed.total != nil || lines.count > best!.lines.count {
                            best = (lines, parsed, colorImage)
                        }
                        if parsed.total != nil { break }
                    }
                    if best?.parsed.total != nil { break }
                }
                guard let (lines, parsed, colorImage) = best else {
                    throw CapturePipelineError.imageConversion
                }

                let filename = "\(UUID().uuidString).jpg"
                try imageStore.save(UIImage(cgImage: colorImage), filename: filename)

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
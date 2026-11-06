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
    @State private var showManual = false
    @State private var libraryItem: PhotosPickerItem?

    enum CaptureStatus: Equatable {
        case idle
        case processing
        case failed
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.space(3)) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Scan a receipt")
                        .font(Jost.title())
                        .foregroundStyle(Theme.color.ink)
                        .accessibilityAddTraits(.isHeader)
                    Text("Snap it and every item gets sorted into a category for you.")
                        .font(Jost.body(size: 15))
                        .foregroundStyle(Theme.color.secondary)
                }
                .padding(.top, Theme.space(1))

                statusCard

                VStack(spacing: 12) {
                    Button(action: takePhoto) {
                        Label("Scan with camera", systemImage: "camera.viewfinder")
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    .accessibilityIdentifier("Take Photo")

                    Button(action: importPhoto) {
                        Label("Choose from Photos", systemImage: "photo.on.rectangle")
                    }
                    .buttonStyle(SecondaryButtonStyle())
                    .accessibilityIdentifier("Import from Library")

                    Button { showManual = true } label: {
                        Text("No receipt? Type it in")
                            .font(Jost.headline(size: 15))
                            .foregroundStyle(Theme.color.ink)
                            .underline()
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                }
                .disabled(status == .processing)

                tips
            }
            .padding(.horizontal, Theme.space(2))
            .padding(.bottom, Theme.space(4))
        }
        .themedBackground()
        .statusBarBacking()
        .navigationDestination(isPresented: $showReview) {
            if let receipt = reviewReceipt {
                ReviewView(receipt: receipt)
            }
        }
        .sheet(isPresented: $showRecovery, onDismiss: discardRecoveryImageIfUnused) {
            NavigationStack {
                ManualEntryView(
                    isRecovery: true,
                    onRetake: { showRecovery = false },
                    attachedImageFilename: recoveryImageFilename
                )
            }
        }
        .sheet(isPresented: $showManual) {
            NavigationStack { ManualEntryView() }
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
    private var statusCard: some View {
        switch status {
        case .idle:
            ReceiptIllustration()
                .frame(maxWidth: .infinity)
                .frame(height: 220)
                .background(Theme.color.surface, in: RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
                .accessibilityHidden(true)

        case .processing:
            VStack(spacing: Theme.space(2)) {
                ScanningLens()
                    .frame(width: 96, height: 96)
                Text("Reading your receipt…")
                    .font(Jost.headline())
                    .foregroundStyle(Theme.color.ink)
                Text("Finding the store, the items and the total.")
                    .font(Jost.body(size: 15))
                    .foregroundStyle(Theme.color.secondary)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity, minHeight: 220)
            .background(Theme.color.surface, in: RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
            .accessibilityElement(children: .combine)

        case .failed:
            VStack(spacing: 12) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 30))
                    .foregroundStyle(Theme.color.warning)
                Text("Couldn't read that one")
                    .font(Jost.headline())
                    .foregroundStyle(Theme.color.ink)
                Text(errorMessage ?? "Something went wrong.")
                    .font(Jost.body(size: 15))
                    .foregroundStyle(Theme.color.secondary)
                    .multilineTextAlignment(.center)
                Button("Try again") { status = .idle }
                    .font(Jost.headline(size: 15))
                    .foregroundStyle(Theme.color.ink)
                    .frame(minHeight: 44)
            }
            .padding(Theme.space(3))
            .frame(maxWidth: .infinity, minHeight: 220)
            .background(Theme.color.warningFill, in: RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
        }
    }

    private var tips: some View {
        VStack(alignment: .leading, spacing: Theme.space(1)) {
            SectionTitle(text: "For the best scan")
            Card {
                VStack(alignment: .leading, spacing: 14) {
                    tip("sun.max", "Good light, flat surface, whole receipt in frame.")
                    tip("scissors", "Long grocery receipt? Fold it, or scan the items part.")
                    tip("storefront", "Works with SM, Puregold, Robinsons, 7-Eleven, Mercury Drug, Jollibee, Petron and more.")
                    tip("lock", "Everything stays on your phone. Nothing is uploaded.")
                }
            }
        }
    }

    private func tip(_ symbol: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Theme.color.accent)
                .frame(width: 24)
                .accessibilityHidden(true)
            Text(text)
                .font(Jost.body(size: 15))
                .foregroundStyle(Theme.color.ink)
                .fixedSize(horizontal: false, vertical: true)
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
                let learned = ((try? context.fetch(FetchDescriptor<LearnedStore>())) ?? []).map(\.merchant)
                let parser = RegexReceiptParser(currencyCode: currency, learnedStores: learned)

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
        let history = PurchaseHistory(receipts: (try? context.fetch(FetchDescriptor<Receipt>())) ?? [])
        let classifier = ClassifierService(
            classifier: CoreMLItemClassifier.loadFromBundle() ?? FallbackItemClassifier(),
            overrides: overrides,
            categories: categories,
            store: parsed.store,
            merchant: parsed.merchant,
            names: NameChooser(history: history)
        )
        let lineItems = parsed.lines.map { line in
            let resolved = classifier.resolve(line.name, printed: line.printedText, unitPrice: line.unitPrice)
            return LineItem(
                name: resolved.displayName ?? line.name,
                quantity: line.quantity,
                unitPrice: line.unitPrice,
                category: resolved.category,
                printedName: line.name,
                needsReview: resolved.needsReview,
                receiptText: line.printedText,
                nameIsGuess: resolved.nameIsGuess,
                nameSuggestions: resolved.suggestions
            )
        }
        // Non-itemized receipts carry one receipt-level category; itemized ones
        // derive their dashboard totals from line-item categories.
        let receiptCategory = lineItems.isEmpty
            ? classifier.receiptCategory(merchant: parsed.merchant)
            : nil
        let receipt = Receipt(
            merchant: parsed.merchant ?? "",
            total: total,
            currencyCode: currencyCode,
            receiptCategory: receiptCategory,
            imageFilename: imageFilename,
            rawText: rawText,
            lineItems: lineItems
        )
        receipt.storeKind = parsed.store?.kind.rawValue
        return receipt
    }
}

enum CapturePipelineError: Error {
    case imageConversion
}
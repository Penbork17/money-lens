import CoreImage
import CoreGraphics

/// Photo → text lines → parsed receipt. Shared by the Scan screen and the
/// benchmark tests, so what is measured is exactly what ships.
struct ReceiptScanner {
    struct Result {
        let lines: [String]
        let parsed: ParsedReceipt
        /// The (possibly perspective-corrected) colour image to keep.
        let colorImage: CGImage
    }

    var detector: QuadrilateralDetecting = VisionRectangleDetector()
    var corrector: PerspectiveCorrecting = CIPerspectiveCorrector()
    var recognizer: TextRecognizing = VisionTextRecognizer()
    var enhancer: ImageEnhancing = CoreImageEnhancer()
    private let ciContext = CIContext(options: [.cacheIntermediates: false])

    /// - Parameter isScanned: the image came from the document scanner, so it
    ///   is already cropped and deskewed.
    func scan(_ input: CIImage, isScanned: Bool, parser: ReceiptParsing) async throws -> Result? {
        // A library photo is not deskewed, so try a perspective-corrected copy
        // first, then the original. The pass that reads a total (or the most
        // text) wins.
        var candidates: [CIImage] = [input]
        if !isScanned,
           let quad = try await detector.detect(in: input),
           let corrected = try? corrector.correct(input, quadrilateral: quad) {
            candidates.insert(corrected, at: 0)
        }

        var best: Result?
        for candidate in candidates {
            guard let colorImage = ciContext.createCGImage(candidate, from: candidate.extent) else { continue }
            // OCR reads the high-contrast gray copy first and falls back to the
            // raw colour image if the enhanced pass finds no total.
            let readable = Self.upscaledForOCR(candidate)
            for ocrInput in [enhancer.enhance(readable), readable].compactMap({ $0 }) {
                guard let cgImage = ciContext.createCGImage(ocrInput, from: ocrInput.extent) else { continue }
                let lines = try await recognizer.recognizeText(in: cgImage)
                let parsed = try parser.parse(lines: lines)
                if best == nil || parsed.total != nil || lines.count > best!.lines.count {
                    best = Result(lines: lines, parsed: parsed, colorImage: colorImage)
                }
                if parsed.total != nil { return best }
            }
        }
        return best
    }

    /// Vision misreads small text: receipt glyphs under ~20 px tall come back
    /// garbled or not at all. Enlarge narrow images (screenshots, shared
    /// photos, low-res imports) so the receipt is at least `minWidth` wide.
    /// Camera scans are already wider and pass through unchanged.
    static let minWidth: CGFloat = 1600

    static func upscaledForOCR(_ image: CIImage) -> CIImage {
        let width = image.extent.width
        guard width > 0, width < minWidth else { return image }
        let scale = min(minWidth / width, 6)
        let filter = CIFilter(name: "CILanczosScaleTransform")
        filter?.setValue(image, forKey: kCIInputImageKey)
        filter?.setValue(scale, forKey: kCIInputScaleKey)
        filter?.setValue(1.0, forKey: kCIInputAspectRatioKey)
        return filter?.outputImage ?? image
    }
}

import CoreGraphics
import Vision

protocol TextRecognizing {
    func recognizeText(in image: CGImage) async throws -> [String]
}

struct VisionTextRecognizer: TextRecognizing {
    func recognizeText(in image: CGImage) async throws -> [String] {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = true
        try VNImageRequestHandler(cgImage: image, options: [:]).perform([request])

        // Vision's origin is bottom-left, so larger y is higher on the page.
        let observations = (request.results ?? []).sorted {
            $0.boundingBox.midY == $1.boundingBox.midY
                ? $0.boundingBox.minX < $1.boundingBox.minX
                : $0.boundingBox.midY > $1.boundingBox.midY
        }
        return observations.compactMap { $0.topCandidates(1).first?.string }
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }
}

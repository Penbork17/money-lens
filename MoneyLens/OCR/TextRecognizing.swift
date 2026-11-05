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
        // Bias the language model toward the brands/product words real receipts
        // carry, so it stops substituting plausible-but-wrong English words.
        request.customWords = ReceiptLexicon.words
        // Only pass languages Vision actually supports; unsupported codes make
        // the request throw on some OS versions, which would fail every scan.
        let supported = (try? request.supportedRecognitionLanguages()) ?? []
        let preferred = ["en-US", "en-PH"].filter { supported.contains($0) }
        if !preferred.isEmpty {
            request.recognitionLanguages = preferred
        }
        try VNImageRequestHandler(cgImage: image, options: [:]).perform([request])

        // Vision's origin is bottom-left, so larger y is higher on the page.
        // Drop very low-confidence detections up front — they are usually noise
        // (specks, edges) that would corrupt the row reconstruction.
        let observations = (request.results ?? [])
            .filter { ($0.topCandidates(1).first?.confidence ?? 0) >= 0.2 }
            .sorted {
                $0.boundingBox.midY == $1.boundingBox.midY
                    ? $0.boundingBox.minX < $1.boundingBox.minX
                    : $0.boundingBox.midY > $1.boundingBox.midY
            }

        // Merge observations that share a visual row (a label on the left and a
        // right-aligned amount on the right) into one line, so the parser can pair
        // them. Vision reports these as separate observations otherwise. Compare
        // against the row's accumulated span, not just its first box, so a tall
        // row still absorbs all of its columns.
        var rows: [[VNRecognizedTextObservation]] = []
        var rowBoxes: [CGRect] = []
        for observation in observations {
            if let index = rows.indices.last, Self.sameRow(rowBoxes[index], observation.boundingBox) {
                rows[index].append(observation)
                rowBoxes[index] = rowBoxes[index].union(observation.boundingBox)
            } else {
                rows.append([observation])
                rowBoxes.append(observation.boundingBox)
            }
        }

        return rows
            .map { row in
                row.sorted { $0.boundingBox.minX < $1.boundingBox.minX }
                    .compactMap { $0.topCandidates(1).first?.string }
                    .joined(separator: " ")
                    .trimmingCharacters(in: .whitespacesAndNewlines)
            }
            .filter { !$0.isEmpty }
    }

    private static func sameRow(_ a: CGRect, _ b: CGRect) -> Bool {
        let overlap = min(a.maxY, b.maxY) - max(a.minY, b.minY)
        let minHeight = min(a.height, b.height)
        guard minHeight > 0 else { return false }
        return overlap > minHeight * 0.5
    }
}

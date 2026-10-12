import CoreGraphics
import CoreImage
import Vision

struct Quadrilateral {
    let topLeft: CGPoint
    let topRight: CGPoint
    let bottomRight: CGPoint
    let bottomLeft: CGPoint
}

protocol QuadrilateralDetecting {
    func detect(in image: CIImage) async throws -> Quadrilateral?
}

struct VisionRectangleDetector: QuadrilateralDetecting {
    func detect(in image: CIImage) async throws -> Quadrilateral? {
        let request = VNDetectRectanglesRequest()
        request.maximumObservations = 1
        request.minimumConfidence = 0.5
        request.minimumSize = 0.1
        request.minimumAspectRatio = 0.0
        request.quadratureTolerance = 45

        try VNImageRequestHandler(ciImage: image, options: [:]).perform([request])

        guard let best = (request.results ?? []).max(by: { area($0) < area($1) }) else {
            return nil
        }

        // Vision's normalized coords share CIImage's bottom-left origin, so scaled
        // by the extent they map straight onto image space.
        let extent = image.extent
        func map(_ p: CGPoint) -> CGPoint {
            CGPoint(x: extent.minX + p.x * extent.width,
                    y: extent.minY + p.y * extent.height)
        }

        return Quadrilateral(topLeft: map(best.topLeft),
                             topRight: map(best.topRight),
                             bottomRight: map(best.bottomRight),
                             bottomLeft: map(best.bottomLeft))
    }

    private func area(_ observation: VNRectangleObservation) -> CGFloat {
        let points = [observation.topLeft, observation.topRight,
                      observation.bottomRight, observation.bottomLeft]
        var sum: CGFloat = 0
        for i in points.indices {
            let a = points[i]
            let b = points[(i + 1) % points.count]
            sum += a.x * b.y - b.x * a.y
        }
        return abs(sum) / 2
    }
}

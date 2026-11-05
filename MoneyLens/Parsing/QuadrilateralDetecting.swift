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
        // Quadrature tolerance 45 (the old value) let near-parallelogram
        // background edges through, which is what warped the saved image. 25
        // keeps genuine pages while rejecting skewed non-rectangles.
        let request = VNDetectRectanglesRequest()
        request.maximumObservations = 1
        request.minimumConfidence = 0.5
        request.minimumSize = 0.1
        request.minimumAspectRatio = 0.0
        request.quadratureTolerance = 25

        let handler = VNImageRequestHandler(ciImage: image, options: [:])
        guard (try? handler.perform([request])) != nil,
              let best = (request.results ?? []).max(by: { area($0) < area($1) }),
              let quad = quadrilateral(from: best, extent: image.extent) else {
            return nil
        }
        return quad
    }

    /// Vision's normalized coords share CIImage's bottom-left origin. Reject quads
    /// that cover too little (stray edge), nearly the whole frame (no useful
    /// correction), or are too elongated to be a page — so a detector misfire
    /// falls through to no-correction instead of warping the image.
    private func quadrilateral(from observation: VNRectangleObservation, extent: CGRect) -> Quadrilateral? {
        let coverage = area(observation)
        guard coverage >= 0.15, coverage <= 0.95 else { return nil }
        let width = hypot(observation.topRight.x - observation.topLeft.x,
                          observation.topRight.y - observation.topLeft.y)
        let height = hypot(observation.bottomLeft.x - observation.topLeft.x,
                           observation.bottomLeft.y - observation.topLeft.y)
        guard width > 0, height > 0, max(width, height) / min(width, height) <= 4 else { return nil }

        func map(_ p: CGPoint) -> CGPoint {
            CGPoint(x: extent.minX + p.x * extent.width,
                    y: extent.minY + p.y * extent.height)
        }
        return Quadrilateral(topLeft: map(observation.topLeft),
                             topRight: map(observation.topRight),
                             bottomRight: map(observation.bottomRight),
                             bottomLeft: map(observation.bottomLeft))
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

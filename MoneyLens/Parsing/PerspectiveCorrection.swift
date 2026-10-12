import CoreImage
import CoreImage.CIFilterBuiltins

enum PerspectiveCorrectionError: Error {
    case correctionFailed
}

protocol PerspectiveCorrecting {
    func correct(_ image: CIImage, quadrilateral: Quadrilateral) throws -> CIImage
}

struct CIPerspectiveCorrector: PerspectiveCorrecting {
    func correct(_ image: CIImage, quadrilateral: Quadrilateral) throws -> CIImage {
        let filter = CIFilter.perspectiveCorrection()
        filter.inputImage = image
        filter.topLeft = quadrilateral.topLeft
        filter.topRight = quadrilateral.topRight
        filter.bottomRight = quadrilateral.bottomRight
        filter.bottomLeft = quadrilateral.bottomLeft

        guard let output = filter.outputImage else {
            throw PerspectiveCorrectionError.correctionFailed
        }
        return output
    }
}

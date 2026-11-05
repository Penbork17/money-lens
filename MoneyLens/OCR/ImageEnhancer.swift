import CoreImage
import CoreImage.CIFilterBuiltins

/// Produces a high-contrast grayscale copy for OCR only.
///
/// A pure 1-bit threshold was rejected on purpose: a fixed cutoff erases
/// light-gray text and turns uneven lighting into black slabs, so the OCR call
/// silently returns fewer characters. Grayscale + contrast + sharpen gives the
/// "black and white scan" look while keeping every stroke.
protocol ImageEnhancing {
    func enhance(_ image: CIImage) -> CIImage?
}

struct CoreImageEnhancer: ImageEnhancing {
    func enhance(_ image: CIImage) -> CIImage? {
        let controls = CIFilter.colorControls()
        controls.inputImage = image
        controls.saturation = 0
        controls.contrast = 1.3
        controls.brightness = 0.02
        guard let gray = controls.outputImage else { return nil }

        let sharpen = CIFilter.sharpenLuminance()
        sharpen.inputImage = gray
        sharpen.sharpness = 0.4
        return sharpen.outputImage?.cropped(to: image.extent)
    }
}

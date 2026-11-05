import XCTest
import CoreImage
@testable import MoneyLens

final class ImageEnhancerTests: XCTestCase {
    func testEnhanceDesaturatesAndPreservesExtent() throws {
        let red = CIImage(color: CIColor(red: 1, green: 0, blue: 0))
            .cropped(to: CGRect(x: 0, y: 0, width: 8, height: 8))

        let enhanced = try XCTUnwrap(CoreImageEnhancer().enhance(red))
        XCTAssertEqual(enhanced.extent, red.extent)

        // Saturation 0 must leave R == G == B at every pixel.
        var buffer = [UInt8](repeating: 0, count: 8 * 8 * 4)
        CIContext().render(enhanced, toBitmap: &buffer, rowBytes: 8 * 4,
                           bounds: CGRect(x: 0, y: 0, width: 8, height: 8),
                           format: .RGBA8, colorSpace: CGColorSpaceCreateDeviceRGB())
        let r = Int(buffer[0]), g = Int(buffer[1]), b = Int(buffer[2])
        XCTAssertEqual(r, g, accuracy: 3)
        XCTAssertEqual(g, b, accuracy: 3)
    }
}

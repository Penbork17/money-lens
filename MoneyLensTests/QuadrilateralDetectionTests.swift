import XCTest
import CoreImage
@testable import MoneyLens

final class QuadrilateralDetectionTests: XCTestCase {
    private let size = CGSize(width: 400, height: 600)
    private let inset: CGFloat = 60

    private func makeWhiteRectangleOnBlack() -> CIImage {
        let context = CGContext(data: nil,
                                width: Int(size.width), height: Int(size.height),
                                bitsPerComponent: 8, bytesPerRow: 0,
                                space: CGColorSpaceCreateDeviceRGB(),
                                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        context.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 1))
        context.fill(CGRect(origin: .zero, size: size))
        context.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
        context.fill(CGRect(x: inset, y: inset,
                            width: size.width - 2 * inset,
                            height: size.height - 2 * inset))
        return CIImage(cgImage: context.makeImage()!)
    }

    func testDetectsLargestRectangleInImageSpace() async throws {
        let image = makeWhiteRectangleOnBlack()
        let detected = try await VisionRectangleDetector().detect(in: image)
        let quad = try XCTUnwrap(detected)

        XCTAssertEqual(quad.bottomLeft.x, inset, accuracy: 25)
        XCTAssertEqual(quad.bottomLeft.y, inset, accuracy: 25)
        XCTAssertEqual(quad.topRight.x, size.width - inset, accuracy: 25)
        XCTAssertEqual(quad.topRight.y, size.height - inset, accuracy: 25)
    }

    func testCorrectionReturnsImage() throws {
        let image = makeWhiteRectangleOnBlack()
        let quad = Quadrilateral(
            topLeft: CGPoint(x: inset, y: size.height - inset),
            topRight: CGPoint(x: size.width - inset, y: size.height - inset),
            bottomRight: CGPoint(x: size.width - inset, y: inset),
            bottomLeft: CGPoint(x: inset, y: inset))

        let corrected = try CIPerspectiveCorrector().correct(image, quadrilateral: quad)

        XCTAssertFalse(corrected.extent.isEmpty)
    }
}

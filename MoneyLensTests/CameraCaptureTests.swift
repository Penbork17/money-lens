import XCTest
@testable import MoneyLens

final class CameraCaptureTests: XCTestCase {
    @MainActor
    func testThrowsWhenCameraUnavailable() async {
        let service = CameraCaptureService(isCameraAvailable: { false })
        do {
            _ = try await service.captureSingleImage()
            XCTFail("Expected cameraUnavailable")
        } catch let error as CameraCaptureError {
            guard case .cameraUnavailable = error else {
                return XCTFail("Unexpected error: \(error)")
            }
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }
}

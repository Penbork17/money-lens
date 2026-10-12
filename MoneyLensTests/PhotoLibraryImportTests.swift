import XCTest
import Photos
@testable import MoneyLens

final class PhotoLibraryImportTests: XCTestCase {
    @MainActor
    func testThrowsWhenPhotoLibraryUnavailable() async {
        let service = PhotoLibraryImportService(isPhotoLibraryAvailable: { false })
        do {
            _ = try await service.importSingleImage()
            XCTFail("Expected photoLibraryUnavailable")
        } catch let error as PhotoLibraryImportError {
            guard case .photoLibraryUnavailable = error else {
                return XCTFail("Unexpected error: \(error)")
            }
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    @MainActor
    func testThrowsWhenAccessDenied() async {
        let service = PhotoLibraryImportService(
            isPhotoLibraryAvailable: { true },
            authorization: { .denied }
        )
        do {
            _ = try await service.importSingleImage()
            XCTFail("Expected accessDenied")
        } catch let error as PhotoLibraryImportError {
            guard case .accessDenied = error else {
                return XCTFail("Unexpected error: \(error)")
            }
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    @MainActor
    func testThrowsWhenAccessRestricted() async {
        let service = PhotoLibraryImportService(
            isPhotoLibraryAvailable: { true },
            authorization: { .restricted }
        )
        do {
            _ = try await service.importSingleImage()
            XCTFail("Expected accessRestricted")
        } catch let error as PhotoLibraryImportError {
            guard case .accessRestricted = error else {
                return XCTFail("Unexpected error: \(error)")
            }
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }
}

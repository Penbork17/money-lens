import UIKit
import Photos

enum PhotoLibraryImportError: LocalizedError {
    case photoLibraryUnavailable
    case accessDenied
    case accessRestricted
    case noPresentingViewController
    case cancelled
    case importFailed
    case importInProgress

    var errorDescription: String? {
        switch self {
        case .photoLibraryUnavailable:
            return "The photo library is not available on this device."
        case .accessDenied:
            return "Photo library access was denied. Enable it in Settings to import a receipt."
        case .accessRestricted:
            return "Photo library access is restricted on this device."
        case .noPresentingViewController:
            return "Could not find a view controller to present the photo library from."
        case .cancelled:
            return "Receipt import was cancelled."
        case .importFailed:
            return "The photo library did not return an image."
        case .importInProgress:
            return "An import is already in progress."
        }
    }
}

protocol PhotoLibraryImporting {
    func importSingleImage() async throws -> UIImage
}

@MainActor
final class PhotoLibraryImportService: NSObject, PhotoLibraryImporting {
    private var continuation: CheckedContinuation<UIImage, Error>?
    private let isPhotoLibraryAvailable: @MainActor () -> Bool
    private let authorization: @MainActor () async -> PHAuthorizationStatus

    init(
        isPhotoLibraryAvailable: @escaping @MainActor () -> Bool = { UIImagePickerController.isSourceTypeAvailable(.photoLibrary) },
        authorization: @escaping @MainActor () async -> PHAuthorizationStatus = {
            let status = PHPhotoLibrary.authorizationStatus(for: .readWrite)
            guard status == .notDetermined else { return status }
            return await PHPhotoLibrary.requestAuthorization(for: .readWrite)
        }
    ) {
        self.isPhotoLibraryAvailable = isPhotoLibraryAvailable
        self.authorization = authorization
    }

    func importSingleImage() async throws -> UIImage {
        guard continuation == nil else {
            throw PhotoLibraryImportError.importInProgress
        }
        guard isPhotoLibraryAvailable() else {
            throw PhotoLibraryImportError.photoLibraryUnavailable
        }
        switch await authorization() {
        case .denied:
            throw PhotoLibraryImportError.accessDenied
        case .restricted:
            throw PhotoLibraryImportError.accessRestricted
        default:
            break
        }
        guard let presenter = Self.topViewController() else {
            throw PhotoLibraryImportError.noPresentingViewController
        }
        let picker = UIImagePickerController()
        picker.sourceType = .photoLibrary
        picker.delegate = self
        return try await withCheckedThrowingContinuation { continuation in
            self.continuation = continuation
            presenter.present(picker, animated: true)
        }
    }

    private func finish(_ result: Result<UIImage, Error>) {
        guard let continuation else { return }
        self.continuation = nil
        continuation.resume(with: result)
    }

    private static func topViewController() -> UIViewController? {
        let scene = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first { $0.activationState == .foregroundActive }
        let window = (scene?.windows.first { $0.isKeyWindow }) ?? scene?.windows.first
        var top = window?.rootViewController
        while let presented = top?.presentedViewController { top = presented }
        return top
    }
}

extension PhotoLibraryImportService: UIImagePickerControllerDelegate, UINavigationControllerDelegate {
    func imagePickerController(
        _ picker: UIImagePickerController,
        didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]
    ) {
        let image = info[.originalImage] as? UIImage
        picker.dismiss(animated: true) {
            self.finish(image.map(Result.success) ?? .failure(PhotoLibraryImportError.importFailed))
        }
    }

    func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
        picker.dismiss(animated: true) {
            self.finish(.failure(PhotoLibraryImportError.cancelled))
        }
    }
}

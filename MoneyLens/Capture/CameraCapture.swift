import UIKit

enum CameraCaptureError: LocalizedError {
    case cameraUnavailable
    case noPresentingViewController
    case cancelled
    case captureFailed
    case captureInProgress

    var errorDescription: String? {
        switch self {
        case .cameraUnavailable:
            return "Camera is not available on this device."
        case .noPresentingViewController:
            return "Could not find a view controller to present the camera from."
        case .cancelled:
            return "Receipt capture was cancelled."
        case .captureFailed:
            return "The camera did not return an image."
        case .captureInProgress:
            return "A capture is already in progress."
        }
    }
}

protocol CameraCapturing {
    func captureSingleImage() async throws -> UIImage
}

@MainActor
final class CameraCaptureService: NSObject, CameraCapturing {
    private var continuation: CheckedContinuation<UIImage, Error>?
    private let isCameraAvailable: @MainActor () -> Bool

    init(isCameraAvailable: @escaping @MainActor () -> Bool = { UIImagePickerController.isSourceTypeAvailable(.camera) }) {
        self.isCameraAvailable = isCameraAvailable
    }

    func captureSingleImage() async throws -> UIImage {
        guard continuation == nil else {
            throw CameraCaptureError.captureInProgress
        }
        guard isCameraAvailable() else {
            throw CameraCaptureError.cameraUnavailable
        }
        guard let presenter = Self.topViewController() else {
            throw CameraCaptureError.noPresentingViewController
        }
        let picker = UIImagePickerController()
        picker.sourceType = .camera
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

extension CameraCaptureService: UIImagePickerControllerDelegate, UINavigationControllerDelegate {
    func imagePickerController(
        _ picker: UIImagePickerController,
        didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]
    ) {
        let image = info[.originalImage] as? UIImage
        picker.dismiss(animated: true) {
            self.finish(image.map(Result.success) ?? .failure(CameraCaptureError.captureFailed))
        }
    }

    func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
        picker.dismiss(animated: true) {
            self.finish(.failure(CameraCaptureError.cancelled))
        }
    }
}

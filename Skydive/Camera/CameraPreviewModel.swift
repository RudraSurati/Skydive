@preconcurrency import AVFoundation
import Combine
import Foundation

final class CameraPreviewModel: ObservableObject {
    @Published private(set) var errorMessage: String?

    nonisolated(unsafe) let session = AVCaptureSession()
    private let sessionQueue = DispatchQueue(label: "Skydive.CameraSession")
    private var isConfigured = false

    func start() {
        Task { @MainActor in
            switch AVCaptureDevice.authorizationStatus(for: .video) {
            case .authorized:
                configureAndStart()
            case .notDetermined:
                if await AVCaptureDevice.requestAccess(for: .video) {
                    configureAndStart()
                } else {
                    errorMessage = "Camera access was denied. Allow it in System Settings > Privacy & Security > Camera."
                }
            case .denied, .restricted:
                errorMessage = "Allow camera access in System Settings > Privacy & Security > Camera."
            @unknown default:
                errorMessage = "Camera access is unavailable."
            }
        }
    }

    private func configureAndStart() {
        guard !isConfigured else { return }

        sessionQueue.async { [weak self] in
            guard let self else { return }
            let result: String?

            do {
                guard let camera = AVCaptureDevice.default(for: .video) else {
                    throw CameraError.noCamera
                }
                let input = try AVCaptureDeviceInput(device: camera)
                self.session.beginConfiguration()
                guard self.session.canAddInput(input) else {
                    self.session.commitConfiguration()
                    throw CameraError.cannotAddInput
                }
                self.session.addInput(input)
                self.session.sessionPreset = .high
                self.session.commitConfiguration()
                self.session.startRunning()
                result = nil
            } catch {
                result = error.localizedDescription
            }

            Task { @MainActor in
                self.isConfigured = result == nil
                self.errorMessage = result
            }
        }
    }

    func stop() {
        sessionQueue.async { [session] in
            if session.isRunning {
                session.stopRunning()
            }
        }
    }

    private enum CameraError: LocalizedError {
        case noCamera
        case cannotAddInput

        var errorDescription: String? {
            switch self {
            case .noCamera:
                return "No camera is available."
            case .cannotAddInput:
                return "Couldn't configure the camera input."
            }
        }
    }
}

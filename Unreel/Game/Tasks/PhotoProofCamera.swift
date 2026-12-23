import AVFoundation
import SwiftUI
import UIKit

/// Takes the photo that proves a task and hands it in.
struct PhotoProofSheet: View {
    @EnvironmentObject private var game: GameStore

    let task: TaskItem
    /// Gets the result, or nil when no photo was taken. The caller closes the cover.
    let onDone: (GameState.PhotoResult?) -> Void

    var body: some View {
        #if targetEnvironment(simulator)
        TestPhotoView { handIn($0) }
        #else
        if PhotoProofCamera.isAvailable {
            PhotoProofCamera { handIn($0) }
                .ignoresSafeArea()
                .background(Color.black.ignoresSafeArea())
        } else {
            NoCameraView { onDone(nil) }
        }
        #endif
    }

    private func handIn(_ image: UIImage?) {
        guard let image else {
            onDone(nil)
            return
        }
        onDone(game.provePhoto(task, image: image))
    }
}

#if targetEnvironment(simulator)
/// The simulator has no camera: this hands in a plain picture instead.
private struct TestPhotoView: View {
    @Environment(\.colorScheme) private var scheme
    let onImage: (UIImage?) -> Void

    var body: some View {
        VStack(spacing: 16) {
            Button("Use a test photo") { onImage(testPhoto()) }
                .buttonStyle(HoneyButtonStyle())
            Button("Cancel") { onImage(nil) }
                .foregroundStyle(TaskStyle.text(scheme))
        }
        .frame(maxWidth: 360)
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(TaskStyle.background(scheme).ignoresSafeArea())
    }

    private func testPhoto() -> UIImage {
        let size = CGSize(width: 800, height: 600)
        return UIGraphicsImageRenderer(size: size).image { context in
            UIColor.systemOrange.setFill()
            context.fill(CGRect(origin: .zero, size: size))
        }
    }
}
#else
/// Shown when the camera is missing or not allowed.
private struct NoCameraView: View {
    @Environment(\.colorScheme) private var scheme
    @Environment(\.openURL) private var openURL
    let onClose: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            Text("Nectar can't use the camera")
                .font(.headline)
                .foregroundStyle(TaskStyle.text(scheme))
            Button("Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            }
            .buttonStyle(HoneyButtonStyle())
            Button("Cancel", action: onClose)
                .foregroundStyle(TaskStyle.text(scheme))
        }
        .frame(maxWidth: 360)
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(TaskStyle.background(scheme).ignoresSafeArea())
    }
}

/// The system camera. Never the photo library: the photo has to be taken at this moment.
struct PhotoProofCamera: UIViewControllerRepresentable {
    /// Gets the photo, or nil when the camera was closed without one.
    let onImage: (UIImage?) -> Void

    /// Whether there is a camera and the user hasn't refused it. iOS asks the first time.
    static var isAvailable: Bool {
        let status = AVCaptureDevice.authorizationStatus(for: .video)
        return UIImagePickerController.isSourceTypeAvailable(.camera) && status != .denied && status != .restricted
    }

    func makeCoordinator() -> Coordinator { Coordinator(onImage: onImage) }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.allowsEditing = false
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ picker: UIImagePickerController, context: Context) {}

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        private let onImage: (UIImage?) -> Void

        init(onImage: @escaping (UIImage?) -> Void) {
            self.onImage = onImage
        }

        func imagePickerController(_ picker: UIImagePickerController,
                                   didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            onImage(info[.originalImage] as? UIImage)
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            onImage(nil)
        }
    }
}
#endif

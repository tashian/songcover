import SwiftUI
import UniformTypeIdentifiers

/// A SwiftUI wrapper for UIDocumentPickerViewController that allows
/// the user to select audio files from the Files app.
struct AudioDocumentPicker: UIViewControllerRepresentable {
    @Binding var audioURL: URL?
    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        let supportedTypes: [UTType] = [
            .audio,
            .mp3,
            .mpeg4Audio,
            .wav,
            .aiff
        ]

        let picker = UIDocumentPickerViewController(
            forOpeningContentTypes: supportedTypes,
            asCopy: true
        )
        picker.delegate = context.coordinator
        picker.allowsMultipleSelection = false
        picker.shouldShowFileExtensions = true

        return picker
    }

    func updateUIViewController(
        _ uiViewController: UIDocumentPickerViewController,
        context: Context
    ) {
        // No updates needed
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    class Coordinator: NSObject, UIDocumentPickerDelegate {
        let parent: AudioDocumentPicker

        init(_ parent: AudioDocumentPicker) {
            self.parent = parent
        }

        func documentPicker(
            _ controller: UIDocumentPickerViewController,
            didPickDocumentsAt urls: [URL]
        ) {
            guard let sourceURL = urls.first else {
                parent.dismiss()
                return
            }

            // Since we used asCopy: true, the file is already copied to a
            // temporary location that we can access. We'll copy it to our
            // own temp directory with a stable name.
            let tempDirectory = FileManager.default.temporaryDirectory
            let destinationURL = tempDirectory
                .appendingPathComponent(UUID().uuidString)
                .appendingPathExtension(sourceURL.pathExtension)

            do {
                // Remove any existing file at destination
                try? FileManager.default.removeItem(at: destinationURL)

                // Copy to our temp directory
                try FileManager.default.copyItem(at: sourceURL, to: destinationURL)

                parent.audioURL = destinationURL
            } catch {
                // If copy fails, try to use the source URL directly
                // (it should still be accessible since asCopy: true)
                parent.audioURL = sourceURL
            }

            parent.dismiss()
        }

        func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
            parent.dismiss()
        }
    }
}

import UIKit
import Social
import UniformTypeIdentifiers

class ShareViewController: UIViewController {

    override func viewDidLoad() {
        super.viewDidLoad()
        handleSharedFile()
    }

    private func handleSharedFile() {
        guard let extensionItem = extensionContext?.inputItems.first as? NSExtensionItem,
              let attachments = extensionItem.attachments else {
            completeRequest(success: false)
            return
        }

        // Look for audio files
        for attachment in attachments {
            if attachment.hasItemConformingToTypeIdentifier(UTType.audio.identifier) {
                loadAudioFile(from: attachment)
                return
            }
            // Also check for specific audio types
            for type in [UTType.mp3, UTType.mpeg4Audio, UTType.wav, UTType.aiff] {
                if attachment.hasItemConformingToTypeIdentifier(type.identifier) {
                    loadAudioFile(from: attachment, typeIdentifier: type.identifier)
                    return
                }
            }
        }

        // No audio file found
        completeRequest(success: false)
    }

    private func loadAudioFile(from attachment: NSItemProvider, typeIdentifier: String? = nil) {
        let identifier = typeIdentifier ?? UTType.audio.identifier

        attachment.loadFileRepresentation(forTypeIdentifier: identifier) { [weak self] url, error in
            guard let self = self else { return }

            if let error = error {
                print("Error loading file: \(error)")
                DispatchQueue.main.async {
                    self.completeRequest(success: false)
                }
                return
            }

            guard let sourceURL = url else {
                DispatchQueue.main.async {
                    self.completeRequest(success: false)
                }
                return
            }

            // Copy to App Group container
            if self.copyToAppGroup(from: sourceURL) {
                DispatchQueue.main.async {
                    self.completeRequest(success: true)
                }
            } else {
                DispatchQueue.main.async {
                    self.completeRequest(success: false)
                }
            }
        }
    }

    private func copyToAppGroup(from sourceURL: URL) -> Bool {
        guard let containerURL = FileManager.default.containerURL(
            forSecurityApplicationGroupIdentifier: "group.com.songcover.app"
        ) else {
            print("Could not access App Group container")
            return false
        }

        let sharedAudioFolder = containerURL.appendingPathComponent("SharedAudio", isDirectory: true)

        // Create folder if needed
        try? FileManager.default.createDirectory(at: sharedAudioFolder, withIntermediateDirectories: true)

        // Clear any existing shared files
        if let existingFiles = try? FileManager.default.contentsOfDirectory(at: sharedAudioFolder, includingPropertiesForKeys: nil) {
            for file in existingFiles {
                try? FileManager.default.removeItem(at: file)
            }
        }

        // Copy the new file
        let destinationURL = sharedAudioFolder
            .appendingPathComponent(sourceURL.lastPathComponent)

        do {
            try FileManager.default.copyItem(at: sourceURL, to: destinationURL)

            // Write a marker file so the main app knows there's a new file
            let markerURL = containerURL.appendingPathComponent("pending_audio.txt")
            try destinationURL.path.write(to: markerURL, atomically: true, encoding: .utf8)

            return true
        } catch {
            print("Error copying file: \(error)")
            return false
        }
    }

    private func completeRequest(success: Bool) {
        if success {
            // Open the main app
            openMainApp()
        }
        extensionContext?.completeRequest(returningItems: nil) { _ in
            // Extension will be dismissed
        }
    }

    private func openMainApp() {
        guard let url = URL(string: "songcover://shared") else { return }

        var responder: UIResponder? = self
        while responder != nil {
            if let application = responder as? UIApplication {
                application.open(url, options: [:], completionHandler: nil)
                return
            }
            responder = responder?.next
        }

        // Alternative method using selector
        let selector = NSSelectorFromString("openURL:")
        var currentResponder: UIResponder? = self
        while currentResponder != nil {
            if currentResponder!.responds(to: selector) {
                currentResponder!.perform(selector, with: url)
                return
            }
            currentResponder = currentResponder?.next
        }
    }
}

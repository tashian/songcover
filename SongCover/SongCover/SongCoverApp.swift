import SwiftUI
import UniformTypeIdentifiers

/// Observable object to share audio URL across the app
@MainActor
class SharedAudioState: ObservableObject {
    @Published var audioURL: URL?

    private let appGroupID = "group.com.songcover.app"

    func checkForSharedAudio() {
        guard let containerURL = FileManager.default.containerURL(
            forSecurityApplicationGroupIdentifier: appGroupID
        ) else {
            return
        }

        let markerURL = containerURL.appendingPathComponent("pending_audio.txt")

        // Check if there's a pending audio file
        guard FileManager.default.fileExists(atPath: markerURL.path),
              let audioPath = try? String(contentsOf: markerURL, encoding: .utf8) else {
            return
        }

        let sharedAudioURL = URL(fileURLWithPath: audioPath)

        // Verify the file exists
        guard FileManager.default.fileExists(atPath: sharedAudioURL.path) else {
            // Clean up marker
            try? FileManager.default.removeItem(at: markerURL)
            return
        }

        // Copy to app's temp directory for use
        let tempDirectory = FileManager.default.temporaryDirectory
        let destinationURL = tempDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension(sharedAudioURL.pathExtension)

        do {
            try? FileManager.default.removeItem(at: destinationURL)
            try FileManager.default.copyItem(at: sharedAudioURL, to: destinationURL)
            audioURL = destinationURL

            // Clean up the shared file and marker
            try? FileManager.default.removeItem(at: sharedAudioURL)
            try? FileManager.default.removeItem(at: markerURL)
        } catch {
            print("Error copying shared audio: \(error)")
        }
    }
}

@main
struct SongCoverApp: App {
    @StateObject private var sharedAudioState = SharedAudioState()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            ContentView(sharedAudioState: sharedAudioState)
                .onOpenURL { url in
                    handleIncomingURL(url)
                }
                .onAppear {
                    sharedAudioState.checkForSharedAudio()
                }
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                sharedAudioState.checkForSharedAudio()
            }
        }
    }

    private func handleIncomingURL(_ url: URL) {
        // Handle custom URL scheme for opening from extension
        if url.scheme == "songcover" {
            sharedAudioState.checkForSharedAudio()
            return
        }

        // Handle direct file URLs
        guard let type = UTType(filenameExtension: url.pathExtension),
              type.conforms(to: .audio) else {
            return
        }

        // Copy to app's temp directory for secure access
        let tempDirectory = FileManager.default.temporaryDirectory
        let destinationURL = tempDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension(url.pathExtension)

        let didAccess = url.startAccessingSecurityScopedResource()
        defer {
            if didAccess {
                url.stopAccessingSecurityScopedResource()
            }
        }

        do {
            try? FileManager.default.removeItem(at: destinationURL)
            try FileManager.default.copyItem(at: url, to: destinationURL)
            sharedAudioState.audioURL = destinationURL
        } catch {
            sharedAudioState.audioURL = url
        }
    }
}

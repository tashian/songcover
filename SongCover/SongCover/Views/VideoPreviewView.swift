import SwiftUI
import AVKit
import AVFoundation
import Photos

/// A view that displays a video preview with playback controls,
/// save to camera roll, and share buttons.
struct VideoPreviewView: View {
    let videoURL: URL
    let onShare: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var player: AVPlayer?
    @State private var isSaving = false
    @State private var saveSuccess = false
    @State private var saveError: String?
    @State private var showSaveAlert = false

    var body: some View {
        VStack(spacing: 0) {
            // Video player
            if let player {
                VideoPlayer(player: player)
                    .aspectRatio(9/16, contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .padding()
            } else {
                ProgressView("Loading video...")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }

            Spacer()

            VStack(spacing: 12) {
                // Save to Camera Roll button
                Button {
                    saveToPhotoLibrary()
                } label: {
                    HStack {
                        if isSaving {
                            ProgressView()
                                .progressViewStyle(CircularProgressViewStyle(tint: .white))
                        } else if saveSuccess {
                            Image(systemName: "checkmark.circle.fill")
                        } else {
                            Image(systemName: "square.and.arrow.down")
                        }
                        Text(saveSuccess ? "Saved!" : "Save to Camera Roll")
                    }
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(saveSuccess ? Color.green : Color.purple)
                    .foregroundColor(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                }
                .disabled(isSaving || saveSuccess)
                .accessibilityLabel("Save video to camera roll")

                // Share button
                Button {
                    onShare()
                } label: {
                    Label("Share Video", systemImage: "square.and.arrow.up")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color.blue)
                        .foregroundColor(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                }
                .accessibilityLabel("Share video")
                .accessibilityHint("Opens the share sheet to share your video")
            }
            .padding()
        }
        .navigationTitle("Preview")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Done") {
                    player?.pause()
                    dismiss()
                }
            }
        }
        .onAppear {
            setupPlayer()
        }
        .onDisappear {
            player?.pause()
            player = nil
        }
        .alert("Save Error", isPresented: $showSaveAlert) {
            Button("OK") { saveError = nil }
        } message: {
            Text(saveError ?? "Failed to save video")
        }
    }

    private func setupPlayer() {
        // Configure audio session for playback (needed for audio to work when device is on silent)
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
            try AVAudioSession.sharedInstance().setActive(true)
        } catch {
            print("Failed to configure audio session: \(error)")
        }

        let playerItem = AVPlayerItem(url: videoURL)
        player = AVPlayer(playerItem: playerItem)

        // Loop the video
        NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: playerItem,
            queue: .main
        ) { _ in
            player?.seek(to: .zero)
            player?.play()
        }

        player?.play()
    }

    private func saveToPhotoLibrary() {
        isSaving = true

        PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
            DispatchQueue.main.async {
                switch status {
                case .authorized, .limited:
                    performSave()
                case .denied, .restricted:
                    isSaving = false
                    saveError = "Photo library access denied. Please enable in Settings."
                    showSaveAlert = true
                case .notDetermined:
                    isSaving = false
                @unknown default:
                    isSaving = false
                }
            }
        }
    }

    private func performSave() {
        PHPhotoLibrary.shared().performChanges {
            PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: videoURL)
        } completionHandler: { success, error in
            DispatchQueue.main.async {
                isSaving = false
                if success {
                    saveSuccess = true
                } else {
                    saveError = error?.localizedDescription ?? "Failed to save video"
                    showSaveAlert = true
                }
            }
        }
    }
}

#Preview {
    NavigationStack {
        VideoPreviewView(
            videoURL: URL(fileURLWithPath: "/tmp/test.mp4"),
            onShare: {}
        )
    }
}

import SwiftUI
import AVKit

/// A view that displays a video preview with playback controls
/// and a share button.
struct VideoPreviewView: View {
    let videoURL: URL
    let onShare: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var player: AVPlayer?

    var body: some View {
        VStack(spacing: 0) {
            // Video player
            if let player {
                VideoPlayer(player: player)
                    .aspectRatio(4/5, contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .padding()
            } else {
                ProgressView("Loading video...")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }

            Spacer()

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
            .padding()
            .accessibilityLabel("Share video")
            .accessibilityHint("Opens the share sheet to share your video")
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
    }

    private func setupPlayer() {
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
}

#Preview {
    NavigationStack {
        VideoPreviewView(
            videoURL: URL(fileURLWithPath: "/tmp/test.mp4"),
            onShare: {}
        )
    }
}

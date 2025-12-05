import SwiftUI
import PhotosUI
import AVKit

struct ContentView: View {
    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var selectedImage: UIImage?
    @State private var croppedImage: UIImage?
    @State private var audioURL: URL?
    @State private var generatedVideoURL: URL?

    @State private var showCropView = false
    @State private var showAudioPicker = false
    @State private var showVideoPreview = false
    @State private var showShareSheet = false

    @State private var isGenerating = false
    @State private var generationProgress: Double = 0
    @State private var errorMessage: String?
    @State private var showError = false

    private let videoGenerator = VideoGenerator()

    var body: some View {
        NavigationStack {
            VStack(spacing: 32) {
                Spacer()

                // Image Selection Section
                imageSection

                // Audio Selection Section
                audioSection

                Spacer()

                // Generate Button
                generateButton
            }
            .padding()
            .navigationTitle("Song Cover")
            .sheet(isPresented: $showCropView) {
                if let image = selectedImage {
                    NavigationStack {
                        CropView(image: image, croppedImage: $croppedImage)
                    }
                }
            }
            .sheet(isPresented: $showAudioPicker) {
                AudioDocumentPicker(audioURL: $audioURL)
            }
            .sheet(isPresented: $showVideoPreview) {
                if let videoURL = generatedVideoURL {
                    NavigationStack {
                        VideoPreviewView(videoURL: videoURL) {
                            showShareSheet = true
                        }
                    }
                }
            }
            .sheet(isPresented: $showShareSheet) {
                if let videoURL = generatedVideoURL {
                    ShareSheet(items: [videoURL])
                }
            }
            .alert("Error", isPresented: $showError) {
                Button("OK") { errorMessage = nil }
            } message: {
                Text(errorMessage ?? "An unknown error occurred")
            }
            .onChange(of: selectedPhotoItem) { _, newItem in
                loadImage(from: newItem)
            }
        }
    }

    // MARK: - Image Section

    private var imageSection: some View {
        VStack(spacing: 16) {
            if let croppedImage {
                Image(uiImage: croppedImage)
                    .resizable()
                    .scaledToFit()
                    .frame(maxHeight: 200)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(Color.secondary.opacity(0.3), lineWidth: 1)
                    )

                Button("Change Image") {
                    selectedImage = nil
                    croppedImage = nil
                }
                .font(.subheadline)
            } else {
                PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                    Label("Select Image", systemImage: "photo.on.rectangle")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color.blue)
                        .foregroundColor(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                }
                .accessibilityLabel("Select an image from your photo library")
            }
        }
    }

    // MARK: - Audio Section

    private var audioSection: some View {
        VStack(spacing: 16) {
            if let audioURL {
                HStack {
                    Image(systemName: "music.note")
                        .foregroundColor(.green)
                    Text(audioURL.lastPathComponent)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Spacer()
                    Button {
                        self.audioURL = nil
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundColor(.secondary)
                    }
                    .accessibilityLabel("Remove selected audio")
                }
                .padding()
                .background(Color.secondary.opacity(0.1))
                .clipShape(RoundedRectangle(cornerRadius: 12))
            } else {
                Button {
                    showAudioPicker = true
                } label: {
                    Label("Select Audio", systemImage: "music.note.list")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color.green)
                        .foregroundColor(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                }
                .accessibilityLabel("Select an audio file from your files")
            }
        }
    }

    // MARK: - Generate Button

    private var generateButton: some View {
        VStack(spacing: 12) {
            if isGenerating {
                ProgressView(value: generationProgress) {
                    Text("Generating video...")
                        .font(.subheadline)
                }
                .progressViewStyle(.linear)
                .padding()
            } else {
                Button {
                    generateVideo()
                } label: {
                    Label("Generate Video", systemImage: "video.badge.plus")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(canGenerate ? Color.purple : Color.gray)
                        .foregroundColor(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                }
                .disabled(!canGenerate)
                .accessibilityLabel("Generate video from image and audio")
                .accessibilityHint(canGenerate ? "Tap to create your video" : "Select both an image and audio file first")
            }
        }
        .padding(.bottom, 32)
    }

    // MARK: - Helpers

    private var canGenerate: Bool {
        croppedImage != nil && audioURL != nil && !isGenerating
    }

    private func loadImage(from item: PhotosPickerItem?) {
        guard let item else { return }

        Task {
            do {
                if let data = try await item.loadTransferable(type: Data.self),
                   let image = UIImage(data: data) {
                    await MainActor.run {
                        selectedImage = image
                        showCropView = true
                    }
                }
            } catch {
                await MainActor.run {
                    errorMessage = "Failed to load image: \(error.localizedDescription)"
                    showError = true
                }
            }
        }
    }

    private func generateVideo() {
        guard let image = croppedImage, let audio = audioURL else { return }

        isGenerating = true
        generationProgress = 0

        let outputURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("mp4")

        Task {
            do {
                try await videoGenerator.generateVideo(
                    from: image,
                    audioURL: audio,
                    outputURL: outputURL
                ) { progress in
                    Task { @MainActor in
                        generationProgress = progress
                    }
                }

                await MainActor.run {
                    isGenerating = false
                    generatedVideoURL = outputURL
                    showVideoPreview = true
                }
            } catch {
                await MainActor.run {
                    isGenerating = false
                    errorMessage = "Video generation failed: \(error.localizedDescription)"
                    showError = true
                }
            }
        }
    }
}

#Preview {
    ContentView()
}

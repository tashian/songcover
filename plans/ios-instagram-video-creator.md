# iOS Instagram Video Creator App

## Overview

A SwiftUI iOS app that allows users to combine a photo with an audio file to create shareable Instagram portrait videos. The user selects an image from their photo library, crops it to Instagram's 4:5 portrait aspect ratio (1080x1350), selects an audio file from the Files app, and the app generates an MP4 video that can be shared directly to Instagram or other platforms.

## Problem Statement

Creating video content for Instagram from static images with custom audio currently requires complex video editing apps or desktop software. Users who want to share photos with background music (cover songs, ambient audio, etc.) need a streamlined mobile solution that handles the technical requirements (correct dimensions, video encoding) automatically.

## Proposed Solution

Build a minimal, focused iOS app using SwiftUI that:
1. Uses `PhotosPicker` (iOS 16+) for image selection
2. Provides an intuitive 4:5 crop interface
3. Uses `UIDocumentPickerViewController` for audio file selection
4. Generates MP4 video using `AVAssetWriter`
5. Shares via `UIActivityViewController`

## Technical Approach

### Architecture

```
┌─────────────────────────────────────────────────────────────┐
│                    ContentView (Main)                        │
│  ┌─────────────┐  ┌─────────────┐  ┌──────────────────────┐ │
│  │ PhotosPicker│  │ CropView    │  │ AudioDocumentPicker  │ │
│  └─────────────┘  └─────────────┘  └──────────────────────┘ │
│                          │                                   │
│                    ┌─────▼─────┐                            │
│                    │VideoGenerator│                          │
│                    └─────┬─────┘                            │
│                          │                                   │
│                    ┌─────▼─────┐                            │
│                    │ShareSheet │                            │
│                    └───────────┘                            │
└─────────────────────────────────────────────────────────────┘
```

### Key Decisions

| Decision | Choice | Rationale |
|----------|--------|-----------|
| UI Framework | SwiftUI | Modern, declarative, iOS 16+ support is fine for new app |
| Image Picker | PhotosPicker | Native SwiftUI component, no permission requests needed |
| Audio Picker | UIDocumentPickerViewController | Access Files app, supports UTType.audio |
| Video Codec | H.264 | Instagram compatible (HEVC not supported by IG) |
| Video Dimensions | 1080x1350 | Instagram portrait optimal (4:5 ratio) |
| Audio Codec | AAC | Universal compatibility |
| Frame Rate | 30 fps | Standard, static image doesn't need higher |
| Minimum iOS | iOS 16 | PhotosPicker requirement, modern async/await |

## Implementation Phases

### Phase 1: Project Setup & Image Selection

**Tasks:**
- [ ] Create new Xcode project (SwiftUI, iOS 16+)
- [ ] Set up project structure
- [ ] Implement PhotosPicker integration
- [ ] Load selected image as UIImage for processing

**Files:**
- `SongCoverApp.swift` - App entry point
- `ContentView.swift` - Main screen
- `Models/AppState.swift` - Observable state management

```swift
// ContentView.swift
import SwiftUI
import PhotosUI

struct ContentView: View {
    @State private var selectedItem: PhotosPickerItem?
    @State private var selectedImage: UIImage?

    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                PhotosPicker(selection: $selectedItem, matching: .images) {
                    Label("Select Image", systemImage: "photo")
                }
                .onChange(of: selectedItem) { _, newItem in
                    Task {
                        if let data = try? await newItem?.loadTransferable(type: Data.self),
                           let image = UIImage(data: data) {
                            selectedImage = image
                        }
                    }
                }
            }
            .navigationTitle("Song Cover")
        }
    }
}
```

### Phase 2: Image Cropping Interface

**Tasks:**
- [ ] Create CropView with 4:5 aspect ratio frame
- [ ] Implement pan gesture for positioning image
- [ ] Implement pinch-to-zoom for scaling
- [ ] Add crop confirmation button
- [ ] Generate cropped 1080x1350 UIImage

**Files:**
- `Views/CropView.swift` - Cropping interface
- `Extensions/UIImage+Crop.swift` - Image cropping logic

```swift
// Views/CropView.swift
import SwiftUI

struct CropView: View {
    let image: UIImage
    @Binding var croppedImage: UIImage?
    @Environment(\.dismiss) var dismiss

    @State private var scale: CGFloat = 1.0
    @State private var lastScale: CGFloat = 1.0
    @State private var offset: CGSize = .zero
    @State private var lastOffset: CGSize = .zero

    var body: some View {
        GeometryReader { geometry in
            let cropWidth = geometry.size.width - 40
            let cropHeight = cropWidth * 1.25 // 4:5 ratio

            ZStack {
                Color.black.ignoresSafeArea()

                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .scaleEffect(scale)
                    .offset(offset)
                    .frame(width: cropWidth, height: cropHeight)
                    .clipped()
                    .gesture(dragGesture)
                    .gesture(magnificationGesture)

                // Crop frame overlay
                RoundedRectangle(cornerRadius: 2)
                    .stroke(Color.white, lineWidth: 2)
                    .frame(width: cropWidth, height: cropHeight)
            }
        }
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Done") {
                    croppedImage = cropImage()
                    dismiss()
                }
            }
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
            }
        }
    }

    private var dragGesture: some Gesture {
        DragGesture()
            .onChanged { value in
                offset = CGSize(
                    width: lastOffset.width + value.translation.width,
                    height: lastOffset.height + value.translation.height
                )
            }
            .onEnded { _ in lastOffset = offset }
    }

    private var magnificationGesture: some Gesture {
        MagnificationGesture()
            .onChanged { value in
                scale = max(1.0, lastScale * value)
            }
            .onEnded { _ in lastScale = scale }
    }

    private func cropImage() -> UIImage {
        // Implementation in UIImage+Crop.swift
    }
}
```

```swift
// Extensions/UIImage+Crop.swift
import UIKit

extension UIImage {
    func cropToInstagramPortrait(
        scale: CGFloat,
        offset: CGSize,
        viewSize: CGSize
    ) -> UIImage? {
        let targetWidth: CGFloat = 1080
        let targetHeight: CGFloat = 1350

        // Calculate crop rect based on gesture state
        // ... implementation

        UIGraphicsBeginImageContextWithOptions(
            CGSize(width: targetWidth, height: targetHeight),
            false,
            1.0
        )
        defer { UIGraphicsEndImageContext() }

        // Draw cropped region
        // Return final 1080x1350 image
    }
}
```

### Phase 3: Audio File Selection

**Tasks:**
- [ ] Create UIDocumentPickerViewController wrapper
- [ ] Filter to audio file types (UTType.audio)
- [ ] Handle security-scoped resource access
- [ ] Copy audio file to app's temp directory
- [ ] Display selected audio filename

**Files:**
- `Views/AudioPickerView.swift` - Document picker wrapper

```swift
// Views/AudioPickerView.swift
import SwiftUI
import UniformTypeIdentifiers

struct AudioDocumentPicker: UIViewControllerRepresentable {
    @Binding var audioURL: URL?

    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        let picker = UIDocumentPickerViewController(
            forOpeningContentTypes: [.audio],
            asCopy: true
        )
        picker.delegate = context.coordinator
        picker.allowsMultipleSelection = false
        return picker
    }

    func updateUIViewController(_ uiViewController: UIDocumentPickerViewController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    class Coordinator: NSObject, UIDocumentPickerDelegate {
        let parent: AudioDocumentPicker

        init(_ parent: AudioDocumentPicker) {
            self.parent = parent
        }

        func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
            guard let url = urls.first else { return }

            guard url.startAccessingSecurityScopedResource() else { return }
            defer { url.stopAccessingSecurityScopedResource() }

            // Copy to temp directory
            let tempURL = FileManager.default.temporaryDirectory
                .appendingPathComponent(UUID().uuidString)
                .appendingPathExtension(url.pathExtension)

            do {
                try FileManager.default.copyItem(at: url, to: tempURL)
                parent.audioURL = tempURL
            } catch {
                print("Error copying audio: \(error)")
            }
        }
    }
}
```

### Phase 4: Video Generation

**Tasks:**
- [ ] Create VideoGenerator actor for thread-safe processing
- [ ] Set up AVAssetWriter with H.264 video settings
- [ ] Create pixel buffer from cropped image
- [ ] Write video frames matching audio duration
- [ ] Read and write audio samples from source file
- [ ] Handle progress reporting
- [ ] Implement cancellation support

**Files:**
- `Services/VideoGenerator.swift` - AVAssetWriter implementation

```swift
// Services/VideoGenerator.swift
import AVFoundation
import CoreVideo

actor VideoGenerator {
    enum GenerationError: Error {
        case cannotCreateWriter
        case cannotAddVideoInput
        case cannotAddAudioInput
        case cannotLoadAudioTrack
        case writingFailed(Error?)
    }

    func generateVideo(
        from image: UIImage,
        audioURL: URL,
        outputURL: URL,
        progress: @escaping (Double) -> Void
    ) async throws {
        // Remove existing file
        try? FileManager.default.removeItem(at: outputURL)

        // Load audio to determine duration
        let audioAsset = AVURLAsset(url: audioURL)
        let duration = try await audioAsset.load(.duration)

        // Create writer
        let writer = try AVAssetWriter(url: outputURL, fileType: .mp4)

        // Video settings (H.264, 1080x1350)
        let videoSettings: [String: Any] = [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: 1080,
            AVVideoHeightKey: 1350,
            AVVideoCompressionPropertiesKey: [
                AVVideoAverageBitRateKey: 3_500_000,
                AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel
            ]
        ]

        let videoInput = AVAssetWriterInput(
            mediaType: .video,
            outputSettings: videoSettings
        )
        videoInput.expectsMediaDataInRealTime = false

        let pixelBufferAttributes: [String: Any] = [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32ARGB,
            kCVPixelBufferWidthKey as String: 1080,
            kCVPixelBufferHeightKey as String: 1350
        ]

        let adaptor = AVAssetWriterInputPixelBufferAdaptor(
            assetWriterInput: videoInput,
            sourcePixelBufferAttributes: pixelBufferAttributes
        )

        // Audio settings (AAC stereo)
        let audioSettings: [String: Any] = [
            AVFormatIDKey: kAudioFormatMPEG4AAC,
            AVSampleRateKey: 44100,
            AVNumberOfChannelsKey: 2,
            AVEncoderBitRateKey: 128000
        ]

        let audioInput = AVAssetWriterInput(
            mediaType: .audio,
            outputSettings: audioSettings
        )
        audioInput.expectsMediaDataInRealTime = false

        guard writer.canAdd(videoInput) else {
            throw GenerationError.cannotAddVideoInput
        }
        writer.add(videoInput)

        guard writer.canAdd(audioInput) else {
            throw GenerationError.cannotAddAudioInput
        }
        writer.add(audioInput)

        guard writer.startWriting() else {
            throw GenerationError.cannotCreateWriter
        }
        writer.startSession(atSourceTime: .zero)

        // Write video frames (static image for audio duration)
        try await writeVideoFrames(
            image: image,
            adaptor: adaptor,
            duration: duration,
            progress: progress
        )
        videoInput.markAsFinished()

        // Write audio samples
        try await writeAudioSamples(
            from: audioAsset,
            to: audioInput
        )
        audioInput.markAsFinished()

        await writer.finishWriting()

        if writer.status == .failed {
            throw GenerationError.writingFailed(writer.error)
        }
    }

    private func writeVideoFrames(
        image: UIImage,
        adaptor: AVAssetWriterInputPixelBufferAdaptor,
        duration: CMTime,
        progress: @escaping (Double) -> Void
    ) async throws {
        guard let pixelBufferPool = adaptor.pixelBufferPool else { return }

        let fps: Int32 = 30
        let frameDuration = CMTime(value: 1, timescale: fps)
        let totalFrames = Int(CMTimeGetSeconds(duration) * Double(fps))
        var currentTime = CMTime.zero
        var frameCount = 0

        while currentTime < duration {
            while !adaptor.assetWriterInput.isReadyForMoreMediaData {
                try await Task.sleep(nanoseconds: 10_000_000)
            }

            var pixelBuffer: CVPixelBuffer?
            CVPixelBufferPoolCreatePixelBuffer(
                kCFAllocatorDefault,
                pixelBufferPool,
                &pixelBuffer
            )

            guard let buffer = pixelBuffer else { continue }

            CVPixelBufferLockBaseAddress(buffer, [])
            defer { CVPixelBufferUnlockBaseAddress(buffer, []) }

            // Draw image into buffer
            drawImage(image, into: buffer)

            adaptor.append(buffer, withPresentationTime: currentTime)

            currentTime = CMTimeAdd(currentTime, frameDuration)
            frameCount += 1

            await MainActor.run {
                progress(Double(frameCount) / Double(totalFrames))
            }
        }
    }

    private func drawImage(_ image: UIImage, into buffer: CVPixelBuffer) {
        let context = CGContext(
            data: CVPixelBufferGetBaseAddress(buffer),
            width: 1080,
            height: 1350,
            bitsPerComponent: 8,
            bytesPerRow: CVPixelBufferGetBytesPerRow(buffer),
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue
        )

        if let cgImage = image.cgImage {
            context?.draw(cgImage, in: CGRect(x: 0, y: 0, width: 1080, height: 1350))
        }
    }

    private func writeAudioSamples(
        from asset: AVAsset,
        to input: AVAssetWriterInput
    ) async throws {
        guard let audioTrack = try await asset.loadTracks(withMediaType: .audio).first else {
            throw GenerationError.cannotLoadAudioTrack
        }

        let reader = try AVAssetReader(asset: asset)
        let output = AVAssetReaderTrackOutput(track: audioTrack, outputSettings: nil)
        reader.add(output)
        reader.startReading()

        while let sampleBuffer = output.copyNextSampleBuffer() {
            while !input.isReadyForMoreMediaData {
                try await Task.sleep(nanoseconds: 10_000_000)
            }
            input.append(sampleBuffer)
        }
    }
}
```

### Phase 5: Sharing & Final UI

**Tasks:**
- [ ] Create video preview screen with playback
- [ ] Implement UIActivityViewController wrapper
- [ ] Add "Generate Video" button with progress indicator
- [ ] Handle share completion and cleanup
- [ ] Polish main screen UI with state indicators

**Files:**
- `Views/VideoPreviewView.swift` - Preview with playback
- `Views/ShareSheet.swift` - Activity view controller wrapper

```swift
// Views/ShareSheet.swift
import SwiftUI

struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        let controller = UIActivityViewController(
            activityItems: items,
            applicationActivities: nil
        )

        // iPad support
        controller.popoverPresentationController?.sourceView =
            UIApplication.shared.connectedScenes
            .compactMap { ($0 as? UIWindowScene)?.keyWindow }
            .first?.rootViewController?.view

        return controller
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
```

### Phase 6: Error Handling & Polish

**Tasks:**
- [ ] Add error alerts for all failure cases
- [ ] Implement proper cleanup of temporary files
- [ ] Add loading states and disabled button states
- [ ] Test with various image sizes and audio formats
- [ ] Add VoiceOver accessibility labels
- [ ] Test on iPhone and iPad

## File Structure

```
SongCover/
├── SongCoverApp.swift
├── ContentView.swift
├── Models/
│   └── AppState.swift
├── Views/
│   ├── CropView.swift
│   ├── AudioPickerView.swift
│   ├── VideoPreviewView.swift
│   └── ShareSheet.swift
├── Services/
│   └── VideoGenerator.swift
├── Extensions/
│   └── UIImage+Crop.swift
└── Resources/
    └── Assets.xcassets
```

## Dependencies

None - uses only Apple frameworks:
- SwiftUI
- PhotosUI
- UniformTypeIdentifiers
- AVFoundation
- CoreVideo
- CoreMedia

## Acceptance Criteria

### Functional Requirements
- [ ] User can select any image from photo library
- [ ] User can crop image to 4:5 ratio with pan/zoom gestures
- [ ] User can select audio files (MP3, M4A, WAV, AAC, AIFF)
- [ ] App generates MP4 video with cropped image + audio
- [ ] Video duration matches audio duration
- [ ] User can preview generated video before sharing
- [ ] User can share video via system share sheet
- [ ] Video plays correctly in Instagram

### Non-Functional Requirements
- [ ] Video generation completes within 1 second per minute of audio
- [ ] App handles images up to 48MP without crashing
- [ ] App handles audio files up to 100MB
- [ ] Memory usage stays under 200MB during generation
- [ ] All UI elements have accessibility labels

### Quality Gates
- [ ] App builds without warnings
- [ ] All features work on iPhone 14 and iPad
- [ ] No memory leaks (verified with Instruments)
- [ ] VoiceOver navigation works for all screens

## Risk Analysis

| Risk | Likelihood | Impact | Mitigation |
|------|------------|--------|------------|
| Memory pressure with large images | Medium | High | Downsample images before processing |
| Long generation time for long audio | Medium | Medium | Show progress bar, allow cancellation |
| Unsupported audio format | Low | Medium | Validate format early, show clear error |
| Instagram rejects video | Low | High | Test with actual Instagram uploads |

## Open Questions (Resolved)

1. **Video duration**: Matches audio duration exactly
2. **Selection order**: Either order allowed, both displayed on main screen
3. **Preview**: Yes, video preview with playback before sharing
4. **Frame rate**: 30 fps (could optimize to lower for static content)
5. **Audio trimming**: Out of scope for MVP, users trim in other apps

## ERD (Not Applicable)

This app has no persistent data model - all state is transient and held in memory during the session.

## References

### Internal References
- N/A (greenfield project)

### External References
- [AVAssetWriter Documentation](https://developer.apple.com/documentation/avfoundation/avassetwriter)
- [PhotosPicker SwiftUI](https://developer.apple.com/documentation/photokit/photospicker)
- [UIDocumentPickerViewController](https://developer.apple.com/documentation/uikit/uidocumentpickerviewcontroller)
- [Instagram Video Specifications 2025](https://help.instagram.com/1038071743007909)
- [IMG.LY: How to Make Videos from Still Images](https://img.ly/blog/how-to-make-videos-from-still-images-with-avfoundation-and-swift/)

---

**Plan Created**: December 5, 2025
**Estimated Complexity**: Medium (2-3 days for experienced iOS developer)

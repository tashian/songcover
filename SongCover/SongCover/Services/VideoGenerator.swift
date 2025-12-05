import AVFoundation
import CoreVideo
import UIKit

/// An actor that generates MP4 videos from a static image and audio file.
/// Uses AVAssetWriter for efficient video encoding with H.264 codec.
actor VideoGenerator {

    enum GenerationError: LocalizedError {
        case cannotCreateWriter(Error?)
        case cannotAddVideoInput
        case cannotAddAudioInput
        case cannotLoadAudioTrack
        case cannotCreatePixelBuffer
        case cannotCreateAudioReader(Error)
        case writingFailed(Error?)
        case cancelled

        var errorDescription: String? {
            switch self {
            case .cannotCreateWriter(let error):
                return "Cannot create video writer: \(error?.localizedDescription ?? "unknown error")"
            case .cannotAddVideoInput:
                return "Cannot add video input to writer"
            case .cannotAddAudioInput:
                return "Cannot add audio input to writer"
            case .cannotLoadAudioTrack:
                return "Cannot load audio track from file"
            case .cannotCreatePixelBuffer:
                return "Cannot create pixel buffer for video frames"
            case .cannotCreateAudioReader(let error):
                return "Cannot read audio file: \(error.localizedDescription)"
            case .writingFailed(let error):
                return "Video writing failed: \(error?.localizedDescription ?? "unknown error")"
            case .cancelled:
                return "Video generation was cancelled"
            }
        }
    }

    // Video settings for Instagram portrait
    private let videoWidth = 1080
    private let videoHeight = 1350
    private let frameRate: Int32 = 30
    private let videoBitRate = 3_500_000 // 3.5 Mbps

    // Audio settings
    private let audioSampleRate = 44100.0
    private let audioChannels: UInt32 = 2
    private let audioBitRate = 128_000

    /// Generates an MP4 video from a static image and audio file.
    ///
    /// - Parameters:
    ///   - image: The cropped image to use as the video frame (should be 1080x1350)
    ///   - audioURL: URL to the audio file
    ///   - outputURL: Where to write the generated video
    ///   - progress: Callback with progress from 0.0 to 1.0
    func generateVideo(
        from image: UIImage,
        audioURL: URL,
        outputURL: URL,
        progress: @escaping @Sendable (Double) -> Void
    ) async throws {
        // Clean up any existing file
        try? FileManager.default.removeItem(at: outputURL)

        // Load audio asset and get duration
        let audioAsset = AVURLAsset(url: audioURL)
        let duration = try await audioAsset.load(.duration)
        let durationSeconds = CMTimeGetSeconds(duration)

        // Create asset writer
        let writer: AVAssetWriter
        do {
            writer = try AVAssetWriter(url: outputURL, fileType: .mp4)
        } catch {
            throw GenerationError.cannotCreateWriter(error)
        }

        // Configure video input
        let videoSettings: [String: Any] = [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: videoWidth,
            AVVideoHeightKey: videoHeight,
            AVVideoCompressionPropertiesKey: [
                AVVideoAverageBitRateKey: videoBitRate,
                AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel,
                AVVideoMaxKeyFrameIntervalKey: frameRate
            ]
        ]

        let videoInput = AVAssetWriterInput(
            mediaType: .video,
            outputSettings: videoSettings
        )
        videoInput.expectsMediaDataInRealTime = false

        // Configure pixel buffer adaptor
        let pixelBufferAttributes: [String: Any] = [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            kCVPixelBufferWidthKey as String: videoWidth,
            kCVPixelBufferHeightKey as String: videoHeight,
            kCVPixelBufferCGImageCompatibilityKey as String: true,
            kCVPixelBufferCGBitmapContextCompatibilityKey as String: true
        ]

        let pixelBufferAdaptor = AVAssetWriterInputPixelBufferAdaptor(
            assetWriterInput: videoInput,
            sourcePixelBufferAttributes: pixelBufferAttributes
        )

        // Configure audio input
        let audioSettings: [String: Any] = [
            AVFormatIDKey: kAudioFormatMPEG4AAC,
            AVSampleRateKey: audioSampleRate,
            AVNumberOfChannelsKey: audioChannels,
            AVEncoderBitRateKey: audioBitRate
        ]

        let audioInput = AVAssetWriterInput(
            mediaType: .audio,
            outputSettings: audioSettings
        )
        audioInput.expectsMediaDataInRealTime = false

        // Add inputs to writer
        guard writer.canAdd(videoInput) else {
            throw GenerationError.cannotAddVideoInput
        }
        writer.add(videoInput)

        guard writer.canAdd(audioInput) else {
            throw GenerationError.cannotAddAudioInput
        }
        writer.add(audioInput)

        // Start writing
        guard writer.startWriting() else {
            throw GenerationError.cannotCreateWriter(writer.error)
        }
        writer.startSession(atSourceTime: .zero)

        // Write video frames (70% of progress)
        try await writeVideoFrames(
            image: image,
            adaptor: pixelBufferAdaptor,
            duration: duration
        ) { frameProgress in
            progress(frameProgress * 0.7)
        }
        videoInput.markAsFinished()

        // Write audio samples (30% of progress)
        try await writeAudioSamples(
            from: audioAsset,
            to: audioInput,
            duration: durationSeconds
        ) { audioProgress in
            progress(0.7 + audioProgress * 0.3)
        }
        audioInput.markAsFinished()

        // Finish writing
        await writer.finishWriting()

        if writer.status == .failed {
            throw GenerationError.writingFailed(writer.error)
        }

        progress(1.0)
    }

    // MARK: - Private Methods

    private func writeVideoFrames(
        image: UIImage,
        adaptor: AVAssetWriterInputPixelBufferAdaptor,
        duration: CMTime,
        progress: @escaping (Double) -> Void
    ) async throws {
        // Wait for pixel buffer pool to be created
        var attempts = 0
        while adaptor.pixelBufferPool == nil && attempts < 10 {
            try await Task.sleep(nanoseconds: 50_000_000) // 50ms
            attempts += 1
        }

        guard let pixelBufferPool = adaptor.pixelBufferPool else {
            throw GenerationError.cannotCreatePixelBuffer
        }

        let frameDuration = CMTime(value: 1, timescale: frameRate)
        let totalFrames = Int(CMTimeGetSeconds(duration) * Double(frameRate))
        var currentTime = CMTime.zero
        var frameCount = 0

        // Pre-render the image to a pixel buffer template
        guard let templateBuffer = createPixelBuffer(from: image, pool: pixelBufferPool) else {
            throw GenerationError.cannotCreatePixelBuffer
        }

        while CMTimeCompare(currentTime, duration) < 0 {
            // Check for cancellation
            try Task.checkCancellation()

            // Wait until ready for more data
            while !adaptor.assetWriterInput.isReadyForMoreMediaData {
                try await Task.sleep(nanoseconds: 10_000_000) // 10ms
            }

            // Append the frame
            adaptor.append(templateBuffer, withPresentationTime: currentTime)

            currentTime = CMTimeAdd(currentTime, frameDuration)
            frameCount += 1

            // Update progress periodically
            if frameCount % 10 == 0 {
                let frameProgress = Double(frameCount) / Double(max(1, totalFrames))
                progress(min(1.0, frameProgress))
            }
        }

        progress(1.0)
    }

    private func createPixelBuffer(from image: UIImage, pool: CVPixelBufferPool) -> CVPixelBuffer? {
        var pixelBuffer: CVPixelBuffer?
        let status = CVPixelBufferPoolCreatePixelBuffer(
            kCFAllocatorDefault,
            pool,
            &pixelBuffer
        )

        guard status == kCVReturnSuccess, let buffer = pixelBuffer else {
            return nil
        }

        CVPixelBufferLockBaseAddress(buffer, [])
        defer { CVPixelBufferUnlockBaseAddress(buffer, []) }

        let width = CVPixelBufferGetWidth(buffer)
        let height = CVPixelBufferGetHeight(buffer)

        guard let context = CGContext(
            data: CVPixelBufferGetBaseAddress(buffer),
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: CVPixelBufferGetBytesPerRow(buffer),
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
        ) else {
            return nil
        }

        guard let cgImage = image.cgImage else {
            return nil
        }

        // Draw the image into the buffer
        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))

        return buffer
    }

    private func writeAudioSamples(
        from asset: AVAsset,
        to input: AVAssetWriterInput,
        duration: Double,
        progress: @escaping (Double) -> Void
    ) async throws {
        // Load audio tracks
        let audioTracks = try await asset.loadTracks(withMediaType: .audio)
        guard let audioTrack = audioTracks.first else {
            throw GenerationError.cannotLoadAudioTrack
        }

        // Create reader
        let reader: AVAssetReader
        do {
            reader = try AVAssetReader(asset: asset)
        } catch {
            throw GenerationError.cannotCreateAudioReader(error)
        }

        // Configure output to get PCM samples
        let outputSettings: [String: Any] = [
            AVFormatIDKey: kAudioFormatLinearPCM,
            AVSampleRateKey: audioSampleRate,
            AVNumberOfChannelsKey: audioChannels,
            AVLinearPCMBitDepthKey: 16,
            AVLinearPCMIsFloatKey: false,
            AVLinearPCMIsBigEndianKey: false,
            AVLinearPCMIsNonInterleaved: false
        ]

        let output = AVAssetReaderTrackOutput(
            track: audioTrack,
            outputSettings: outputSettings
        )

        guard reader.canAdd(output) else {
            throw GenerationError.cannotLoadAudioTrack
        }
        reader.add(output)

        guard reader.startReading() else {
            throw GenerationError.cannotCreateAudioReader(reader.error ?? GenerationError.cannotLoadAudioTrack)
        }

        var samplesWritten: Double = 0
        let estimatedSamples = duration * audioSampleRate

        while let sampleBuffer = output.copyNextSampleBuffer() {
            // Check for cancellation
            try Task.checkCancellation()

            // Wait until ready
            while !input.isReadyForMoreMediaData {
                try await Task.sleep(nanoseconds: 10_000_000) // 10ms
            }

            input.append(sampleBuffer)

            // Estimate progress based on samples
            let numSamples = CMSampleBufferGetNumSamples(sampleBuffer)
            samplesWritten += Double(numSamples)
            progress(min(1.0, samplesWritten / estimatedSamples))
        }

        progress(1.0)
    }
}

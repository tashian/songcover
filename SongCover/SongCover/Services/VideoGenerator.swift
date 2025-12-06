import AVFoundation
import UIKit
import SwiftVideoGenerator

/// Generates MP4 videos from a static image and audio file using SwiftVideoGenerator.
class VideoGenerator {

    enum GenerationError: LocalizedError {
        case cannotCreateImage
        case cannotLoadAudio
        case exportFailed(Error?)
        case cancelled

        var errorDescription: String? {
            switch self {
            case .cannotCreateImage:
                return "Cannot process image for video"
            case .cannotLoadAudio:
                return "Cannot load audio file"
            case .exportFailed(let error):
                return "Export failed: \(error?.localizedDescription ?? "unknown error")"
            case .cancelled:
                return "Video generation was cancelled"
            }
        }
    }

    // Video settings for Instagram Reel (9:16 ratio)
    private let videoSize = CGSize(width: 1080, height: 1920)

    /// Generates an MP4 video from a static image and audio file.
    func generateVideo(
        from image: UIImage,
        audioURL: URL,
        outputURL: URL,
        progress: @escaping @Sendable (Double) -> Void
    ) async throws {
        // Clean up any existing file
        try? FileManager.default.removeItem(at: outputURL)

        // Normalize the image orientation and resize to exact video dimensions
        let normalizedImage = normalizeOrientation(image)
        let resizedImage = resizeImageToVideoSize(normalizedImage)

        // Disable library's own image optimization since we pre-processed the image
        VideoGeneratorLibrary.shouldOptimiseImageForVideo = false
        VideoGeneratorLibrary.scaleWidth = nil

        // Use continuation to bridge callback-based API to async/await
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            VideoGeneratorLibrary.current.generate(
                withImages: [resizedImage],
                andAudios: [audioURL],
                andType: .single,
                { progressValue in
                    DispatchQueue.main.async {
                        progress(Double(progressValue.fractionCompleted))
                    }
                },
                outcome: { result in
                    switch result {
                    case .success(let generatedURL):
                        // Move the generated file to our desired output location
                        do {
                            try? FileManager.default.removeItem(at: outputURL)
                            try FileManager.default.moveItem(at: generatedURL, to: outputURL)
                            DispatchQueue.main.async {
                                progress(1.0)
                            }
                            continuation.resume()
                        } catch {
                            continuation.resume(throwing: GenerationError.exportFailed(error))
                        }
                    case .failure(let error):
                        continuation.resume(throwing: GenerationError.exportFailed(error))
                    }
                }
            )
        }
    }

    /// Resizes the image to exactly fill the video dimensions (1080x1350)
    private func resizeImageToVideoSize(_ image: UIImage) -> UIImage {
        let targetSize = videoSize

        // Calculate scale to fill (not fit) the target size
        let widthRatio = targetSize.width / image.size.width
        let heightRatio = targetSize.height / image.size.height
        let scale = max(widthRatio, heightRatio)

        let scaledWidth = image.size.width * scale
        let scaledHeight = image.size.height * scale

        // Center the image in the target rect
        let x = (targetSize.width - scaledWidth) / 2
        let y = (targetSize.height - scaledHeight) / 2

        UIGraphicsBeginImageContextWithOptions(targetSize, true, 1.0)
        image.draw(in: CGRect(x: x, y: y, width: scaledWidth, height: scaledHeight))
        let resizedImage = UIGraphicsGetImageFromCurrentImageContext()
        UIGraphicsEndImageContext()

        return resizedImage ?? image
    }

    private func normalizeOrientation(_ image: UIImage) -> UIImage {
        guard image.imageOrientation != .up else {
            return image
        }

        UIGraphicsBeginImageContextWithOptions(image.size, false, image.scale)
        image.draw(in: CGRect(origin: .zero, size: image.size))
        let normalizedImage = UIGraphicsGetImageFromCurrentImageContext()
        UIGraphicsEndImageContext()

        return normalizedImage ?? image
    }
}

// Type alias to avoid naming conflict with our class
typealias VideoGeneratorLibrary = SwiftVideoGenerator.VideoGenerator

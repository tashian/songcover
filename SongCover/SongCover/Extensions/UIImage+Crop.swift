import UIKit

extension UIImage {

    /// Crops the image to Instagram portrait dimensions (1080x1350, 4:5 ratio)
    /// based on the user's pan/zoom gestures in CropView.
    ///
    /// - Parameters:
    ///   - scale: The zoom scale applied by the user (1.0 = original size)
    ///   - offset: The pan offset applied by the user
    ///   - viewSize: The size of the crop frame in screen points
    /// - Returns: A new UIImage cropped to 1080x1350, or nil if cropping fails
    func cropToInstagramPortrait(
        scale: CGFloat,
        offset: CGSize,
        viewSize: CGSize
    ) -> UIImage? {
        let targetWidth: CGFloat = 1080
        let targetHeight: CGFloat = 1350

        // Normalize image orientation first to ensure cgImage matches visual orientation
        let normalizedImage = normalizedOrientation()
        guard let cgImage = normalizedImage.cgImage else { return nil }
        guard viewSize.width > 0, viewSize.height > 0 else { return nil }

        let imageWidth = CGFloat(cgImage.width)
        let imageHeight = CGFloat(cgImage.height)

        // Calculate how the image fills the view at scale 1.0
        // (scaledToFill behavior)
        let imageAspect = imageWidth / imageHeight
        let viewAspect = viewSize.width / viewSize.height

        let baseScale: CGFloat
        if imageAspect > viewAspect {
            // Image is wider - height fills the view
            baseScale = viewSize.height / imageHeight
        } else {
            // Image is taller - width fills the view
            baseScale = viewSize.width / imageWidth
        }

        // Total scale from original image to screen
        let totalScale = baseScale * scale

        // Size of original image as displayed on screen
        let displayedWidth = imageWidth * totalScale
        let displayedHeight = imageHeight * totalScale

        // Center of the displayed image
        let displayedCenterX = displayedWidth / 2
        let displayedCenterY = displayedHeight / 2

        // The crop frame is centered in the view, so its center is at viewSize/2
        // But the image is offset by the user's pan gesture
        // The crop frame center in displayed-image coordinates:
        let cropCenterX = displayedCenterX - offset.width
        let cropCenterY = displayedCenterY - offset.height

        // Convert crop frame bounds to displayed-image coordinates
        let cropLeft = cropCenterX - viewSize.width / 2
        let cropTop = cropCenterY - viewSize.height / 2

        // Convert to original image coordinates
        let sourceX = cropLeft / totalScale
        let sourceY = cropTop / totalScale
        let sourceWidth = viewSize.width / totalScale
        let sourceHeight = viewSize.height / totalScale

        // Clamp to image bounds
        let clampedX = max(0, min(sourceX, imageWidth - sourceWidth))
        let clampedY = max(0, min(sourceY, imageHeight - sourceHeight))
        let clampedWidth = min(sourceWidth, imageWidth - clampedX)
        let clampedHeight = min(sourceHeight, imageHeight - clampedY)

        let cropRect = CGRect(
            x: clampedX,
            y: clampedY,
            width: clampedWidth,
            height: clampedHeight
        )

        // Crop the source image
        guard let croppedCGImage = cgImage.cropping(to: cropRect) else {
            return nil
        }

        // Scale to exact target dimensions (1080x1350)
        UIGraphicsBeginImageContextWithOptions(
            CGSize(width: targetWidth, height: targetHeight),
            true,
            1.0
        )
        defer { UIGraphicsEndImageContext() }

        guard let context = UIGraphicsGetCurrentContext() else { return nil }

        // High quality scaling
        context.interpolationQuality = .high

        // UIKit coordinates are flipped relative to Core Graphics
        context.translateBy(x: 0, y: targetHeight)
        context.scaleBy(x: 1, y: -1)

        context.draw(
            croppedCGImage,
            in: CGRect(x: 0, y: 0, width: targetWidth, height: targetHeight)
        )

        return UIGraphicsGetImageFromCurrentImageContext()
    }

    /// Creates a pixel buffer from this image for video frame generation.
    /// The image should already be 1080x1350 for best results.
    ///
    /// - Parameter pool: The CVPixelBufferPool to allocate from
    /// - Returns: A CVPixelBuffer containing the image, or nil if creation fails
    func toPixelBuffer(pool: CVPixelBufferPool) -> CVPixelBuffer? {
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

        guard let context = CGContext(
            data: CVPixelBufferGetBaseAddress(buffer),
            width: CVPixelBufferGetWidth(buffer),
            height: CVPixelBufferGetHeight(buffer),
            bitsPerComponent: 8,
            bytesPerRow: CVPixelBufferGetBytesPerRow(buffer),
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
        ) else {
            return nil
        }

        guard let cgImage = self.cgImage else { return nil }

        let width = CVPixelBufferGetWidth(buffer)
        let height = CVPixelBufferGetHeight(buffer)

        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))

        return buffer
    }

    /// Returns a new image with normalized orientation (always .up).
    /// This ensures the pixel data matches the visual representation.
    func normalizedOrientation() -> UIImage {
        guard imageOrientation != .up else { return self }

        UIGraphicsBeginImageContextWithOptions(size, false, scale)
        draw(in: CGRect(origin: .zero, size: size))
        let normalizedImage = UIGraphicsGetImageFromCurrentImageContext()
        UIGraphicsEndImageContext()

        return normalizedImage ?? self
    }
}

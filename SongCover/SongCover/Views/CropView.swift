import SwiftUI

struct CropView: View {
    let image: UIImage
    @Binding var croppedImage: UIImage?
    @Environment(\.dismiss) private var dismiss

    @State private var scale: CGFloat = 1.0
    @State private var lastScale: CGFloat = 1.0
    @State private var offset: CGSize = .zero
    @State private var lastOffset: CGSize = .zero
    @State private var cropFrameSize: CGSize = .zero

    private let aspectRatio: CGFloat = 4.0 / 5.0 // Instagram portrait

    var body: some View {
        GeometryReader { geometry in
            let availableWidth = geometry.size.width - 40
            let availableHeight = geometry.size.height - 100
            let cropWidth = min(availableWidth, availableHeight * aspectRatio)
            let cropHeight = cropWidth / aspectRatio

            ZStack {
                Color.black.ignoresSafeArea()

                // Image layer
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .scaleEffect(scale)
                    .offset(offset)
                    .frame(width: cropWidth, height: cropHeight)
                    .clipped()
                    .gesture(dragGesture)
                    .gesture(magnificationGesture)
                    .accessibilityLabel("Image to crop")
                    .accessibilityHint("Pinch to zoom, drag to position")

                // Crop frame overlay
                RoundedRectangle(cornerRadius: 4)
                    .stroke(Color.white, lineWidth: 2)
                    .frame(width: cropWidth, height: cropHeight)

                // Corner indicators
                cropCorners(width: cropWidth, height: cropHeight)

                // Instruction text
                VStack {
                    Spacer()
                    Text("Pinch to zoom, drag to position")
                        .font(.caption)
                        .foregroundColor(.white.opacity(0.7))
                        .padding(.bottom, 20)
                }
            }
            .onAppear {
                cropFrameSize = CGSize(width: cropWidth, height: cropHeight)
                calculateInitialScale()
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") {
                    dismiss()
                }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Done") {
                    croppedImage = cropImage()
                    dismiss()
                }
            }
        }
    }

    // MARK: - Gestures

    private var dragGesture: some Gesture {
        DragGesture()
            .onChanged { value in
                offset = CGSize(
                    width: lastOffset.width + value.translation.width,
                    height: lastOffset.height + value.translation.height
                )
            }
            .onEnded { _ in
                lastOffset = offset
                constrainOffset()
            }
    }

    private var magnificationGesture: some Gesture {
        MagnificationGesture()
            .onChanged { value in
                let newScale = lastScale * value
                scale = max(1.0, min(newScale, 5.0)) // Limit zoom between 1x and 5x
            }
            .onEnded { _ in
                lastScale = scale
                constrainOffset()
            }
    }

    // MARK: - UI Components

    private func cropCorners(width: CGFloat, height: CGFloat) -> some View {
        let cornerSize: CGFloat = 20
        let cornerWidth: CGFloat = 3

        return ZStack {
            // Top-left
            Path { path in
                path.move(to: CGPoint(x: -width/2, y: -height/2 + cornerSize))
                path.addLine(to: CGPoint(x: -width/2, y: -height/2))
                path.addLine(to: CGPoint(x: -width/2 + cornerSize, y: -height/2))
            }
            .stroke(Color.white, lineWidth: cornerWidth)

            // Top-right
            Path { path in
                path.move(to: CGPoint(x: width/2 - cornerSize, y: -height/2))
                path.addLine(to: CGPoint(x: width/2, y: -height/2))
                path.addLine(to: CGPoint(x: width/2, y: -height/2 + cornerSize))
            }
            .stroke(Color.white, lineWidth: cornerWidth)

            // Bottom-left
            Path { path in
                path.move(to: CGPoint(x: -width/2, y: height/2 - cornerSize))
                path.addLine(to: CGPoint(x: -width/2, y: height/2))
                path.addLine(to: CGPoint(x: -width/2 + cornerSize, y: height/2))
            }
            .stroke(Color.white, lineWidth: cornerWidth)

            // Bottom-right
            Path { path in
                path.move(to: CGPoint(x: width/2 - cornerSize, y: height/2))
                path.addLine(to: CGPoint(x: width/2, y: height/2))
                path.addLine(to: CGPoint(x: width/2, y: height/2 - cornerSize))
            }
            .stroke(Color.white, lineWidth: cornerWidth)
        }
    }

    // MARK: - Helpers

    private func calculateInitialScale() {
        guard cropFrameSize.width > 0, cropFrameSize.height > 0 else { return }

        let imageAspect = image.size.width / image.size.height
        let cropAspect = aspectRatio

        if imageAspect > cropAspect {
            // Image is wider than crop frame - scale to fit height
            scale = 1.0
        } else {
            // Image is taller than crop frame - scale to fit width
            scale = 1.0
        }
        lastScale = scale
    }

    private func constrainOffset() {
        // Keep the image within bounds so the crop frame is always filled
        let scaledWidth = image.size.width * scale
        let scaledHeight = image.size.height * scale

        let maxOffsetX = max(0, (scaledWidth - cropFrameSize.width) / 2)
        let maxOffsetY = max(0, (scaledHeight - cropFrameSize.height) / 2)

        offset.width = min(maxOffsetX, max(-maxOffsetX, offset.width))
        offset.height = min(maxOffsetY, max(-maxOffsetY, offset.height))
        lastOffset = offset
    }

    private func cropImage() -> UIImage {
        image.cropToInstagramPortrait(
            scale: scale,
            offset: offset,
            viewSize: cropFrameSize
        ) ?? image
    }
}

#Preview {
    NavigationStack {
        CropView(
            image: UIImage(systemName: "photo")!,
            croppedImage: .constant(nil)
        )
    }
}

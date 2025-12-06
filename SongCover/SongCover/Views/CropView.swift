import SwiftUI

struct CropView: View {
    let image: UIImage
    @Binding var croppedImage: UIImage?
    @Environment(\.dismiss) private var dismiss

    @State private var scale: CGFloat = 1.0
    @State private var lastScale: CGFloat = 1.0
    @State private var offset: CGSize = .zero
    @State private var lastOffset: CGSize = .zero
    @State private var viewSize: CGSize = .zero

    private let aspectRatio: CGFloat = 4.0 / 5.0 // Instagram portrait (width/height)

    private var cropWidth: CGFloat {
        guard viewSize.width > 40, viewSize.height > 100 else { return 300 }
        let availableWidth = viewSize.width - 40
        let availableHeight = viewSize.height - 100
        return min(availableWidth, availableHeight * aspectRatio)
    }

    private var cropHeight: CGFloat {
        cropWidth / aspectRatio
    }

    var body: some View {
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
                .contentShape(Rectangle())
                .gesture(dragGesture)
                .gesture(magnificationGesture)
                .accessibilityLabel("Image to crop")
                .accessibilityHint("Pinch to zoom, drag to position")

            // Crop frame overlay
            RoundedRectangle(cornerRadius: 4)
                .stroke(Color.white, lineWidth: 2)
                .frame(width: cropWidth, height: cropHeight)

            // Instruction text
            VStack {
                Spacer()
                Text("Pinch to zoom, drag to position")
                    .font(.caption)
                    .foregroundColor(.white.opacity(0.7))
                    .padding(.bottom, 40)
            }
        }
        .background(
            GeometryReader { geometry in
                Color.clear
                    .onAppear {
                        viewSize = geometry.size
                    }
                    .onChange(of: geometry.size) { _, newSize in
                        viewSize = newSize
                    }
            }
        )
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") {
                    dismiss()
                }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Done") {
                    croppedImage = performCrop()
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
            }
    }

    private var magnificationGesture: some Gesture {
        MagnificationGesture()
            .onChanged { value in
                let newScale = lastScale * value
                scale = max(1.0, min(newScale, 5.0))
            }
            .onEnded { _ in
                lastScale = scale
            }
    }

    // MARK: - Cropping

    private func performCrop() -> UIImage {
        image.cropToInstagramPortrait(
            scale: scale,
            offset: offset,
            viewSize: CGSize(width: cropWidth, height: cropHeight)
        ) ?? image
    }
}

#Preview {
    NavigationStack {
        CropView(
            image: UIImage(systemName: "photo.fill")!,
            croppedImage: .constant(nil)
        )
    }
}

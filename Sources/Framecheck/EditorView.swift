import FramecheckCore
import SwiftUI

/// The selected photo in a frame of the post's aspect ratio: drag to reposition, pinch or use the
/// slider to zoom, double-click to reset.
struct EditorView: View {
    @Environment(PostProject.self) private var project

    var body: some View {
        @Bindable var project = project

        if let index = project.selectedIndex {
            let photo = project.photos[index]
            VStack(spacing: 0) {
                CropEditor(photo: $project.photos[index], aspect: project.aspect)
                    .id(photo.id)
                Divider()
                HStack(spacing: 14) {
                    Text("Photo \(index + 1) of \(project.photos.count)")
                        .monospacedDigit()
                    Text("\(project.aspect.name) \(project.aspect.label) · exports \(Int(project.aspect.exportSize.width))×\(Int(project.aspect.exportSize.height))")
                        .foregroundStyle(.secondary)
                    Spacer()
                    Image(systemName: "minus.magnifyingglass").foregroundStyle(.secondary)
                    Slider(value: zoomBinding(index), in: 1...CropMath.maxZoom)
                        .frame(width: 160)
                    Image(systemName: "plus.magnifyingglass").foregroundStyle(.secondary)
                    Button("Reset") { project.resetCrop(photo.id) }
                        .disabled(photo.crop == .default)
                }
                .font(.callout)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
            }
        } else {
            ContentUnavailableView("Select a Photo", systemImage: "crop", description: Text("Pick a photo in the sidebar to reframe it."))
        }
    }

    private func zoomBinding(_ index: Int) -> Binding<CGFloat> {
        Binding(
            get: { project.photos[index].crop.zoom },
            set: { zoom in
                var crop = project.photos[index].crop
                crop.zoom = zoom
                project.photos[index].crop = CropMath.clamped(crop, imageSize: project.photos[index].pixelSize, aspect: project.aspect.ratio)
            }
        )
    }
}

private struct CropEditor: View {
    @Binding var photo: Photo
    let aspect: AspectPreset

    @State private var dragStart: CropState?
    @State private var zoomStart: CropState?

    var body: some View {
        GeometryReader { geo in
            let frame = frameSize(in: geo.size)
            let crop = photo.cropRect(for: aspect)
            let imageWidth = frame.width / crop.width
            let imageHeight = frame.height / crop.height
            let offset = CGSize(width: (0.5 - crop.midX) * imageWidth, height: (0.5 - crop.midY) * imageHeight)
            let isInteracting = dragStart != nil || zoomStart != nil

            ZStack {
                // The whole photo, dimmed, so you can see what's being cut off.
                Image(decorative: photo.preview, scale: 1)
                    .resizable()
                    .frame(width: imageWidth, height: imageHeight)
                    .offset(offset)
                    .opacity(0.22)

                Image(decorative: photo.preview, scale: 1)
                    .resizable()
                    .interpolation(.high)
                    .frame(width: imageWidth, height: imageHeight)
                    .offset(offset)
                    .frame(width: frame.width, height: frame.height)
                    .clipped()

                ThirdsGrid()
                    .stroke(.white.opacity(isInteracting ? 0.55 : 0), lineWidth: 0.75)
                    .frame(width: frame.width, height: frame.height)
                    .animation(.easeOut(duration: 0.2), value: isInteracting)

                Rectangle()
                    .strokeBorder(.white.opacity(0.9), lineWidth: 1)
                    .frame(width: frame.width, height: frame.height)
                    .shadow(color: .black.opacity(0.4), radius: 2)
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .background(Color(nsColor: .underPageBackgroundColor))
            .clipped()
            .contentShape(Rectangle())
            .gesture(dragGesture(imageSize: CGSize(width: imageWidth, height: imageHeight)))
            .simultaneousGesture(magnifyGesture)
            .onTapGesture(count: 2) {
                withAnimation(.easeOut(duration: 0.2)) { photo.crop = .default }
            }
            .help("Drag to reposition · pinch to zoom · double-click to reset")
        }
    }

    /// The largest frame of the post's ratio that fits, with some breathing room.
    private func frameSize(in size: CGSize) -> CGSize {
        let available = CGSize(width: max(size.width - 64, 50), height: max(size.height - 64, 50))
        if available.width / available.height > aspect.ratio {
            return CGSize(width: available.height * aspect.ratio, height: available.height)
        }
        return CGSize(width: available.width, height: available.width / aspect.ratio)
    }

    private func dragGesture(imageSize: CGSize) -> some Gesture {
        DragGesture(minimumDistance: 1)
            .onChanged { value in
                let start = dragStart ?? photo.crop
                if dragStart == nil { dragStart = start }
                var next = start
                next.center.x = start.center.x - value.translation.width / imageSize.width
                next.center.y = start.center.y - value.translation.height / imageSize.height
                photo.crop = CropMath.clamped(next, imageSize: photo.pixelSize, aspect: aspect.ratio)
            }
            .onEnded { _ in dragStart = nil }
    }

    private var magnifyGesture: some Gesture {
        MagnifyGesture()
            .onChanged { value in
                let start = zoomStart ?? photo.crop
                if zoomStart == nil { zoomStart = start }
                var next = start
                next.zoom = start.zoom * value.magnification
                photo.crop = CropMath.clamped(next, imageSize: photo.pixelSize, aspect: aspect.ratio)
            }
            .onEnded { _ in zoomStart = nil }
    }
}

private struct ThirdsGrid: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        for i in 1...2 {
            let x = rect.minX + rect.width * CGFloat(i) / 3
            let y = rect.minY + rect.height * CGFloat(i) / 3
            path.move(to: CGPoint(x: x, y: rect.minY))
            path.addLine(to: CGPoint(x: x, y: rect.maxY))
            path.move(to: CGPoint(x: rect.minX, y: y))
            path.addLine(to: CGPoint(x: rect.maxX, y: y))
        }
        return path
    }
}

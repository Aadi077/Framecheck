import FramecheckCore
import SwiftUI

struct PhotoSidebar: View {
    @Environment(PostProject.self) private var project

    var body: some View {
        @Bindable var project = project

        List(selection: $project.selection) {
            Section {
                ForEach(Array(project.photos.enumerated()), id: \.element.id) { index, photo in
                    PhotoRow(photo: photo, index: index, aspect: project.aspect)
                        .tag(photo.id)
                        .contextMenu {
                            Button("Make Cover Photo") { project.makeCover(photo.id) }
                                .disabled(index == 0)
                            Button("Reset Crop") { project.resetCrop(photo.id) }
                            Divider()
                            Button("Remove", role: .destructive) { project.remove([photo.id]) }
                        }
                }
                .onMove { project.move(from: $0, to: $1) }
            } header: {
                HStack {
                    Text(project.aspect.isStory ? "Story" : "Carousel")
                    Spacer()
                    Text("\(project.photos.count)/\(carouselLimit)")
                        .monospacedDigit()
                        .foregroundStyle(project.photos.count > carouselLimit ? .red : .secondary)
                }
            }
        }
        .onDeleteCommand {
            if let id = project.selection { project.remove([id]) }
        }
        .overlay {
            if project.photos.isEmpty {
                Text("Photos you add appear here.\nDrag to reorder.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding()
            }
        }
    }
}

private struct PhotoRow: View {
    let photo: Photo
    let index: Int
    let aspect: AspectPreset

    var body: some View {
        HStack(spacing: 10) {
            Text("\(index + 1)")
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
                .frame(width: 18, alignment: .trailing)
            CroppedImage(image: photo.preview, crop: photo.cropRect(for: aspect))
                .aspectRatio(aspect.ratio, contentMode: .fit)
                .frame(width: 52, height: 52)
                .clipShape(RoundedRectangle(cornerRadius: 3))
            VStack(alignment: .leading, spacing: 2) {
                Text(photo.name)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Text(index == 0 ? "Cover · \(sizeText)" : sizeText)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)
    }

    private var sizeText: String { "\(Int(photo.pixelSize.width))×\(Int(photo.pixelSize.height))" }
}

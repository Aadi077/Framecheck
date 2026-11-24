import FramecheckCore
import SwiftUI

/// A phone mock-up showing the post as it will appear in the feed (or as a story), and on the
/// profile grid.
struct PreviewPane: View {
    enum Mode: String, CaseIterable, Identifiable {
        case post = "Post"
        case grid = "Profile Grid"
        var id: String { rawValue }
    }

    enum Appearance: String, CaseIterable, Identifiable {
        case light = "Light", dark = "Dark"
        var id: String { rawValue }
    }

    let showsPopOutButton: Bool

    @Environment(PostProject.self) private var project
    @Environment(\.openWindow) private var openWindow
    @AppStorage("previewMode") private var mode: Mode = .post
    @AppStorage("previewAppearance") private var appearance: Appearance = .light
    @State private var showDetails = false

    var body: some View {
        VStack(spacing: 12) {
            HStack(spacing: 8) {
                Picker("Preview", selection: $mode) {
                    ForEach(Mode.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()

                Button {
                    appearance = appearance == .light ? .dark : .light
                } label: {
                    Image(systemName: appearance == .light ? "sun.max" : "moon")
                }
                .help("Preview in \(appearance == .light ? "dark" : "light") mode")

                Button { showDetails.toggle() } label: { Image(systemName: "text.bubble") }
                    .help("Edit username and caption")
                    .popover(isPresented: $showDetails, arrowEdge: .bottom) { DetailsForm().environment(project) }

                if showsPopOutButton {
                    Button { openWindow(id: "preview") } label: { Image(systemName: "macwindow.on.rectangle") }
                        .help("Open preview in its own window (⇧⌘P)")
                }
            }
            .buttonStyle(.borderless)
            .padding(.horizontal, 12)

            PhoneFrame {
                switch mode {
                case .post: project.aspect.isStory ? AnyView(StoryScreen()) : AnyView(FeedScreen())
                case .grid: AnyView(GridScreen())
                }
            }
            .environment(\.colorScheme, appearance == .dark ? .dark : .light)
            .padding(.horizontal, 12)
            .padding(.bottom, 12)
        }
        .padding(.top, 10)
    }
}

private struct DetailsForm: View {
    @Environment(PostProject.self) private var project

    var body: some View {
        @Bindable var project = project
        Form {
            TextField("Username", text: $project.username)
            TextField("Caption", text: $project.caption, axis: .vertical)
                .lineLimit(3...8)
        }
        .formStyle(.grouped)
        .frame(width: 320)
    }
}

// MARK: - Phone

/// Lays content out on a 390×844 point screen and scales the whole phone to fit.
private struct PhoneFrame<Content: View>: View {
    @ViewBuilder var content: Content
    private let screen = CGSize(width: 390, height: 844)
    private let bezel: CGFloat = 12

    var body: some View {
        GeometryReader { geo in
            let outer = CGSize(width: screen.width + bezel * 2, height: screen.height + bezel * 2)
            let scale = min(geo.size.width / outer.width, geo.size.height / outer.height, 1.2)
            ZStack {
                RoundedRectangle(cornerRadius: 58, style: .continuous)
                    .fill(Color(white: 0.08))
                content
                    .frame(width: screen.width, height: screen.height)
                    .background(Color(nsColor: .textBackgroundColor))
                    .clipShape(RoundedRectangle(cornerRadius: 47, style: .continuous))
            }
            .frame(width: outer.width, height: outer.height)
            .scaleEffect(scale)
            .frame(width: geo.size.width, height: geo.size.height)
        }
    }
}

private struct StatusBar: View {
    var body: some View {
        HStack {
            Text("9:41").font(.system(size: 16, weight: .semibold))
            Spacer()
            HStack(spacing: 5) {
                Image(systemName: "cellularbars")
                Image(systemName: "wifi")
                Image(systemName: "battery.100")
            }
            .font(.system(size: 14, weight: .semibold))
        }
        .padding(.horizontal, 32)
        .frame(height: 50)
    }
}

private struct TabBar: View {
    var body: some View {
        HStack {
            ForEach(["house.fill", "magnifyingglass", "plus.app", "play.rectangle", "person.crop.circle"], id: \.self) { name in
                Image(systemName: name).frame(maxWidth: .infinity)
            }
        }
        .font(.system(size: 22))
        .padding(.top, 10)
        .frame(height: 80, alignment: .top)
        .overlay(alignment: .top) { Divider() }
    }
}

private struct Avatar: View {
    var size: CGFloat = 32
    var ring = true

    var body: some View {
        Circle()
            .fill(LinearGradient(colors: [Color(white: 0.75), Color(white: 0.6)], startPoint: .top, endPoint: .bottom))
            .overlay(Image(systemName: "person.fill").font(.system(size: size * 0.5)).foregroundStyle(.white))
            .frame(width: size, height: size)
            .padding(ring ? 2.5 : 0)
            .background {
                if ring {
                    Circle().strokeBorder(
                        AngularGradient(colors: [.orange, .pink, .purple, .orange], center: .center),
                        lineWidth: 2
                    )
                }
            }
    }
}

// MARK: - Feed post

private struct FeedScreen: View {
    @Environment(PostProject.self) private var project

    var body: some View {
        VStack(spacing: 0) {
            StatusBar()
            HStack {
                Image(systemName: "chevron.left")
                Spacer()
                Text("Posts").font(.system(size: 16, weight: .semibold))
                Spacer()
                Image(systemName: "chevron.left").hidden()
            }
            .font(.system(size: 20, weight: .medium))
            .padding(.horizontal, 16)
            .frame(height: 44)

            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) {
                    postHeader
                    Carousel()
                    actions
                    captionBlock
                    // The start of the next post, for context.
                    HStack(spacing: 10) {
                        Avatar(size: 32, ring: false)
                        RoundedRectangle(cornerRadius: 3).fill(.quaternary).frame(width: 110, height: 10)
                    }
                    .padding(.horizontal, 12).padding(.top, 20)
                    Rectangle().fill(.quaternary.opacity(0.6)).frame(height: 390).padding(.top, 10)
                }
            }
            TabBar()
        }
        .foregroundStyle(.primary)
    }

    private var postHeader: some View {
        HStack(spacing: 10) {
            Avatar()
            Text(project.username).font(.system(size: 14, weight: .semibold))
            Spacer()
            Image(systemName: "ellipsis").font(.system(size: 16))
        }
        .padding(.horizontal, 12)
        .frame(height: 56)
    }

    private var actions: some View {
        ZStack {
            HStack(spacing: 16) {
                Image(systemName: "heart")
                Image(systemName: "bubble.right")
                Image(systemName: "paperplane")
                Spacer()
                Image(systemName: "bookmark")
            }
            .font(.system(size: 22))
            CarouselDots()
        }
        .padding(.horizontal, 14)
        .frame(height: 46)
    }

    private var captionBlock: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text("1,234 likes").font(.system(size: 14, weight: .semibold))
            (Text(project.username).fontWeight(.semibold) + Text(" ")
                + Text(project.caption.isEmpty ? "Your caption goes here" : project.caption)
                    .foregroundColor(project.caption.isEmpty ? .secondary : .primary))
                .font(.system(size: 14))
                .lineLimit(2)
            Text("View all 48 comments").font(.system(size: 14)).foregroundStyle(.secondary)
            Text("2 hours ago").font(.system(size: 12)).foregroundStyle(.secondary)
        }
        .padding(.horizontal, 14)
    }
}

/// The post's photos at full phone width. Follows the sidebar selection; arrows step through.
private struct Carousel: View {
    @Environment(PostProject.self) private var project
    @State private var isHovering = false

    var body: some View {
        let aspect = project.aspect
        let index = project.selectedIndex ?? 0

        ZStack {
            if project.photos.indices.contains(index) {
                let photo = project.photos[index]
                CroppedImage(image: photo.preview, crop: photo.cropRect(for: aspect))
            } else {
                Rectangle().fill(.quaternary)
                    .overlay(Image(systemName: "photo").font(.system(size: 40)).foregroundStyle(.secondary))
            }
        }
        .aspectRatio(aspect.ratio, contentMode: .fit)
        .frame(maxWidth: .infinity)
        .overlay(alignment: .topTrailing) {
            if project.photos.count > 1 {
                Text("\(index + 1)/\(project.photos.count)")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 9).padding(.vertical, 4)
                    .background(.black.opacity(0.65), in: Capsule())
                    .padding(12)
            }
        }
        .overlay {
            if project.photos.count > 1 && isHovering {
                HStack {
                    arrow("chevron.left", step: -1).opacity(index > 0 ? 1 : 0)
                    Spacer()
                    arrow("chevron.right", step: 1).opacity(index < project.photos.count - 1 ? 1 : 0)
                }
                .padding(.horizontal, 10)
            }
        }
        .onHover { isHovering = $0 }
    }

    private func arrow(_ name: String, step: Int) -> some View {
        Button { project.selectNeighbor(step) } label: {
            Image(systemName: name)
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(.black.opacity(0.7))
                .frame(width: 28, height: 28)
                .background(.white.opacity(0.85), in: Circle())
        }
        .buttonStyle(.plain)
    }
}

private struct CarouselDots: View {
    @Environment(PostProject.self) private var project

    var body: some View {
        let count = project.photos.count
        let current = project.selectedIndex ?? 0
        if count > 1 {
            HStack(spacing: 4) {
                ForEach(0..<min(count, carouselLimit), id: \.self) { i in
                    Circle()
                        .fill(i == current ? Color.blue : Color.secondary.opacity(0.4))
                        .frame(width: 6, height: 6)
                }
            }
        }
    }
}

// MARK: - Story

private struct StoryScreen: View {
    @Environment(PostProject.self) private var project

    var body: some View {
        let index = project.selectedIndex ?? 0
        VStack(spacing: 0) {
            StatusBar().foregroundStyle(.white)
            ZStack(alignment: .top) {
                Group {
                    if project.photos.indices.contains(index) {
                        let photo = project.photos[index]
                        CroppedImage(image: photo.preview, crop: photo.cropRect(for: .story))
                    } else {
                        Rectangle().fill(Color(white: 0.2))
                    }
                }
                .aspectRatio(AspectPreset.story.ratio, contentMode: .fit)
                .clipShape(RoundedRectangle(cornerRadius: 10))

                VStack(spacing: 10) {
                    HStack(spacing: 3) {
                        ForEach(0..<max(project.photos.count, 1), id: \.self) { i in
                            Capsule()
                                .fill(.white.opacity(i <= index ? 0.95 : 0.4))
                                .frame(height: 2.5)
                        }
                    }
                    .shadow(color: .black.opacity(0.35), radius: 2)
                    HStack(spacing: 8) {
                        Avatar(size: 30, ring: false)
                        Text(project.username).font(.system(size: 14, weight: .semibold))
                        Text("2h").font(.system(size: 14)).opacity(0.75)
                        Spacer()
                        Image(systemName: "ellipsis")
                        Image(systemName: "xmark").font(.system(size: 20))
                    }
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.35), radius: 3)
                }
                .padding(.horizontal, 10)
                .padding(.top, 10)
            }
            .contentShape(Rectangle())
            .onTapGesture { project.selectNeighbor(1) }

            HStack(spacing: 14) {
                Text("Send message")
                    .font(.system(size: 14))
                    .foregroundStyle(.white.opacity(0.8))
                    .padding(.horizontal, 16)
                    .frame(maxWidth: .infinity, minHeight: 42, alignment: .leading)
                    .overlay(Capsule().strokeBorder(.white.opacity(0.6), lineWidth: 1))
                Image(systemName: "heart")
                Image(systemName: "paperplane")
            }
            .font(.system(size: 22))
            .foregroundStyle(.white)
            .padding(.horizontal, 12)
            .padding(.top, 12)
            Spacer(minLength: 0)
        }
        .background(Color.black)
    }
}

// MARK: - Profile grid

private struct GridScreen: View {
    @Environment(PostProject.self) private var project
    @AppStorage("gridSeparatePosts") private var separatePosts = false

    var body: some View {
        VStack(spacing: 0) {
            StatusBar()
            HStack {
                Image(systemName: "lock").font(.system(size: 14))
                Text(project.username).font(.system(size: 20, weight: .bold))
                Image(systemName: "chevron.down").font(.system(size: 12, weight: .bold))
                Spacer()
                Image(systemName: "plus.app")
                Image(systemName: "line.3.horizontal")
            }
            .font(.system(size: 22))
            .padding(.horizontal, 16)
            .frame(height: 44)

            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) {
                    header
                    Toggle("Show photos as separate posts", isOn: $separatePosts)
                        .toggleStyle(.switch)
                        .controlSize(.mini)
                        .font(.system(size: 12))
                        .padding(.horizontal, 16).padding(.vertical, 10)
                    HStack {
                        Image(systemName: "squareshape.split.3x3").frame(maxWidth: .infinity)
                        Image(systemName: "play.rectangle").frame(maxWidth: .infinity).foregroundStyle(.secondary)
                        Image(systemName: "person.crop.square").frame(maxWidth: .infinity).foregroundStyle(.secondary)
                    }
                    .font(.system(size: 20))
                    .frame(height: 44)
                    .overlay(alignment: .bottom) {
                        Rectangle().fill(.primary).frame(width: 130, height: 1).frame(maxWidth: .infinity, alignment: .leading)
                    }
                    grid
                }
            }
            TabBar()
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 20) {
                Avatar(size: 80)
                Spacer(minLength: 8)
                stat(postCount, "posts")
                stat(1_024, "followers")
                stat(512, "following")
                Spacer()
            }
            Text("Your Name").font(.system(size: 14, weight: .semibold))
            Text("Bio line goes here ✨").font(.system(size: 14))
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
    }

    private var postCount: Int {
        (separatePosts ? project.photos.count : (project.photos.isEmpty ? 0 : 1)) + 24
    }

    private func stat(_ value: Int, _ label: String) -> some View {
        VStack(spacing: 2) {
            Text(value.formatted()).font(.system(size: 16, weight: .semibold))
            Text(label).font(.system(size: 13))
        }
        .lineLimit(1)
        .fixedSize()
    }

    /// Newest first: the new post(s) at the top-left, then placeholders for existing posts.
    private var grid: some View {
        let aspect = project.aspect
        let newPosts: [Photo] = separatePosts ? Array(project.photos.reversed()) : Array(project.photos.prefix(1))
        let placeholders = max(12 - newPosts.count, 6)

        return LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 2), count: 3), spacing: 2) {
            ForEach(newPosts) { photo in
                CroppedImage(image: photo.preview, crop: photo.gridRect(for: aspect))
                    .aspectRatio(gridTileRatio, contentMode: .fit)
                    .overlay(alignment: .topTrailing) {
                        if !separatePosts && project.photos.count > 1 {
                            Image(systemName: "square.fill.on.square.fill")
                                .font(.system(size: 14))
                                .foregroundStyle(.white)
                                .shadow(radius: 2)
                                .padding(7)
                        }
                    }
            }
            ForEach(0..<placeholders, id: \.self) { i in
                Rectangle()
                    .fill(Color.secondary.opacity(i % 2 == 0 ? 0.16 : 0.24))
                    .aspectRatio(gridTileRatio, contentMode: .fit)
            }
        }
    }
}

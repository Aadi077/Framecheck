import CoreGraphics

/// The aspect ratios Instagram accepts for posts and stories.
public enum AspectPreset: String, CaseIterable, Identifiable, Codable, Sendable {
    case square
    case portrait
    case tall
    case landscape
    case story

    public var id: String { rawValue }

    /// Width divided by height.
    public var ratio: CGFloat {
        switch self {
        case .square: 1
        case .portrait: 4.0 / 5.0
        case .tall: 3.0 / 4.0
        case .landscape: 1.91
        case .story: 9.0 / 16.0
        }
    }

    /// Short label for pickers, like "4:5".
    public var label: String {
        switch self {
        case .square: "1:1"
        case .portrait: "4:5"
        case .tall: "3:4"
        case .landscape: "1.91:1"
        case .story: "9:16"
        }
    }

    public var name: String {
        switch self {
        case .square: "Square"
        case .portrait: "Portrait"
        case .tall: "Tall portrait"
        case .landscape: "Landscape"
        case .story: "Story / Reel"
        }
    }

    /// Pixel size Instagram displays this ratio at; exports are rendered at this size.
    public var exportSize: CGSize {
        switch self {
        case .square: CGSize(width: 1080, height: 1080)
        case .portrait: CGSize(width: 1080, height: 1350)
        case .tall: CGSize(width: 1080, height: 1440)
        case .landscape: CGSize(width: 1080, height: 566)
        case .story: CGSize(width: 1080, height: 1920)
        }
    }

    /// Whether this ratio is shown as a story rather than a feed post.
    public var isStory: Bool { self == .story }
}

/// Profile grid thumbnails are 3:4 (since Instagram's 2025 grid change).
public let gridTileRatio: CGFloat = 3.0 / 4.0

/// Instagram carousels hold at most this many photos.
public let carouselLimit = 20

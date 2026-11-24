import CoreGraphics

/// Where a photo is framed: the point it's centred on and how far it's zoomed in.
/// Stored independently of the aspect ratio, so switching ratios keeps each photo's framing.
public struct CropState: Equatable, Codable, Sendable {
    /// Centre of the crop in normalized image coordinates (0...1, origin top-left).
    public var center: CGPoint
    /// 1 = the largest crop that fits the image; higher zooms in.
    public var zoom: CGFloat

    public init(center: CGPoint = CGPoint(x: 0.5, y: 0.5), zoom: CGFloat = 1) {
        self.center = center
        self.zoom = zoom
    }

    public static let `default` = CropState()
}

public enum CropMath {
    public static let maxZoom: CGFloat = 8

    /// The crop rect in normalized image coordinates (0...1, origin top-left) for an image of
    /// `imageSize` pixels cropped to `aspect` (width / height). Always lies inside the image.
    public static func cropRect(imageSize: CGSize, aspect: CGFloat, state: CropState) -> CGRect {
        guard imageSize.width > 0, imageSize.height > 0, aspect > 0 else {
            return CGRect(x: 0, y: 0, width: 1, height: 1)
        }
        let imageAspect = imageSize.width / imageSize.height
        var width: CGFloat
        var height: CGFloat
        if imageAspect > aspect {
            // Image is wider than the target: use the full height.
            height = 1
            width = aspect / imageAspect
        } else {
            width = 1
            height = imageAspect / aspect
        }
        let zoom = clampZoom(state.zoom)
        width /= zoom
        height /= zoom
        let cx = clamp(state.center.x, width / 2, 1 - width / 2)
        let cy = clamp(state.center.y, height / 2, 1 - height / 2)
        return CGRect(x: cx - width / 2, y: cy - height / 2, width: width, height: height)
    }

    /// `state` with its zoom limited and its centre moved so the crop stays inside the image.
    public static func clamped(_ state: CropState, imageSize: CGSize, aspect: CGFloat) -> CropState {
        let rect = cropRect(imageSize: imageSize, aspect: aspect, state: state)
        return CropState(center: CGPoint(x: rect.midX, y: rect.midY), zoom: clampZoom(state.zoom))
    }

    /// The largest rect of `aspect` centred inside `rect` (both normalized to an image of
    /// `imageSize`). Used for the 3:4 profile-grid thumbnail of a post.
    public static func centeredSubrect(of rect: CGRect, imageSize: CGSize, aspect: CGFloat) -> CGRect {
        guard imageSize.width > 0, imageSize.height > 0, aspect > 0 else { return rect }
        let pixelWidth = rect.width * imageSize.width
        let pixelHeight = rect.height * imageSize.height
        var width = rect.width
        var height = rect.height
        if pixelWidth / pixelHeight > aspect {
            width = (pixelHeight * aspect) / imageSize.width
        } else {
            height = (pixelWidth / aspect) / imageSize.height
        }
        return CGRect(x: rect.midX - width / 2, y: rect.midY - height / 2, width: width, height: height)
    }

    /// A normalized rect converted to whole pixels of an image of `imageSize`.
    public static func pixelRect(_ rect: CGRect, imageSize: CGSize) -> CGRect {
        CGRect(
            x: rect.minX * imageSize.width,
            y: rect.minY * imageSize.height,
            width: rect.width * imageSize.width,
            height: rect.height * imageSize.height
        ).integral.intersection(CGRect(origin: .zero, size: imageSize))
    }

    static func clampZoom(_ zoom: CGFloat) -> CGFloat { clamp(zoom, 1, maxZoom) }

    private static func clamp(_ value: CGFloat, _ low: CGFloat, _ high: CGFloat) -> CGFloat {
        guard low <= high else { return (low + high) / 2 }
        return min(max(value, low), high)
    }
}

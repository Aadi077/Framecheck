import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Where a photo's pixels come from, so the full-resolution image can be reloaded for export.
public enum PhotoSource: Sendable {
    case file(URL)
    case data(Data)
}

public enum ImageLoader {
    /// Size the editor and previews work with; exports reload the full image.
    public static let previewMaxPixelSize = 2048

    /// Loads the image upright (EXIF orientation applied), scaled so its longest side is at most
    /// `maxPixelSize`, or at full resolution when `maxPixelSize` is nil.
    public static func load(_ source: PhotoSource, maxPixelSize: Int? = nil) -> CGImage? {
        guard let imageSource = makeSource(source) else { return nil }
        let limit = maxPixelSize ?? fullPixelSize(imageSource)
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: max(limit, 1),
        ]
        return CGImageSourceCreateThumbnailAtIndex(imageSource, 0, options as CFDictionary)
    }

    /// Full-resolution pixel size with EXIF orientation applied, or nil if unreadable.
    public static func orientedPixelSize(_ source: PhotoSource) -> CGSize? {
        guard let imageSource = makeSource(source),
              let props = CGImageSourceCopyPropertiesAtIndex(imageSource, 0, nil) as? [CFString: Any],
              let width = props[kCGImagePropertyPixelWidth] as? Int,
              let height = props[kCGImagePropertyPixelHeight] as? Int
        else { return nil }
        let orientation = props[kCGImagePropertyOrientation] as? Int ?? 1
        // Orientations 5–8 rotate the image a quarter turn.
        return orientation >= 5 ? CGSize(width: height, height: width) : CGSize(width: width, height: height)
    }

    private static func makeSource(_ source: PhotoSource) -> CGImageSource? {
        switch source {
        case .file(let url): CGImageSourceCreateWithURL(url as CFURL, nil)
        case .data(let data): CGImageSourceCreateWithData(data as CFData, nil)
        }
    }

    private static func fullPixelSize(_ source: CGImageSource) -> Int {
        guard let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any] else { return 4096 }
        let width = props[kCGImagePropertyPixelWidth] as? Int ?? 4096
        let height = props[kCGImagePropertyPixelHeight] as? Int ?? 4096
        return max(width, height)
    }
}

public enum Exporter {
    public enum ExportError: LocalizedError {
        case unreadable(String)
        case renderFailed(String)
        case writeFailed(String)

        public var errorDescription: String? {
            switch self {
            case .unreadable(let name): "Couldn't read \(name)."
            case .renderFailed(let name): "Couldn't crop \(name)."
            case .writeFailed(let name): "Couldn't save \(name)."
            }
        }
    }

    /// Crops `image` to `crop` (normalized, origin top-left) and scales it to `outputSize` pixels.
    public static func render(_ image: CGImage, crop: CGRect, outputSize: CGSize) -> CGImage? {
        let imageSize = CGSize(width: image.width, height: image.height)
        let pixels = CropMath.pixelRect(crop, imageSize: imageSize)
        guard !pixels.isEmpty, let cropped = image.cropping(to: pixels) else { return nil }

        let width = Int(outputSize.width.rounded())
        let height = Int(outputSize.height.rounded())
        let space: CGColorSpace
        if let own = image.colorSpace, own.model == .rgb {
            space = own
        } else {
            space = CGColorSpace(name: CGColorSpace.sRGB)!
        }
        guard let context = CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        context.interpolationQuality = .high
        context.draw(cropped, in: CGRect(x: 0, y: 0, width: width, height: height))
        return context.makeImage()
    }

    public static func writeJPEG(_ image: CGImage, to url: URL, quality: CGFloat = 0.92) throws {
        guard let destination = CGImageDestinationCreateWithURL(url as CFURL, UTType.jpeg.identifier as CFString, 1, nil) else {
            throw ExportError.writeFailed(url.lastPathComponent)
        }
        let options: [CFString: Any] = [kCGImageDestinationLossyCompressionQuality: quality]
        CGImageDestinationAddImage(destination, image, options as CFDictionary)
        guard CGImageDestinationFinalize(destination) else { throw ExportError.writeFailed(url.lastPathComponent) }
    }
}

import SwiftUI

/// Draws the part of `image` inside `crop` (normalized, origin top-left), stretched to fill the
/// view. Callers give the view the crop's aspect ratio so nothing distorts.
struct CroppedImage: View {
    let image: CGImage
    let crop: CGRect

    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width / max(crop.width, 0.0001)
            let height = geo.size.height / max(crop.height, 0.0001)
            Image(decorative: image, scale: 1)
                .resizable()
                .interpolation(.high)
                .frame(width: width, height: height)
                .offset(x: -crop.minX * width, y: -crop.minY * height)
        }
        .clipped()
    }
}

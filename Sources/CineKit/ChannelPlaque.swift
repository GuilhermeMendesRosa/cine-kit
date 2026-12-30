import AppKit
import CineKitCore
import SwiftUI

/// The channel logo on a plate that contrasts with it, or the channel name when there is no logo to show (ADR 0026).
struct ChannelPlaque: View {
    let channel: Channel

    @State private var logo: ChannelLogo?
    @State private var showsName = false

    var body: some View {
        RoundedRectangle(cornerRadius: 20)
            .fill(logo?.needsDark == true ? Color(hex: "#17181B") : .white)
            .aspectRatio(316.0 / 178.0, contentMode: .fit)
            .overlay {
                GeometryReader { plate in
                    content(in: plate.size)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .task(id: channel) {
                logo = nil
                showsName = false
                var loaded: ChannelLogo?
                if let url = channel.logo { loaded = await LogoCache.logo(at: url) }
                // Another channel may have taken this plaque while the logo was on its way.
                guard !Task.isCancelled else { return }
                logo = loaded
                showsName = loaded == nil
            }
    }

    @ViewBuilder
    private func content(in plate: CGSize) -> some View {
        if let logo {
            Image(decorative: logo.image, scale: 1)
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(width: plate.width * 0.72, height: plate.height * 0.68)
        } else if showsName {
            Text(channel.name)
                .font(.system(size: 32, weight: .bold))
                .foregroundStyle(Color(hex: "#17181B"))
                .multilineTextAlignment(.center)
                // The banner around it asks for a single line.
                .lineLimit(nil)
                .minimumScaleFactor(0.5)
                .padding(.horizontal, 20)
        }
    }
}

/// A logo already drawn to a bitmap. Immutable, so it can be drawn off the main actor and handed over.
final class ChannelLogo: @unchecked Sendable {
    // The space a logo takes on the plate of a card, on a Retina screen.
    private static let maxSize = CGSize(width: 480, height: 240)

    let image: CGImage
    let needsDark: Bool

    /// Takes whatever `NSImage` reads, SVG included.
    init?(data: Data) {
        guard let source = NSImage(data: data), source.size.width > 0, source.size.height > 0 else { return nil }
        let scale = min(Self.maxSize.width / source.size.width, Self.maxSize.height / source.size.height)
        let width = max(Int(source.size.width * scale), 1)
        let height = max(Int(source.size.height * scale), 1)
        guard let context = CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
        NSGraphicsContext.current?.imageInterpolation = .high
        source.draw(in: NSRect(x: 0, y: 0, width: width, height: height))
        NSGraphicsContext.restoreGraphicsState()
        guard let pixels = context.data, let image = context.makeImage() else { return nil }
        self.image = image
        needsDark = LogoPlate.needsDark(rgba: UnsafeRawBufferPointer(start: pixels, count: width * height * 4))
    }
}

/// Keeps the logos drawn, so going back to a category shows them at once.
@MainActor
private enum LogoCache {
    private static let logos: NSCache<NSURL, ChannelLogo> = {
        let cache = NSCache<NSURL, ChannelLogo>()
        // At most about 180 MB of bitmaps, for playlists with thousands of channels.
        cache.countLimit = 400
        return cache
    }()

    /// Nil when the logo is out of reach or is not an image.
    static func logo(at url: URL) async -> ChannelLogo? {
        if let logo = logos.object(forKey: url as NSURL) { return logo }
        guard let (data, _) = try? await URLSession.shared.data(from: url),
              let logo = await Task.detached(operation: { ChannelLogo(data: data) }).value else { return nil }
        logos.setObject(logo, forKey: url as NSURL)
        return logo
    }
}

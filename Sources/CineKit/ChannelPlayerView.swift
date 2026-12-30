import AVFoundation
import AppKit
import CineKitCore
import SwiftUI

/// Plays one channel at a time and tells when it is off air (ADR 0026).
@MainActor
@Observable
final class ChannelPlayer {
    let player: AVPlayer = {
        let player = AVPlayer()
        // Off by default on the Mac, where the screen would go dark in the middle of a program.
        player.preventsDisplaySleepDuringVideoPlayback = true
        return player
    }()
    private(set) var phase = PlaybackWatch.Phase.opening
    private(set) var isPaused = false
    @ObservationIgnored private var watchTask: Task<Void, Never>?

    func play(_ channel: Channel) {
        var options: [String: Any] = [:]
        if let userAgent = channel.userAgent { options[AVURLAssetHTTPUserAgentKey] = userAgent }
        // Not in the public headers, but AVPlayer has no other way to send the Referer some channels require.
        if let referrer = channel.referrer { options["AVURLAssetHTTPHeaderFieldsKey"] = ["Referer": referrer] }
        player.replaceCurrentItem(with: AVPlayerItem(asset: AVURLAsset(url: channel.url, options: options)))
        player.play()
        phase = .opening
        isPaused = false
        watchTask?.cancel()
        watchTask = Task { await watchPlayback() }
    }

    func togglePause() {
        guard phase == .playing else { return }
        isPaused.toggle()
        if isPaused {
            player.pause()
        } else {
            // Live TV resumes at what is on now; a video keeps its place.
            if player.currentItem?.duration.isIndefinite == true { player.seek(to: .positiveInfinity) }
            player.play()
        }
    }

    func stop() {
        watchTask?.cancel()
        player.replaceCurrentItem(with: nil)
    }

    /// Polling covers in one place the errors, the channels that hang and the ones that stall.
    private func watchPlayback() async {
        var watch = PlaybackWatch(now: .now)
        while !Task.isCancelled {
            let status = player.currentItem?.status
            watch.update(
                isPlaying: status == .readyToPlay && player.timeControlStatus == .playing,
                hasFailed: status == .failed, isPaused: isPaused, now: .now
            )
            if phase != watch.phase { phase = watch.phase }
            // A channel given up on must not start playing behind the message.
            if phase == .failed { return player.replaceCurrentItem(with: nil) }
            try? await Task.sleep(for: .milliseconds(250))
        }
    }
}

/// A channel in full screen, always dark, with a banner that says what is on and what comes next (ADR 0026).
struct ChannelPlayerView: View {
    /// What brings the banner up again for its 4 seconds.
    private struct BannerCue: Equatable {
        var channel: Channel
        var isPlaying: Bool
        var isPaused: Bool
        var requests: Int
    }

    let player: ChannelPlayer
    let group: ChannelGroup
    let index: Int
    /// How many times OK asked for the banner.
    let bannerRequests: Int

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showsBanner = false

    private var channel: Channel { group.channels[index] }

    var body: some View {
        ZStack {
            VideoView(player: player.player)
            switch player.phase {
            case .opening: opening
            case .playing: playing
            case .failed: failed
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.black)
        .ignoresSafeArea()
        // Media screens stay dark whatever the theme (ADR 0013).
        .environment(\.colorScheme, .dark)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.25), value: showsBanner)
        .task(id: BannerCue(channel: channel, isPlaying: player.phase == .playing, isPaused: player.isPaused, requests: bannerRequests)) {
            guard player.phase == .playing else { return }
            showsBanner = true
            guard !player.isPaused else { return }
            try? await Task.sleep(for: .seconds(4))
            if !Task.isCancelled { showsBanner = false }
        }
    }

    private var opening: some View {
        VStack(spacing: 28) {
            ChannelPlaque(channel: channel)
                .frame(width: 316)
            Text("Abrindo \(channel.name)…")
                .font(.system(size: 40, weight: .bold))
            ProgressView()
                .controlSize(.extraLarge)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.black)
    }

    private var failed: some View {
        VStack(spacing: 28) {
            Image(systemName: "wifi.exclamationmark")
                .font(.system(size: 96))
            Text("Não foi possível abrir \(channel.name).")
                .font(.system(size: 40, weight: .bold))
            Text("↑ ↓ para trocar de canal, Esc para voltar")
                .font(.system(size: 28))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.black)
    }

    private var playing: some View {
        ZStack {
            if player.isPaused {
                Color.black.opacity(0.47)
                Image(systemName: "pause.fill")
                    .font(.system(size: 150))
            }
            if showsBanner {
                banner
                    .padding(80)
                    .frame(maxHeight: .infinity, alignment: .bottom)
            }
        }
    }

    private var banner: some View {
        HStack(spacing: 36) {
            ChannelPlaque(channel: channel)
                .frame(width: 213, height: 120)
            VStack(alignment: .leading, spacing: 6) {
                Text(channel.name)
                    .font(.system(size: 46, weight: .bold))
                Text(player.isPaused ? "Pausado. Aperte Pause para voltar ao vivo" : "\(group.name), canal \(index + 1) de \(group.channels.count)")
                    .font(.system(size: 26))
            }
            Spacer(minLength: 0)
            if group.channels.count > 1 {
                VStack(alignment: .leading, spacing: 14) {
                    neighbor("chevron.up", offset: -1)
                    neighbor("chevron.down", offset: 1)
                }
                .font(.system(size: 26, weight: .medium))
            }
        }
        .lineLimit(1)
        .padding(.leading, 26)
        .padding(.trailing, 44)
        .frame(height: 172)
        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 44))
    }

    private func neighbor(_ systemImage: String, offset: Int) -> some View {
        HStack(spacing: 16) {
            Image(systemName: systemImage)
            Text(group.channels[group.index(from: index, offset: offset)].name)
        }
    }
}

private struct VideoView: NSViewRepresentable {
    let player: AVPlayer

    func makeNSView(context: Context) -> NSView {
        let layer = AVPlayerLayer(player: player)
        layer.videoGravity = .resizeAspect
        let view = NSView()
        // Set before `wantsLayer`, so the view hosts this layer instead of making its own.
        view.layer = layer
        view.wantsLayer = true
        return view
    }

    func updateNSView(_ view: NSView, context: Context) {}
}

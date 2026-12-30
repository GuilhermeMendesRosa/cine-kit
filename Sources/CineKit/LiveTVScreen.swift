import AppKit
import CineKitCore
import os
import SwiftUI

/// The channels of the playlist by category, and the player over them (ADR 0026).
struct LiveTVScreen: View {
    private static let logger = Logger(subsystem: "dev.guilhermemendes.CineKit", category: "LiveTVScreen")
    private static let escapeKeyCode: UInt16 = 53
    private static let returnKeyCode: UInt16 = 36

    /// The channel on the player, in a copy of its category: a refresh does not change the order while zapping.
    private struct Watching {
        var group: ChannelGroup
        var index: Int

        var channel: Channel { group.channels[index] }
    }

    let link: URL
    let onExit: () -> Void

    @Environment(PlaylistStore.self) private var playlist
    @Environment(InputMode.self) private var inputMode
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    /// Without channels, the first category stands for "Tentar de novo".
    @State private var focus = ChannelsFocusState(target: .category(0), category: 0)
    @State private var player = ChannelPlayer()
    @State private var watching: Watching?
    @State private var bannerRequests = 0
    @State private var attempt = 0
    @State private var failed = false
    @State private var keyMonitor: Any?
    @FocusState private var hasKeyboardFocus: Bool

    private var groups: [ChannelGroup] { playlist.groups }

    /// Nil without channels, or until the focus is adjusted to a refresh that brought fewer categories.
    private var group: ChannelGroup? { groups.indices.contains(focus.category) ? groups[focus.category] : nil }

    var body: some View {
        ZStack {
            browser
                // The pointer over the player must not move the focus behind it.
                .allowsHitTesting(watching == nil)
            if let watching {
                ChannelPlayerView(player: player, group: watching.group, index: watching.index, bannerRequests: bannerRequests)
            }
        }
        .focusable()
        .focusEffectDisabled()
        .focused($hasKeyboardFocus)
        .onAppear {
            // On the next run loop cycle, or the first screen opened after a launch does not get the keys.
            DispatchQueue.main.async { hasKeyboardFocus = true }
            installKeyMonitor()
        }
        .onDisappear {
            if let keyMonitor { NSEvent.removeMonitor(keyMonitor) }
            player.stop()
        }
        .onMoveCommand { command in
            focus = ChannelsFocus.move(
                focus, direction: MoveDirection(command), categoryCount: max(groups.count, 1), channelCount: group?.channels.count ?? 0
            )
        }
        .onKeyPress(.return) {
            activate(focus.target)
            return .handled
        }
        .task(id: attempt) { await refresh() }
        .onChange(of: groups) { _, groups in
            // A refresh may bring fewer categories or channels.
            guard let last = groups.indices.last else { return }
            focus.category = min(focus.category, last)
            switch focus.target {
            case .back: break
            case .category: focus.target = .category(focus.category)
            case .channel(let index): focus.target = .channel(min(index, groups[focus.category].channels.count - 1))
            }
        }
    }

    private func refresh() async {
        failed = false
        do {
            try await playlist.refresh(from: link)
        } catch {
            // Leaving the screen cancels it.
            guard !Task.isCancelled else { return }
            Self.logger.error("Playlist refresh failed: \(error)")
            failed = true
        }
    }

    private func activate(_ target: ChannelsFocusTarget) {
        switch target {
        case .back:
            onExit()
        case .category(let index):
            if !groups.isEmpty {
                focus = ChannelsFocusState(target: .channel(0), category: index)
            } else if failed {
                attempt += 1
            }
        case .channel(let index):
            guard let group, group.channels.indices.contains(index) else { return }
            focus.target = target
            watch(Watching(group: group, index: index))
        }
    }

    private func watch(_ next: Watching) {
        watching = next
        player.play(next.channel)
    }

    private func zap(by offset: Int) {
        guard let watching else { return }
        watch(Watching(group: watching.group, index: watching.group.index(from: watching.index, offset: offset)))
    }

    private func closePlayer() {
        guard let watching else { return }
        player.stop()
        self.watching = nil
        // Back to the channel that was on, wherever a refresh behind the player may have left it.
        focus.target = .channel(group?.channels.firstIndex(of: watching.channel) ?? 0)
    }

    /// Esc goes back one level, so holding it goes home (ADR 0012). On the player the other keys are the ones of a TV.
    private func installKeyMonitor() {
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            if event.keyCode == Self.escapeKeyCode {
                if watching == nil { onExit() } else { closePlayer() }
                return nil
            }
            // Return still held from the home would open the first channel.
            if event.keyCode == Self.returnKeyCode, event.isARepeat { return nil }
            guard watching != nil, event.modifierFlags.isDisjoint(with: [.command, .control, .option]) else { return event }
            guard !event.isARepeat else { return nil }
            switch event.keyCode {
            case 126: zap(by: -1) // ↑
            case 125: zap(by: 1) // ↓
            case Self.returnKeyCode: bannerRequests += 1
            case 49: player.togglePause() // Space
            default: break // Swallowed, or the Mac beeps.
            }
            return nil
        }
    }

    private var browser: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 32) {
                control("Voltar", systemImage: "chevron.left", size: 22, target: .back)
                Text("TV ao vivo")
                    .font(.system(size: 36, weight: .bold))
            }
            .frame(height: 64)
            .padding(.leading, 80)
            .padding(.top, 80)
            if let group {
                // The scroll views reach past their content, so they do not clip the scale, ring and shadow of the focus.
                HStack(alignment: .top, spacing: 0) {
                    categories
                        .frame(width: 380)
                        .padding(.leading, 60)
                    grid(group.channels)
                        .padding(.trailing, 40)
                        // Or the stack offers it only half of the width.
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .overlay {
            if groups.isEmpty { status }
        }
    }

    private var status: some View {
        VStack(spacing: 28) {
            if failed {
                Image(systemName: "wifi.exclamationmark")
                    .font(.system(size: 96))
                Text("Não foi possível carregar os canais.")
                    .font(.system(size: 40, weight: .bold))
                control("Tentar de novo", size: 28, target: .category(0))
                Text("Esc para voltar")
                    .font(.system(size: 28))
                    .foregroundStyle(.secondary)
            } else {
                ProgressView()
                    .controlSize(.extraLarge)
                Text("Carregando canais…")
                    .font(.system(size: 40, weight: .bold))
            }
        }
    }

    /// As in the settings: only the focused control gets glass.
    private func control(_ title: String, systemImage: String? = nil, size: CGFloat, target: ChannelsFocusTarget) -> some View {
        let isFocused = focus.target == target
        return Button { activate(target) } label: {
            HStack(spacing: 12) {
                if let systemImage { Image(systemName: systemImage) }
                Text(title)
            }
            .font(.system(size: size))
            .padding(.horizontal, 28)
            .padding(.vertical, 16)
            .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .background { if !isFocused { Capsule().fill(.fill.quaternary) } }
        .glassEffect(isFocused ? .regular.interactive() : .identity, in: .capsule)
        .scaleEffect(isFocused && !reduceMotion ? 1.04 : 1)
        .animation(reduceMotion ? nil : .spring(duration: 0.25), value: isFocused)
        .onHover { if $0, inputMode.kind == .pointer { focus.target = target } }
    }

    private var categories: some View {
        ScrollViewReader { proxy in
            ScrollView(showsIndicators: false) {
                VStack(spacing: 4) {
                    ForEach(Array(groups.enumerated()), id: \.offset) { index, group in
                        category(group, at: index)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 40)
                .padding(.bottom, 80)
            }
            .onChange(of: focus.category) { _, index in
                // Scrolling under a still pointer would put another category under it.
                guard inputMode.kind == .keys else { return }
                withAnimation(reduceMotion ? nil : .default) { proxy.scrollTo(index, anchor: .center) }
            }
        }
    }

    private func category(_ group: ChannelGroup, at index: Int) -> some View {
        let isFocused = focus.target == .category(index)
        let isShown = focus.category == index
        let shape = RoundedRectangle(cornerRadius: 18)
        // A solid plate in the color opposite to the theme, as the settings button of the home.
        let (plate, ink): (Color, Color) = colorScheme == .dark ? (.white, .black) : (.black, .white)
        return HStack {
            Text(group.name)
                .lineLimit(1)
            Spacer()
            Text("\(group.channels.count)")
                .monospacedDigit()
                .foregroundStyle(isFocused ? ink.opacity(0.7) : .secondary)
        }
        .font(.system(size: 24, weight: isShown ? .semibold : .regular))
        .foregroundStyle(isFocused ? ink : .primary)
        .padding(.horizontal, 24)
        .frame(height: 60)
        .background {
            if isFocused {
                shape.fill(plate)
                    .shadow(color: .black.opacity(0.35), radius: 12, y: 12)
            } else if isShown {
                shape.fill(.fill.tertiary)
            }
        }
        .contentShape(shape)
        .scaleEffect(isFocused && !reduceMotion ? 1.04 : 1)
        .animation(reduceMotion ? nil : .spring(duration: 0.25), value: isFocused)
        .onHover { if $0, inputMode.kind == .pointer { focus = ChannelsFocusState(target: .category(index), category: index) } }
        .onTapGesture { activate(.category(index)) }
    }

    private func grid(_ channels: [Channel]) -> some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVGrid(
                    columns: Array(repeating: GridItem(.flexible(maximum: 316), spacing: 32), count: ChannelsFocus.columns),
                    alignment: .leading, spacing: 36
                ) {
                    ForEach(channels.indices, id: \.self) { index in
                        card(channels[index], at: index)
                    }
                }
                .padding(40)
                .padding(.bottom, 40)
            }
            // Another category starts from the top. Not a plain index, which is what the channels scroll to.
            .id("category \(focus.category)")
            .onChange(of: focus.target) { _, target in
                // Scrolling under a still pointer would put another channel under it.
                guard inputMode.kind == .keys, case .channel(let index) = target else { return }
                withAnimation(reduceMotion ? nil : .default) { proxy.scrollTo(index, anchor: .center) }
            }
        }
    }

    private func card(_ channel: Channel, at index: Int) -> some View {
        let isFocused = focus.target == .channel(index)
        let shape = RoundedRectangle(cornerRadius: 20)
        return VStack(spacing: 14) {
            ChannelPlaque(channel: channel)
                .overlay {
                    if colorScheme == .light {
                        // White plates would vanish on a white window.
                        shape.strokeBorder(.black.opacity(0.12), lineWidth: 1.5)
                    } else if !isFocused {
                        // White plates are too bright side by side in the dark theme.
                        shape.fill(.black.opacity(0.16))
                    }
                }
                .overlay {
                    // Around the plate, not on it: the white edge of the home cards would vanish on a white plate.
                    RoundedRectangle(cornerRadius: 31)
                        .strokeBorder(.primary, lineWidth: 6)
                        .padding(-11)
                        .opacity(isFocused ? 1 : 0)
                }
                // One shadow for the plate, not another for the logo on it.
                .compositingGroup()
                .shadow(color: .black.opacity(isFocused ? 0.35 : 0), radius: 20, y: 12)
                .scaleEffect(isFocused && !reduceMotion ? 1.08 : 1)
            Text(channel.name)
                .font(.system(size: 22, weight: isFocused ? .semibold : .regular))
                .foregroundStyle(isFocused ? .primary : .secondary)
                .lineLimit(1)
                // Clear of the ring.
                .offset(y: isFocused ? 14 : 0)
        }
        .animation(reduceMotion ? nil : .spring(duration: 0.25), value: isFocused)
        .contentShape(.rect)
        .onHover { if $0, inputMode.kind == .pointer { focus.target = .channel(index) } }
        .onTapGesture { activate(.channel(index)) }
    }
}

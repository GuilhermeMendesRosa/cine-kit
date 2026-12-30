import Foundation
import Observation

public enum PlaylistError: Error {
    case noChannels
}

/// The channels of the live TV playlist, with a copy on disk so they open at once (ADR 0026).
@MainActor
@Observable
public final class PlaylistStore {
    public private(set) var groups: [ChannelGroup] = []

    private let directory: URL
    private let downloader: Downloader

    private var copy: URL { directory.appending(path: "playlist.m3u") }

    public init(directory: URL, downloader: Downloader) {
        self.directory = directory
        self.downloader = downloader
    }

    /// Shows the copy, unless a refresh got there first.
    public func load() async {
        let saved = await (try? Self.groups(in: copy)) ?? []
        if groups.isEmpty { groups = saved }
    }

    /// Downloads the playlist again. A failure, or a link without channels, keeps the ones there were.
    public func refresh(from link: URL) async throws {
        let file = try await downloader.download(link) { _ in }
        defer { try? FileManager.default.removeItem(at: file) }
        let fresh = try await Self.groups(in: file)
        guard !fresh.isEmpty else { throw PlaylistError.noChannels }
        try Task.checkCancellation()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try? FileManager.default.removeItem(at: copy)
        try FileManager.default.moveItem(at: file, to: copy)
        groups = fresh
    }

    public func clear() {
        groups = []
        try? FileManager.default.removeItem(at: copy)
    }

    private static func groups(in file: URL) async throws -> [ChannelGroup] {
        // Reading a playlist with thousands of channels would stall the main actor.
        try await Task.detached {
            ChannelGroup.groups(of: PlaylistParser.channels(in: String(decoding: try Data(contentsOf: file), as: UTF8.self)))
        }.value
    }
}

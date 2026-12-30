import Foundation
import Testing
@testable import CineKitCore

/// Serves `content`, or fails without it, written to a fresh file like URLSession does.
private final class FakeDownloader: Downloader, @unchecked Sendable {
    var content: String?
    let directory: URL

    init(directory: URL) { self.directory = directory }

    func download(_ url: URL, progress: @escaping @Sendable (Int64) -> Void) async throws -> URL {
        guard let content else { throw URLError(.notConnectedToInternet) }
        let file = directory.appending(path: UUID().uuidString)
        try Data(content.utf8).write(to: file)
        return file
    }
}

@MainActor
struct PlaylistStoreTests {
    let directory = FileManager.default.temporaryDirectory.appending(path: "PlaylistStoreTests-\(UUID().uuidString)")
    let link = URL(string: "https://example.com/lista.m3u")!
    fileprivate let downloader: FakeDownloader
    let store: PlaylistStore

    init() throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        downloader = FakeDownloader(directory: directory)
        store = PlaylistStore(directory: directory, downloader: downloader)
        downloader.content = "#EXTM3U\n#EXTINF:-1 group-title=\"News\",Cultura\nhttps://example.com/cultura.m3u8"
    }

    /// What the next launch of the app shows.
    private func relaunched() async -> PlaylistStore {
        let store = PlaylistStore(directory: directory, downloader: downloader)
        await store.load()
        return store
    }

    @Test func loadWithoutACopyStaysEmpty() async {
        await store.load()
        #expect(store.groups.isEmpty)
    }

    @Test func refreshPublishesAndSurvivesRelaunch() async throws {
        try await store.refresh(from: link)

        #expect(store.groups.map(\.name) == ["Todos", "Notícias"])
        #expect(await relaunched().groups == store.groups)
        // The download does not stay behind.
        #expect(try FileManager.default.contentsOfDirectory(atPath: directory.path(percentEncoded: false)) == ["playlist.m3u"])
    }

    @Test func failedDownloadKeepsTheSavedChannels() async throws {
        try await store.refresh(from: link)
        let saved = store.groups
        downloader.content = nil

        await #expect(throws: URLError.self) { try await store.refresh(from: link) }

        #expect(store.groups == saved)
        #expect(await relaunched().groups == saved)
    }

    @Test func pageWithoutChannelsThrowsAndKeepsTheSavedOnes() async throws {
        try await store.refresh(from: link)
        let saved = store.groups
        downloader.content = "<!DOCTYPE html>"

        await #expect(throws: PlaylistError.noChannels) { try await store.refresh(from: link) }

        #expect(store.groups == saved)
        #expect(await relaunched().groups == saved)
        #expect(try FileManager.default.contentsOfDirectory(atPath: directory.path(percentEncoded: false)) == ["playlist.m3u"])
    }

    @Test func cancelledRefreshSavesNothing() async throws {
        let refresh = Task { try await store.refresh(from: link) }
        refresh.cancel()

        await #expect(throws: CancellationError.self) { try await refresh.value }

        #expect(store.groups.isEmpty)
        #expect(await relaunched().groups.isEmpty)
    }

    @Test func loadKeepsTheChannelsAlreadyThere() async throws {
        try await store.refresh(from: link)
        let fresh = store.groups
        try Data("#EXTINF:-1,Antigo\nhttps://example.com/a.m3u8".utf8).write(to: directory.appending(path: "playlist.m3u"))

        await store.load()

        #expect(store.groups == fresh)
    }

    @Test func clearForgetsTheChannels() async throws {
        try await store.refresh(from: link)

        store.clear()

        #expect(store.groups.isEmpty)
        #expect(await relaunched().groups.isEmpty)
    }
}

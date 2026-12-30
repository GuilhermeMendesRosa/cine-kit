import Foundation
import Testing
@testable import CineKitCore

struct PlaylistParserTests {
    @Test func readsNameLinkLogoAndCategories() {
        let channels = PlaylistParser.channels(in: """
        #EXTM3U
        #EXTINF:-1 tvg-id="Gloob.br@SD" tvg-logo="https://i.imgur.com/gloob.png" group-title="Animation;Kids",Gloob
        http://45.162.230.234:1935/gloob/index.m3u8
        #EXTINF:-1 group-title="News",Terra Viva
        https://example.com/terraviva.m3u8
        """)

        #expect(channels == [
            Channel(
                name: "Gloob", url: URL(string: "http://45.162.230.234:1935/gloob/index.m3u8")!,
                logo: URL(string: "https://i.imgur.com/gloob.png"), categories: ["Animation", "Kids"]
            ),
            Channel(name: "Terra Viva", url: URL(string: "https://example.com/terraviva.m3u8")!, categories: ["News"]),
        ])
    }

    @Test func keepsCommasInsideQuotes() {
        let channels = PlaylistParser.channels(in: """
        #EXTM3U
        #EXTINF:-1 tvg-logo="https://a.com/w_300,h_200/logo.png" group-title="Movies, Series",Encontros, Desencontros
        https://example.com/a.m3u8
        """)

        #expect(channels.map(\.name) == ["Encontros, Desencontros"])
        #expect(channels.first?.logo == URL(string: "https://a.com/w_300,h_200/logo.png"))
        #expect(channels.first?.categories == ["Movies, Series"])
    }

    @Test func readsAttributesWithoutQuotes() {
        let channels = PlaylistParser.channels(in: """
        #EXTINF:-1 tvg-logo=https://a.com/logo.png group-title=News,Cultura
        https://example.com/a.m3u8
        """)

        #expect(channels.map(\.name) == ["Cultura"])
        #expect(channels.first?.logo == URL(string: "https://a.com/logo.png"))
        #expect(channels.first?.categories == ["News"])
    }

    @Test func dropsQualityAndStatusFromTheName() {
        let names = ["AgroBrasil TV (720p) [Not 24/7]", "AWTV (1080i) [Geo-blocked]", "AXN (Brazil) (720p)", "Canal [HD]", "TV 720p (720p)"]
        let playlist = names.map { "#EXTINF:-1,\($0)\nhttps://example.com/a.m3u8" }.joined(separator: "\n")

        #expect(PlaylistParser.channels(in: playlist).map(\.name) == ["AgroBrasil TV", "AWTV", "AXN (Brazil)", "Canal [HD]", "TV 720p"])
    }

    @Test func readsReferrerAndUserAgent() {
        let channel = PlaylistParser.channels(in: """
        #EXTINF:-1,Bem Mais TV
        #EXTVLCOPT:http-referrer=https://bemmaistv.com.br/
        #EXTVLCOPT:http-user-agent=Mozilla/5.0 (Windows NT 10.0; Win64; x64) a=b
        #EXTVLCOPT:network-caching=1000
        https://example.com/a.m3u8
        """).first

        #expect(channel?.url == URL(string: "https://example.com/a.m3u8"))
        #expect(channel?.referrer == "https://bemmaistv.com.br/")
        #expect(channel?.userAgent == "Mozilla/5.0 (Windows NT 10.0; Win64; x64) a=b")
    }

    @Test func playerOptionsDoNotLeakToTheNextChannel() {
        let channels = PlaylistParser.channels(in: """
        #EXTINF:-1,A
        #EXTVLCOPT:http-referrer=https://a.com
        #EXTVLCOPT:http-user-agent=Agent
        https://example.com/a.m3u8
        #EXTINF:-1,B
        https://example.com/b.m3u8
        """)

        #expect(channels.count == 2)
        #expect(channels.last?.referrer == nil)
        #expect(channels.last?.userAgent == nil)
    }

    @Test func skipsEntriesWithoutNameOrWebLink() {
        // The first two are what a pasted HLS video looks like.
        let channels = PlaylistParser.channels(in: """
        #EXTINF:10.0,
        https://example.com/segment0.ts
        #EXTINF:10.0,Segment
        segment1.ts
        #EXTINF:-1
        https://example.com/without-title.m3u8
        #EXTINF:-1,Multicast
        udp://@239.0.0.1:1234
        #EXTINF:-1,No host
        http:///a.m3u8
        https://example.com/without-extinf.m3u8
        #EXTINF:-1,Cultura
        https://example.com/cultura.m3u8
        """)

        #expect(channels.map(\.name) == ["Cultura"])
    }

    @Test func acceptsWindowsLineEndings() {
        let channels = PlaylistParser.channels(in: "#EXTM3U\r\n#EXTINF:-1,A\r\nhttps://example.com/a.m3u8\r\n#EXTINF:-1,B\r\nhttps://example.com/b.m3u8\r\n")

        #expect(channels.map(\.name) == ["A", "B"])
        #expect(channels.first?.url == URL(string: "https://example.com/a.m3u8"))
    }

    @Test func webPageHasNoChannels() {
        #expect(PlaylistParser.channels(in: "<!DOCTYPE html>\n<html><body>\nhttps://www.youtube.com\n</body></html>").isEmpty)
    }
}

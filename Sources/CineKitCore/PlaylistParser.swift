import Foundation

/// Reads the channels of an M3U playlist (ADR 0026).
/// Adapted from the PlaylistParser of apple-tv-player (MIT, Resources/apple-tv-player-LICENSE.txt).
public enum PlaylistParser {
    private static let channelPrefix = "#EXTINF:"
    private static let referrerPrefix = "#EXTVLCOPT:http-referrer="
    private static let userAgentPrefix = "#EXTVLCOPT:http-user-agent="

    /// A channel whose link is on a later line.
    private struct PendingChannel {
        var name: String
        var logo: URL?
        var categories: [String]
        var userAgent: String?
        var referrer: String?

        /// Nil without a name or a web link, as in the segments of an HLS video pasted by mistake.
        func resolve(link: String) -> Channel? {
            guard !name.isEmpty, let url = URL(string: link), ["http", "https"].contains(url.scheme?.lowercased()), url.host()?.isEmpty == false else { return nil }
            return Channel(name: name, url: url, logo: logo, categories: categories, userAgent: userAgent, referrer: referrer)
        }
    }

    public static func channels(in text: String) -> [Channel] {
        let attributePattern = try! NSRegularExpression(pattern: #"([A-Za-z0-9-]+)=("([^"]*)"|([^\s,]+))"#)
        var channels: [Channel] = []
        var pending: PendingChannel?
        for rawLine in text.components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            if line.hasPrefix(channelPrefix) {
                pending = pendingChannel(from: String(line.dropFirst(channelPrefix.count)), attributePattern)
            } else if line.hasPrefix(referrerPrefix) {
                pending?.referrer = String(line.dropFirst(referrerPrefix.count))
            } else if line.hasPrefix(userAgentPrefix) {
                pending?.userAgent = String(line.dropFirst(userAgentPrefix.count))
            } else if !line.isEmpty, !line.hasPrefix("#") {
                if let channel = pending?.resolve(link: line) { channels.append(channel) }
                pending = nil
            }
        }
        return channels
    }

    private static func pendingChannel(from line: String, _ attributePattern: NSRegularExpression) -> PendingChannel {
        let (metadata, title) = split(line)
        let attributes = attributes(in: metadata, attributePattern)
        return PendingChannel(
            // What iptv-org writes after the name.
            name: title.replacingOccurrences(of: #"(\s*(\(\d+[pi]\)|\[(Not 24/7|Geo-blocked)\]))+$"#, with: "", options: .regularExpression),
            logo: attributes["tvg-logo"].flatMap(URL.init(string:)),
            categories: attributes["group-title"]?.components(separatedBy: ";") ?? []
        )
    }

    /// The title starts at the first comma outside quotes; quoted attributes may have commas too.
    private static func split(_ line: String) -> (metadata: String, title: String) {
        var isInsideQuotes = false
        let comma = line.firstIndex { character in
            if character == "\"" { isInsideQuotes.toggle() }
            return character == "," && !isInsideQuotes
        }
        guard let comma else { return (line, "") }
        return (String(line[..<comma]), line[line.index(after: comma)...].trimmingCharacters(in: .whitespaces))
    }

    private static func attributes(in metadata: String, _ pattern: NSRegularExpression) -> [String: String] {
        var attributes: [String: String] = [:]
        for match in pattern.matches(in: metadata, range: NSRange(metadata.startIndex..., in: metadata)) {
            guard let key = Range(match.range(at: 1), in: metadata),
                  let value = Range(match.range(at: 3), in: metadata) ?? Range(match.range(at: 4), in: metadata) else { continue }
            attributes[String(metadata[key])] = String(metadata[value])
        }
        return attributes
    }
}

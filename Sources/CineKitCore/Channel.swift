import Foundation

/// A TV channel of the playlist (ADR 0026).
public struct Channel: Hashable, Sendable {
    public var name: String
    public var url: URL
    public var logo: URL?
    /// As written in the playlist.
    public var categories: [String]
    /// Headers some channels refuse to play without.
    public var userAgent: String?
    public var referrer: String?

    public init(name: String, url: URL, logo: URL? = nil, categories: [String] = [], userAgent: String? = nil, referrer: String? = nil) {
        self.name = name
        self.url = url
        self.logo = logo
        self.categories = categories
        self.userAgent = userAgent
        self.referrer = referrer
    }
}

/// A category of the playlist with its channels, in the order of the playlist.
public struct ChannelGroup: Hashable, Sendable {
    public var name: String
    public var channels: [Channel]

    private static let uncategorized = "Sem categoria"

    // The categories of iptv-org.
    private static let translations = [
        "Animation": "Animação", "Auto": "Automóveis", "Business": "Negócios", "Classic": "Clássicos", "Comedy": "Comédia",
        "Cooking": "Culinária", "Culture": "Cultura", "Documentary": "Documentários", "Education": "Educação",
        "Entertainment": "Entretenimento", "Family": "Família", "General": "Geral", "Interactive": "Interativo", "Kids": "Infantil",
        "Legislative": "Legislativo", "Lifestyle": "Estilo de vida", "Movies": "Filmes", "Music": "Música", "News": "Notícias",
        "Outdoor": "Ar livre", "Public": "Públicos", "Relax": "Relaxamento", "Religious": "Religiosos", "Science": "Ciência",
        "Series": "Séries", "Shop": "Compras", "Sports": "Esportes", "Travel": "Viagens", "Weather": "Clima", "XXX": "Adulto",
        "Undefined": uncategorized, "": uncategorized,
    ]

    /// All the channels first, then one group per category in alphabetical order, then the uncategorized ones.
    public static func groups(of channels: [Channel]) -> [ChannelGroup] {
        guard !channels.isEmpty else { return [] }
        var byCategory: [String: [Channel]] = [:]
        for channel in channels {
            let categories = channel.categories.isEmpty ? [""] : channel.categories
            for category in Set(categories.map { translations[$0] ?? $0 }) {
                byCategory[category, default: []].append(channel)
            }
        }
        let names = byCategory.keys.filter { $0 != uncategorized }
            .sorted { $0.compare($1, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedAscending }
        return [ChannelGroup(name: "Todos", channels: channels)]
            + (names + [uncategorized]).compactMap { name in byCategory[name].map { ChannelGroup(name: name, channels: $0) } }
    }

    /// Where ↑ and ↓ take the player, around the ends.
    public func index(from index: Int, offset: Int) -> Int {
        (index + offset + channels.count) % channels.count
    }
}

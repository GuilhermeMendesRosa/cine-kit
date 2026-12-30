import Foundation
import Testing
@testable import CineKitCore

struct ChannelGroupTests {
    private func channel(_ name: String, _ categories: String...) -> Channel {
        Channel(name: name, url: URL(string: "https://example.com/a.m3u8")!, categories: categories)
    }

    @Test func allChannelsComeFirst() {
        let groups = ChannelGroup.groups(of: [channel("B", "Animation"), channel("A", "News")])
        #expect(groups.first?.name == "Todos")
        #expect(groups.first?.channels.map(\.name) == ["B", "A"])
    }

    @Test func translatesAndSortsCategories() {
        let groups = ChannelGroup.groups(of: [channel("A", "Shop"), channel("B", "Comedy"), channel("C", "Science"), channel("D", "Animation"), channel("E", "Auto"), channel("F", "Outdoor")])
        #expect(groups.map(\.name) == ["Todos", "Animação", "Ar livre", "Automóveis", "Ciência", "Comédia", "Compras"])
    }

    @Test func channelInTwoCategoriesShowsInBoth() {
        let groups = ChannelGroup.groups(of: [channel("Gloob", "Animation", "Kids"), channel("Cartoon", "Kids")])
        #expect(groups.map(\.name) == ["Todos", "Animação", "Infantil"])
        #expect(groups.map { $0.channels.map(\.name) } == [["Gloob", "Cartoon"], ["Gloob"], ["Gloob", "Cartoon"]])
    }

    @Test func uncategorizedComeLast() {
        let groups = ChannelGroup.groups(of: [channel("A", "Undefined"), channel("B"), channel("C", ""), channel("D", "Travel")])
        #expect(groups.map(\.name) == ["Todos", "Viagens", "Sem categoria"])
        #expect(groups.last?.channels.map(\.name) == ["A", "B", "C"])
    }

    @Test func unknownCategoryKeepsItsName() {
        #expect(ChannelGroup.groups(of: [channel("A", "Canais Abertos")]).map(\.name) == ["Todos", "Canais Abertos"])
    }

    @Test func noChannelsMeansNoGroups() {
        #expect(ChannelGroup.groups(of: []).isEmpty)
    }

    @Test func zappingWrapsAround() {
        let group = ChannelGroup.groups(of: [channel("A"), channel("B"), channel("C")])[0]
        #expect(group.index(from: 0, offset: 1) == 1)
        #expect(group.index(from: 2, offset: 1) == 0)
        #expect(group.index(from: 0, offset: -1) == 2)
    }
}

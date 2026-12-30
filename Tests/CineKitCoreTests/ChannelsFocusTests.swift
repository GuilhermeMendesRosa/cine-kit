import Testing
@testable import CineKitCore

struct ChannelsFocusTests {
    /// Three categories, the one on screen with 10 channels: rows of 4, 4 and 2.
    private func move(_ target: ChannelsFocusTarget, _ direction: MoveDirection, category: Int = 1, channelCount: Int = 10) -> ChannelsFocusState {
        ChannelsFocus.move(ChannelsFocusState(target: target, category: category), direction: direction, categoryCount: 3, channelCount: channelCount)
    }

    @Test func downFromBackReturnsToTheCategoryOnScreen() {
        #expect(move(.back, .down) == ChannelsFocusState(target: .category(1), category: 1))
    }

    @Test func otherArrowsOnBackStay() {
        for direction in [MoveDirection.up, .left, .right] {
            #expect(move(.back, direction).target == .back)
        }
    }

    @Test func upAndDownOnACategoryShowTheNextOne() {
        #expect(move(.category(1), .down) == ChannelsFocusState(target: .category(2), category: 2))
        #expect(move(.category(1), .up) == ChannelsFocusState(target: .category(0), category: 0))
    }

    @Test func downOnTheLastCategoryStays() {
        #expect(move(.category(2), .down, category: 2) == ChannelsFocusState(target: .category(2), category: 2))
    }

    @Test func upOnTheFirstCategoryFocusesBack() {
        #expect(move(.category(0), .up, category: 0) == ChannelsFocusState(target: .back, category: 0))
    }

    @Test func rightOnACategoryEntersTheFirstChannel() {
        #expect(move(.category(1), .right) == ChannelsFocusState(target: .channel(0), category: 1))
        #expect(move(.category(1), .right, channelCount: 1).target == .channel(0))
    }

    @Test func rightOnACategoryWithoutChannelsStays() {
        #expect(move(.category(1), .right, channelCount: 0).target == .category(1))
    }

    @Test func leftOnACategoryStays() {
        #expect(move(.category(1), .left).target == .category(1))
    }

    @Test func arrowsMoveInsideTheGrid() {
        #expect(move(.channel(1), .right).target == .channel(2))
        #expect(move(.channel(2), .left).target == .channel(1))
        #expect(move(.channel(1), .down).target == .channel(5))
        #expect(move(.channel(5), .up).target == .channel(1))
        #expect(move(.channel(4), .up).target == .channel(0))
    }

    @Test func leftOnTheFirstColumnReturnsToTheCategoryOnScreen() {
        #expect(move(.channel(4), .left) == ChannelsFocusState(target: .category(1), category: 1))
    }

    @Test func rightStopsAtTheLastColumnAndTheLastChannel() {
        #expect(move(.channel(3), .right).target == .channel(3))
        #expect(move(.channel(9), .right).target == .channel(9))
    }

    @Test func upOnTheFirstRowFocusesBack() {
        #expect(move(.channel(3), .up) == ChannelsFocusState(target: .back, category: 1))
    }

    @Test func downToAShorterRowLandsOnTheLastChannel() {
        #expect(move(.channel(7), .down).target == .channel(9))
    }

    @Test func downOnTheLastRowStays() {
        #expect(move(.channel(8), .down).target == .channel(8))
        // A last row with all its columns.
        #expect(move(.channel(5), .down, channelCount: 8).target == .channel(5))
    }
}

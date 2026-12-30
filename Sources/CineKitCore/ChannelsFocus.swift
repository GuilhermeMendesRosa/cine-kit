public enum ChannelsFocusTarget: Hashable, Sendable {
    case back
    case category(Int)
    case channel(Int)
}

public struct ChannelsFocusState: Hashable, Sendable {
    public var target: ChannelsFocusTarget
    /// The category whose channels are on screen.
    public var category: Int

    public init(target: ChannelsFocusTarget, category: Int) {
        self.target = target
        self.category = category
    }
}

/// Arrow navigation of the live TV channels: the focus layer of ADR 0007, extended to a list beside a grid (ADR 0026).
public enum ChannelsFocus {
    public static let columns = 4

    public static func move(_ state: ChannelsFocusState, direction: MoveDirection, categoryCount: Int, channelCount: Int) -> ChannelsFocusState {
        switch state.target {
        case .back:
            guard direction == .down else { return state }
            return ChannelsFocusState(target: .category(state.category), category: state.category)
        case .category(let index):
            switch direction {
            case .up where index == 0: return ChannelsFocusState(target: .back, category: index)
            case .up: return ChannelsFocusState(target: .category(index - 1), category: index - 1)
            case .down:
                let next = min(index + 1, categoryCount - 1)
                return ChannelsFocusState(target: .category(next), category: next)
            case .right where channelCount > 0: return ChannelsFocusState(target: .channel(0), category: index)
            case .left, .right: return state
            }
        case .channel(let index):
            let column = index % columns
            let next: Int
            switch direction {
            case .left where column == 0: return ChannelsFocusState(target: .category(state.category), category: state.category)
            case .up where index < columns: return ChannelsFocusState(target: .back, category: state.category)
            case .left: next = index - 1
            case .up: next = index - columns
            case .right: next = column == columns - 1 ? index : min(index + 1, channelCount - 1)
            case .down:
                let isLastRow = index / columns == (channelCount - 1) / columns
                next = isLastRow ? index : min(index + columns, channelCount - 1)
            }
            return ChannelsFocusState(target: .channel(next), category: state.category)
        }
    }
}

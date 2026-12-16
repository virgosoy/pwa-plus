import Foundation

/// One card in the switcher: presentation data for a single instance card.
public struct SwitcherCard: Identifiable, Equatable {
    public let id: Instance.ID
    /// Page title when declared, otherwise the entry relative path.
    public let name: String
    /// `#序号` when more than one card shares the entry relative path.
    public let badge: String?
    public let preview: SwitcherPreview
    /// Placeholder prompt for evicted and not-open cards; nil while running.
    public let statusText: String?
    /// VoiceOver label naming the card, its badge, and its state.
    public let accessibilityLabel: String
    public let isCurrent: Bool
}

/// Presentation data for the full-screen switcher: the ordered card array
/// derived from the session's cards (already most-recently-used first).
public struct SwitcherPresentation: Equatable {
    public let cards: [SwitcherCard]

    public var isEmpty: Bool { cards.isEmpty }

    public init(
        cards: [Instance],
        currentInstanceID: Instance.ID?,
        hasImage: (Instance.ID) -> Bool
    ) {
        let orderedCards = cards.enumerated()
            .sorted { lhs, rhs in
                if lhs.element.lastUsed != rhs.element.lastUsed {
                    return lhs.element.lastUsed > rhs.element.lastUsed
                }
                return lhs.offset < rhs.offset
            }
            .map(\.element)
        let cardsPerEntryPath = Dictionary(grouping: orderedCards, by: \.entryPath)
            .mapValues(\.count)
        self.cards = orderedCards.map { instance in
            let preview = SwitcherPreview(instance: instance, hasImage: hasImage(instance.id))
            let badge = (cardsPerEntryPath[instance.entryPath] ?? 0) > 1
                ? "#\(instance.ordinal)"
                : nil
            let statusText = Self.statusText(for: instance.state)
            let isCurrent = instance.id == currentInstanceID
            return SwitcherCard(
                id: instance.id,
                name: preview.fallbackText,
                badge: badge,
                preview: preview,
                statusText: statusText,
                accessibilityLabel: Self.accessibilityLabel(
                    name: preview.fallbackText,
                    badge: badge,
                    statusText: statusText,
                    isCurrent: isCurrent
                ),
                isCurrent: isCurrent
            )
        }
    }

    private static func accessibilityLabel(
        name: String,
        badge: String?,
        statusText: String?,
        isCurrent: Bool
    ) -> String {
        var components = [badge.map { "\(name) \($0)" } ?? name]
        if let statusText {
            components.append(statusText)
        } else if isCurrent {
            components.append("当前")
        }
        return components.joined(separator: "，")
    }

    private static func statusText(for state: InstanceState) -> String? {
        switch state {
        case .running:
            return nil
        case .evicted:
            return "已回收，点按重新加载"
        case .notOpen:
            return "未打开，点按重新加载"
        }
    }
}

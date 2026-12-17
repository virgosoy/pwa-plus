import Foundation

/// One row in the address-bar running-instance chooser panel.
public struct InstanceChooserRow: Identifiable, Equatable {
    public let id: Instance.ID
    /// `#序号` of the instance within its entry relative path.
    public let badge: String
    /// Page title when declared, otherwise the instance's current relative path.
    public let name: String
    /// The instance's most recently loaded fixed-host relative path.
    public let currentPath: String
    public let hasImage: Bool
    public let isCurrent: Bool
    public let accessibilityLabel: String
}

/// Presentation data for the address-bar chooser: the running instances that
/// share an entry relative path, most recently used first. The panel only
/// reads this data and dispatches select / create-new / cancel actions.
public struct InstanceChooserPresentation: Equatable {
    public let path: String
    public let rows: [InstanceChooserRow]

    public var isEmpty: Bool { rows.isEmpty }

    public init(
        choices: [Instance],
        currentInstanceID: Instance.ID?,
        hasImage: (Instance.ID) -> Bool
    ) {
        let orderedChoices = mostRecentlyUsedFirst(choices)
        self.path = orderedChoices.first?.entryPath ?? ""
        self.rows = orderedChoices.map { instance in
            let title = instance.trimmedTitle
            let name = title ?? instance.lastPath
            let badge = "#\(instance.ordinal)"
            let isCurrent = instance.id == currentInstanceID
            return InstanceChooserRow(
                id: instance.id,
                badge: badge,
                name: name,
                currentPath: instance.lastPath,
                hasImage: hasImage(instance.id),
                isCurrent: isCurrent,
                accessibilityLabel: Self.accessibilityLabel(
                    name: name,
                    hasTitle: title != nil,
                    badge: badge,
                    currentPath: instance.lastPath,
                    isCurrent: isCurrent
                )
            )
        }
    }

    private static func accessibilityLabel(
        name: String,
        hasTitle: Bool,
        badge: String,
        currentPath: String,
        isCurrent: Bool
    ) -> String {
        var components = ["\(name) \(badge)"]
        if hasTitle, currentPath != name {
            components.append(currentPath)
        }
        if isCurrent {
            components.append("当前")
        }
        return components.joined(separator: "，")
    }
}

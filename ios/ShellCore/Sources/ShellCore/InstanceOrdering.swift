import Foundation

/// Instances ordered most recently used first, preserving input order on ties.
func mostRecentlyUsedFirst(_ instances: [Instance]) -> [Instance] {
    instances.enumerated()
        .sorted { lhs, rhs in
            if lhs.element.lastUsed != rhs.element.lastUsed {
                return lhs.element.lastUsed > rhs.element.lastUsed
            }
            return lhs.offset < rhs.offset
        }
        .map(\.element)
}

extension Instance {
    /// The page title with surrounding whitespace removed, or nil when absent
    /// or blank.
    var trimmedTitle: String? {
        guard let title else { return nil }
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}

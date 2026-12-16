import Foundation

/// Pure presentation data for a switcher card's preview area. The host
/// supplies whether a screenshot is available (in memory, or later from disk);
/// the preview decides whether to show that image, whether to dim it for a
/// placeholder card, and what text to fall back to when no image exists.
public struct SwitcherPreview: Equatable {
    public let instanceID: UUID
    public let state: InstanceState
    public let hasImage: Bool
    /// Evicted and not-open cards dim their retained screenshot. Text-only
    /// placeholders have no image to dim.
    public let isDimmed: Bool
    /// Shown when there is no screenshot: the page title when present,
    /// otherwise the instance's entry relative path.
    public let fallbackText: String

    public init(instance: Instance, hasImage: Bool) {
        self.instanceID = instance.id
        self.state = instance.state
        self.hasImage = hasImage
        self.isDimmed = hasImage && instance.state != .running
        let trimmedTitle = instance.title?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        self.fallbackText = trimmedTitle.isEmpty ? instance.entryPath : trimmedTitle
    }
}

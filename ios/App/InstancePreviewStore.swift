import Combine
import ShellCore
import UIKit
import WebKit

/// In-memory switcher screenshots keyed by instance id, with optional
/// persistence to the shell sandbox. Capturing uses `WKWebView.takeSnapshot`;
/// a failed capture keeps any previous image, and with no image the preview
/// falls back to text. When 「重启后保留切换器截图」 is on, captures are also
/// written to disk and restored placeholders load their last saved screenshot.
/// Closing a card releases its image and deletes its saved file.
final class InstancePreviewStore: ObservableObject {
    @Published private(set) var images: [UUID: UIImage] = [:]

    private static let savedImageJPEGQuality: CGFloat = 0.7

    private let screenshotStore: SwitcherScreenshotStore
    private var isPersistenceEnabled: () -> Bool = { false }

    /// Latest capture generation per instance. Bumping or removing the token
    /// makes any earlier in-flight capture's result stale and ignored.
    private var latestCaptureTokens: [UUID: Int] = [:]
    /// Images whose current contents were loaded from disk for restored
    /// placeholder cards, so clearing saved screenshots can drop them.
    private var diskLoadedImageIDs: Set<UUID> = []
    /// Incremented whenever saved files are cleared. A capture started before
    /// the clear must not rewrite a file when it lands afterwards.
    private var savedScreenshotEpoch = 0

    init(screenshotStore: SwitcherScreenshotStore = .appDefault()) {
        self.screenshotStore = screenshotStore
    }

    func image(for instanceID: UUID) -> UIImage? {
        images[instanceID]
    }

    /// Bind the current value of 「重启后保留切换器截图」.
    func configurePersistence(isEnabled provider: @escaping () -> Bool) {
        isPersistenceEnabled = provider
    }

    /// Load saved screenshots for restored placeholder cards. Does nothing
    /// while the persistence setting is off; an existing in-memory image wins.
    func loadSavedImages(for instanceIDs: [UUID]) {
        guard isPersistenceEnabled() else { return }
        var updated = images
        var loadedIDs: [UUID] = []
        for instanceID in instanceIDs where updated[instanceID] == nil {
            guard let data = screenshotStore.load(for: instanceID),
                  let image = UIImage(data: data) else { continue }
            updated[instanceID] = image
            loadedIDs.append(instanceID)
        }
        guard !loadedIDs.isEmpty else { return }
        diskLoadedImageIDs.formUnion(loadedIDs)
        images = updated
    }

    /// Drop screenshots that were loaded from disk after the saved files were
    /// cleared. Live in-memory captures are kept, and any captures still in
    /// flight are prevented from writing a file after the clear.
    func purgeSavedImages() {
        savedScreenshotEpoch += 1
        guard !diskLoadedImageIDs.isEmpty else { return }
        var updated = images
        for instanceID in diskLoadedImageIDs {
            updated.removeValue(forKey: instanceID)
        }
        diskLoadedImageIDs.removeAll()
        images = updated
    }

    /// Write the current in-memory preview for an instance to disk when
    /// persistence is on, e.g. when a hidden instance is evicted. No-op when
    /// there is no image or the setting is off.
    func persistCurrentImage(for instanceID: UUID) {
        guard let image = images[instanceID] else { return }
        persist(image, for: instanceID)
    }

    /// Capture a snapshot of `webView` asynchronously on the main queue.
    /// Only the latest capture for an instance wins. `completion` runs on the
    /// main queue whether the capture succeeded, failed, or was superseded.
    func captureSnapshot(
        of webView: WKWebView,
        for instanceID: UUID,
        completion: (() -> Void)? = nil
    ) {
        let token = (latestCaptureTokens[instanceID] ?? 0) + 1
        latestCaptureTokens[instanceID] = token
        let epoch = savedScreenshotEpoch
        let configuration = WKSnapshotConfiguration()
        configuration.afterScreenUpdates = false
        webView.takeSnapshot(with: configuration) { [weak self] image, _ in
            DispatchQueue.main.async {
                if let self, self.latestCaptureTokens[instanceID] == token, let image {
                    self.setImage(image, for: instanceID)
                    if self.savedScreenshotEpoch == epoch {
                        self.persist(image, for: instanceID)
                    }
                }
                completion?()
            }
        }
    }

    func setImage(_ image: UIImage, for instanceID: UUID) {
        diskLoadedImageIDs.remove(instanceID)
        var updated = images
        updated[instanceID] = image
        images = updated
    }

    private func persist(_ image: UIImage, for instanceID: UUID) {
        guard isPersistenceEnabled(),
              let data = image.jpegData(compressionQuality: Self.savedImageJPEGQuality)
        else { return }
        screenshotStore.save(data, for: instanceID)
    }

    /// Release the stored screenshot, discard any capture still in flight, and
    /// delete the card's saved screenshot file if one exists.
    func remove(_ instanceID: UUID) {
        latestCaptureTokens.removeValue(forKey: instanceID)
        diskLoadedImageIDs.remove(instanceID)
        screenshotStore.delete(for: instanceID)
        var updated = images
        guard updated.removeValue(forKey: instanceID) != nil else { return }
        images = updated
    }
}

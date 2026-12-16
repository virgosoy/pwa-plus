import Combine
import UIKit
import WebKit

/// In-memory switcher screenshots keyed by instance id. Capturing uses
/// `WKWebView.takeSnapshot`; a failed capture keeps any previous image, and
/// with no image the preview falls back to text. Closing a card releases its
/// image.
final class InstancePreviewStore: ObservableObject {
    @Published private(set) var images: [UUID: UIImage] = [:]

    /// Latest capture generation per instance. Bumping or removing the token
    /// makes any earlier in-flight capture's result stale and ignored.
    private var latestCaptureTokens: [UUID: Int] = [:]

    func image(for instanceID: UUID) -> UIImage? {
        images[instanceID]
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
        let configuration = WKSnapshotConfiguration()
        configuration.afterScreenUpdates = false
        webView.takeSnapshot(with: configuration) { [weak self] image, _ in
            DispatchQueue.main.async {
                if let self, self.latestCaptureTokens[instanceID] == token, let image {
                    self.setImage(image, for: instanceID)
                }
                completion?()
            }
        }
    }

    func setImage(_ image: UIImage, for instanceID: UUID) {
        var updated = images
        updated[instanceID] = image
        images = updated
    }

    /// Release the stored screenshot and discard any capture still in flight.
    func remove(_ instanceID: UUID) {
        latestCaptureTokens.removeValue(forKey: instanceID)
        var updated = images
        guard updated.removeValue(forKey: instanceID) != nil else { return }
        images = updated
    }
}

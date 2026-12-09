import Foundation
import ShellCore
import UIKit

/// Opens the requested link with the system handler: Safari for http/https.
/// `ShellCore` stays UIKit-free; this is the app-side adapter it calls into.
final class SafariExternalLinkOpener: ExternalLinkOpening {
    func open(_ url: URL) {
        Task { @MainActor in
            UIApplication.shared.open(url, options: [:], completionHandler: nil)
        }
    }
}

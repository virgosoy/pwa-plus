import SwiftUI
import UIKit

/// SwiftUI host for the multi-WebView container. The manager owns the
/// container and the instance WebViews; this representable only hands the
/// container to SwiftUI and keeps the navigation callback current.
struct ShellWebHost: UIViewRepresentable {
    let manager: InstanceWebViewManager
    let onNavigationEvent: (ShellWebNavigationEvent) -> Void

    func makeUIView(context: Context) -> ShellWebContainerView {
        updateHandler()
        return manager.containerView
    }

    func updateUIView(_ uiView: ShellWebContainerView, context: Context) {
        updateHandler()
    }

    private func updateHandler() {
        manager.onNavigationEvent = onNavigationEvent
    }
}

/// Keeps every child WebView (hidden or visible) at the container's full size.
final class ShellWebContainerView: UIView {
    override func layoutSubviews() {
        super.layoutSubviews()
        for subview in subviews {
            subview.frame = bounds
        }
    }
}

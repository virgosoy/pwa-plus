import Combine
import SwiftUI

/// Thin determinate loading bar pinned to the top edge of the web area.
/// Renders the visible instance's `WKWebView` main-frame load progress:
/// appears after a short delay so fast loads do not flash, fills to 100% on
/// completion, and fades out on completion or failure.
struct LoadingProgressBar: View {
    @ObservedObject var controller: ShellWebController

    private static let barHeight: CGFloat = 2
    private static let showDelay: Double = 0.2
    private static let transitionDuration: Double = 0.15
    private static let completionHold: Double = 0.25
    private static let fadeDuration: Double = 0.25
    /// `estimatedProgress` at or above this counts as a completed load.
    private static let completionThreshold: Double = 0.99

    @State private var progress: Double = 0
    @State private var opacity: Double = 0
    @State private var isShown = false
    /// Invalidates in-flight delayed show / hold / fade tasks whenever the
    /// load lifecycle restarts.
    @State private var epoch = 0

    var body: some View {
        GeometryReader { proxy in
            Rectangle()
                .fill(Color.accentColor)
                .frame(width: proxy.size.width * CGFloat(clampedProgress))
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(height: Self.barHeight)
        .opacity(opacity)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onAppear {
            // Entering an already-loading instance (switch back mid-load)
            // follows the same delayed-show rule as a fresh load.
            if controller.isLoading {
                beginLoad()
            }
        }
        .onChange(of: controller.isLoading) { isLoading in
            if isLoading {
                beginLoad()
            } else {
                finishLoad()
            }
        }
        .onChange(of: controller.estimatedProgress) { newValue in
            guard controller.isLoading, isShown else { return }
            withAnimation(.linear(duration: Self.transitionDuration)) {
                progress = newValue
            }
        }
    }

    private var clampedProgress: Double {
        min(max(progress, 0), 1)
    }

    private static func nanoseconds(_ seconds: Double) -> UInt64 {
        UInt64(seconds * 1_000_000_000)
    }

    /// Start a new load cycle: cancel any pending show/hold/fade, hide the
    /// old bar immediately, then reveal after the anti-flash delay if the
    /// load is still running.
    private func beginLoad() {
        epoch += 1
        let token = epoch
        isShown = false
        setProgressWithoutAnimation(0)
        setOpacityWithoutAnimation(0)
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: Self.nanoseconds(Self.showDelay))
            guard token == epoch, controller.isLoading else { return }
            isShown = true
            progress = controller.estimatedProgress
            withAnimation(.easeOut(duration: Self.transitionDuration)) {
                opacity = 1
            }
        }
    }

    /// Finish the current load cycle. A completed load fills to 100%, holds
    /// briefly after the fill, then fades; a failure snaps to the real
    /// progress and fades from there.
    private func finishLoad() {
        epoch += 1
        let token = epoch
        // Finished within the show delay: never appeared, nothing to fade.
        guard isShown else { return }
        let completed = controller.estimatedProgress >= Self.completionThreshold
        Task { @MainActor in
            if completed {
                withAnimation(.easeOut(duration: Self.transitionDuration)) {
                    progress = 1
                }
                try? await Task.sleep(nanoseconds: Self.nanoseconds(Self.transitionDuration))
                guard token == epoch else { return }
                try? await Task.sleep(nanoseconds: Self.nanoseconds(Self.completionHold))
                guard token == epoch else { return }
            } else {
                setProgressWithoutAnimation(controller.estimatedProgress)
            }
            withAnimation(.easeOut(duration: Self.fadeDuration)) {
                opacity = 0
            }
            try? await Task.sleep(nanoseconds: Self.nanoseconds(Self.fadeDuration))
            guard token == epoch else { return }
            isShown = false
            progress = 0
        }
    }

    private func setOpacityWithoutAnimation(_ value: Double) {
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            opacity = value
        }
    }

    private func setProgressWithoutAnimation(_ value: Double) {
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            progress = value
        }
    }
}

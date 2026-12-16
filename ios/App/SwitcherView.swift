import ShellCore
import SwiftUI
import UIKit

/// Full-screen card switcher shell. It reads `SwitcherPresentation` and an
/// image lookup, and only dispatches select / close / dismiss actions; all
/// session rules live in `ShellCore` and `InstanceSessionModel`. Replacing this
/// view's form does not touch `ShellCore` or instance management.
struct SwitcherView: View {
    let presentation: SwitcherPresentation
    let image: (Instance.ID) -> UIImage?
    let onSelect: (Instance.ID) -> Void
    let onClose: (Instance.ID) -> Void
    let onDismiss: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            header
            if presentation.isEmpty {
                emptyState
            } else {
                cardList
            }
        }
        .background(Color(UIColor.systemGroupedBackground).ignoresSafeArea())
    }

    private var header: some View {
        HStack {
            Text("切换器")
                .font(.title2.bold())
            Spacer()
            Button("完成", action: onDismiss)
                .accessibilityLabel("关闭切换器")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Spacer()
            Image(systemName: "rectangle.stack")
                .font(.system(size: 44))
                .foregroundColor(.secondary)
            Text("没有打开的卡片")
                .font(.headline)
            Text("在地址栏输入相对路径打开子应用")
                .font(.footnote)
                .foregroundColor(.secondary)
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.horizontal, 16)
        .accessibilityElement(children: .combine)
    }

    /// Horizontal full-height cards, most recently used first. Sideways
    /// scrolling leaves the vertical swipe-up-to-close gesture unambiguous.
    private var cardList: some View {
        GeometryReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: 16) {
                    ForEach(presentation.cards) { card in
                        SwitcherCardView(
                            card: card,
                            image: image(card.id),
                            onSelect: { onSelect(card.id) },
                            onClose: { onClose(card.id) }
                        )
                        .frame(
                            width: max(proxy.size.width - 64, 220),
                            height: proxy.size.height - 16
                        )
                    }
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 16)
                .frame(minWidth: proxy.size.width, minHeight: proxy.size.height, alignment: .leading)
            }
        }
    }
}

/// Connects the live session cards and in-memory previews to the pure switcher
/// shell. Rebuilds `SwitcherPresentation` whenever cards or screenshots change.
struct SwitcherScreen: View {
    @ObservedObject var previews: InstancePreviewStore
    let cards: [Instance]
    let currentInstanceID: Instance.ID?
    let onSelect: (Instance.ID) -> Void
    let onClose: (Instance.ID) -> Void
    let onDismiss: () -> Void

    var body: some View {
        let presentation = SwitcherPresentation(
            cards: cards,
            currentInstanceID: currentInstanceID,
            hasImage: { previews.image(for: $0) != nil }
        )
        SwitcherView(
            presentation: presentation,
            image: { previews.image(for: $0) },
            onSelect: onSelect,
            onClose: onClose,
            onDismiss: onDismiss
        )
    }
}

private struct SwitcherCardView: View {
    let card: SwitcherCard
    let image: UIImage?
    let onSelect: () -> Void
    let onClose: () -> Void

    private static let swipeUpCloseDistance: CGFloat = 60

    var body: some View {
        ZStack(alignment: .topTrailing) {
            Button(action: onSelect) {
                cardContent
            }
            .buttonStyle(.plain)
            .accessibilityLabel(card.accessibilityLabel)
            .accessibilityHint(card.preview.state == .running ? "点按切换" : "点按重新加载")
            .accessibilityAction(named: Text("关闭")) {
                onClose()
            }

            closeButton
                .padding(4)
        }
        .simultaneousGesture(
            DragGesture(minimumDistance: 30)
                .onEnded { value in
                    let vertical = value.translation.height
                    let horizontal = value.translation.width
                    if vertical < -Self.swipeUpCloseDistance,
                       abs(vertical) > abs(horizontal) {
                        onClose()
                    }
                }
        )
    }

    private var cardContent: some View {
        VStack(alignment: .leading, spacing: 0) {
            previewArea
            infoBar
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Color(UIColor.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(
                    card.isCurrent ? Color.accentColor : Color.clear,
                    lineWidth: 3
                )
        )
        .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var previewArea: some View {
        ZStack {
            Color(UIColor.tertiarySystemFill)

            if card.preview.hasImage, let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .saturation(card.preview.isDimmed ? 0 : 1)
                if card.preview.isDimmed {
                    Color.black.opacity(0.35)
                }
            } else {
                textPlaceholder
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipped()
        .overlay(alignment: .topLeading) {
            if let badge = card.badge {
                badgeView(badge)
            }
        }
    }

    private var textPlaceholder: some View {
        VStack(spacing: 8) {
            Image(systemName: "doc.text")
                .font(.title)
                .foregroundColor(.secondary)
            Text(card.name)
                .font(.headline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .lineLimit(3)
                .padding(.horizontal, 16)
        }
    }

    private func badgeView(_ badge: String) -> some View {
        Text(badge)
            .font(.caption.bold())
            .foregroundColor(.white)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(Capsule().fill(Color.black.opacity(0.65)))
            .padding(8)
    }

    private var infoBar: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(card.name)
                .font(.headline)
                .lineLimit(1)
            if let statusText = card.statusText {
                Text(statusText)
                    .font(.footnote)
                    .foregroundColor(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
    }

    private var closeButton: some View {
        Button(action: onClose) {
            Image(systemName: "xmark")
                .font(.footnote.weight(.bold))
                .foregroundColor(.white)
                .frame(width: 28, height: 28)
                .background(Circle().fill(Color.black.opacity(0.55)))
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .accessibilityLabel(closeAccessibilityLabel)
    }

    private var closeAccessibilityLabel: String {
        if let badge = card.badge {
            return "关闭 \(card.name) \(badge)"
        }
        return "关闭 \(card.name)"
    }
}

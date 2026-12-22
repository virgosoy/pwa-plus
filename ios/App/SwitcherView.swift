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
                cardGrid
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

    /// Two-column vertical grid, most recently used first. Four cards fit on
    /// one iPhone screen, so the common case needs no scrolling.
    private var cardGrid: some View {
        ScrollView(.vertical, showsIndicators: false) {
            LazyVGrid(
                columns: [
                    GridItem(.flexible(), spacing: 12, alignment: .top),
                    GridItem(.flexible(), spacing: 12, alignment: .top)
                ],
                alignment: .leading,
                spacing: 12
            ) {
                ForEach(presentation.cards) { card in
                    SwitcherCardView(
                        card: card,
                        image: image(card.id),
                        onSelect: { onSelect(card.id) },
                        onClose: { onClose(card.id) }
                    )
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 16)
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

    /// Width:height of the preview area. A portrait 2:3 cell keeps two rows
    /// of cards fully visible on one iPhone screen.
    private static let previewAspectRatio: CGFloat = 2.0 / 3.0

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
    }

    private var cardContent: some View {
        VStack(alignment: .leading, spacing: 0) {
            previewArea
            infoBar
        }
        .frame(maxWidth: .infinity, alignment: .top)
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

    /// The screenshot to show, or nil when the card falls back to text.
    private var shownImage: UIImage? {
        card.preview.hasImage ? image : nil
    }

    private var previewArea: some View {
        Color(UIColor.tertiarySystemFill)
            .aspectRatio(Self.previewAspectRatio, contentMode: .fit)
            .overlay(alignment: .top) {
                if let shownImage {
                    Image(uiImage: shownImage)
                        .resizable()
                        .scaledToFill()
                        .saturation(card.preview.isDimmed ? 0 : 1)
                } else {
                    textPlaceholder
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .overlay {
                if shownImage != nil, card.preview.isDimmed {
                    Color.black.opacity(0.35)
                }
            }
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
                .font(.title2)
                .foregroundColor(.secondary)
            Text(card.name)
                .font(.subheadline.weight(.semibold))
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .lineLimit(3)
                .padding(.horizontal, 12)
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
        VStack(alignment: .leading, spacing: 2) {
            Text(card.name)
                .font(.subheadline.weight(.semibold))
                .lineLimit(1)
            if let statusText = card.statusText {
                Text(statusText)
                    .font(.footnote)
                    .foregroundColor(.secondary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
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

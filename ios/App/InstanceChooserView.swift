import ShellCore
import SwiftUI
import UIKit

/// Sheet shown when an address-bar submission matches running instances for
/// the same entry relative path. It lists the running instances and dispatches
/// select / create-new / cancel actions; all session rules stay in `ShellCore`
/// and `InstanceSessionModel`.
struct InstanceChooserPanel: View {
    let presentation: InstanceChooserPresentation
    let image: (Instance.ID) -> UIImage?
    let onSelect: (Instance.ID) -> Void
    let onCreateNew: (String) -> Void
    let onCancel: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            Divider()
            if presentation.isEmpty {
                emptyState
            } else {
                rowList
            }
            Divider()
            actions
        }
        .background(Color(UIColor.systemGroupedBackground))
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("选择运行中的实例")
                .font(.title3.bold())
            if !presentation.path.isEmpty {
                Text(presentation.path)
                    .font(.footnote)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    private var emptyState: some View {
        VStack(spacing: 8) {
            Image(systemName: "rectangle.stack")
                .font(.title)
                .foregroundColor(.secondary)
            Text("没有运行中的实例")
                .font(.footnote)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var rowList: some View {
        ScrollView {
            VStack(spacing: 8) {
                ForEach(presentation.rows) { row in
                    rowButton(row)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
    }

    private func rowButton(_ row: InstanceChooserRow) -> some View {
        Button(action: { onSelect(row.id) }) {
            HStack(spacing: 12) {
                thumbnail(for: row)
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(row.name)
                            .font(.body.weight(.medium))
                            .lineLimit(1)
                        badgeView(row.badge)
                    }
                    if row.name != row.currentPath {
                        Text(row.currentPath)
                            .font(.footnote)
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                    }
                }
                Spacer(minLength: 8)
                if row.isCurrent {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundColor(.accentColor)
                        .accessibilityHidden(true)
                }
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(UIColor.secondarySystemGroupedBackground))
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(row.accessibilityLabel)
        .accessibilityHint("点按切换")
    }

    private func thumbnail(for row: InstanceChooserRow) -> some View {
        ZStack {
            Color(UIColor.tertiarySystemFill)
            if row.hasImage, let thumbnailImage = image(row.id) {
                Image(uiImage: thumbnailImage)
                    .resizable()
                    .scaledToFill()
            } else {
                Image(systemName: "doc.text")
                    .foregroundColor(.secondary)
            }
        }
        .frame(width: 56, height: 72)
        .clipped()
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .accessibilityHidden(true)
    }

    private func badgeView(_ badge: String) -> some View {
        Text(badge)
            .font(.caption.bold())
            .foregroundColor(.white)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(Capsule().fill(Color.black.opacity(0.65)))
    }

    private var actions: some View {
        VStack(spacing: 8) {
            Button(action: { onCreateNew(presentation.path) }) {
                Label("新建实例", systemImage: "plus")
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderedProminent)
            .disabled(presentation.path.isEmpty)
            .accessibilityLabel("新建实例")

            Button(action: onCancel) {
                Text("取消")
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("取消")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }
}

/// Connects the live running-instance choices and in-memory previews to the
/// pure chooser panel.
struct InstanceChooserScreen: View {
    @ObservedObject var previews: InstancePreviewStore
    let choices: [Instance]
    let currentInstanceID: Instance.ID?
    let onSelect: (Instance.ID) -> Void
    let onCreateNew: (String) -> Void
    let onCancel: () -> Void

    var body: some View {
        let presentation = InstanceChooserPresentation(
            choices: choices,
            currentInstanceID: currentInstanceID,
            hasImage: { previews.image(for: $0) != nil }
        )
        InstanceChooserPanel(
            presentation: presentation,
            image: { previews.image(for: $0) },
            onSelect: onSelect,
            onCreateNew: onCreateNew,
            onCancel: onCancel
        )
    }
}

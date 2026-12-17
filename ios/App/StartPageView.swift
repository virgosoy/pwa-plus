import SwiftUI
import UIKit

/// Shown in the web area when no instance is running. Lists recent-visit paths
/// that can be opened, or points the user to the address bar when empty. Only
/// dispatches open actions; opening rules live in `ShellCore`.
struct StartPageView: View {
    let paths: [String]
    let onOpen: (String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("最近访问")
                .font(.title2.bold())
                .padding(.horizontal, 16)
                .padding(.top, 20)

            if paths.isEmpty {
                emptyState
            } else {
                pathList
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color(UIColor.systemGroupedBackground))
    }

    private var pathList: some View {
        ScrollView {
            VStack(spacing: 8) {
                ForEach(paths, id: \.self) { path in
                    Button(action: { onOpen(path) }) {
                        HStack(spacing: 12) {
                            Image(systemName: "clock")
                                .foregroundColor(.secondary)
                                .frame(width: 24)
                            Text(path)
                                .font(.body)
                                .lineLimit(1)
                                .foregroundColor(.primary)
                            Spacer(minLength: 8)
                            Image(systemName: "chevron.right")
                                .font(.footnote.weight(.semibold))
                                .foregroundColor(.secondary)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color(UIColor.secondarySystemGroupedBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("打开 \(path)")
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 16)
        }
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Spacer()
            Image(systemName: "globe")
                .font(.system(size: 44))
                .foregroundColor(.secondary)
            Text("还没有最近访问")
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
}

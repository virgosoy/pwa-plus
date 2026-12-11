import ShellCore
import SwiftUI

/// The 「存储与清理」 sheet: website data usage per source, the shell's own
/// recent-visit list, and the cleanup actions wired up by ticket 04.
struct StorageSheet: View {
    @ObservedObject var recentVisits: RecentVisitsModel

    @StateObject private var model: StorageSheetModel
    @State private var confirmingClearRecentVisits = false
    @Environment(\.dismiss) private var dismiss

    init(recentVisits: RecentVisitsModel) {
        self.recentVisits = recentVisits
        _model = StateObject(wrappedValue: StorageSheetModel())
    }

    var body: some View {
        NavigationStack {
            List {
                websiteDataSection
                shellDataSection
                cleanupSection
            }
            .listStyle(.insetGrouped)
            .navigationTitle("存储与清理")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbarContent }
            .task { await model.measure() }
            .confirmationDialog(
                "清空最近访问？",
                isPresented: $confirmingClearRecentVisits,
                titleVisibility: .visible
            ) {
                Button("清空最近访问", role: .destructive) {
                    recentVisits.removeAll()
                }
                Button("取消", role: .cancel) {}
            } message: {
                Text("只清空壳保存的最近访问列表，不影响网站数据或登录状态。")
            }
        }
    }

    // MARK: - Website data

    private var websiteDataSection: some View {
        Section {
            if model.allSourcesUnavailable {
                Text("无法统计")
                    .foregroundColor(.secondary)
            } else {
                websiteDataTable
            }
        } header: {
            Text("网站数据")
        } footer: {
            Text(footnote)
        }
    }

    /// The category rows. With one enabled source (public build) this is one
    /// column; with two (SPI build) the sources sit side by side. A failed
    /// source shows 「不可用」 in its own column and does not borrow numbers.
    private var websiteDataTable: some View {
        Grid(alignment: .trailing, horizontalSpacing: 16, verticalSpacing: 8) {
            GridRow {
                Text("")
                    .gridColumnAlignment(.leading)
                ForEach(model.sources, id: \.self) { source in
                    sourceHeader(source)
                }
            }

            Divider()
                .gridCellColumns(model.sources.count + 1)

            ForEach(StorageCategory.allCases, id: \.self) { category in
                GridRow {
                    Text(category.title)
                        .gridColumnAlignment(.leading)
                    ForEach(model.sources, id: \.self) { source in
                        categoryCell(for: source, category: category)
                    }
                }
            }

            Divider()
                .gridCellColumns(model.sources.count + 1)

            GridRow {
                Text("合计")
                    .fontWeight(.semibold)
                    .gridColumnAlignment(.leading)
                ForEach(model.sources, id: \.self) { source in
                    totalCell(for: source)
                }
            }
        }
        .font(.subheadline)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func sourceHeader(_ source: StorageSource) -> some View {
        HStack(spacing: 4) {
            Text(source.title)
                .fontWeight(.semibold)
            if model.state(for: source) == .measuring {
                ProgressView()
                    .controlSize(.mini)
            }
        }
    }

    @ViewBuilder
    private func categoryCell(
        for source: StorageSource,
        category: StorageCategory
    ) -> some View {
        valueCell(for: source, bytes: { $0.bytes(for: category) })
    }

    @ViewBuilder
    private func totalCell(for source: StorageSource) -> some View {
        valueCell(for: source, bytes: \.totalBytes, emphasized: true)
    }

    @ViewBuilder
    private func valueCell(
        for source: StorageSource,
        bytes: (StorageUsage) -> Int64,
        emphasized: Bool = false
    ) -> some View {
        switch model.state(for: source) {
        case .measuring:
            valueText("—", secondary: true, emphasized: emphasized)
        case .usage(let usage):
            valueText(
                StorageBytesFormatter.format(bytes(usage)),
                secondary: false,
                emphasized: emphasized
            )
        case .unavailable:
            valueText("不可用", secondary: true, emphasized: emphasized)
        }
    }

    private func valueText(
        _ text: String,
        secondary: Bool,
        emphasized: Bool
    ) -> some View {
        Text(text)
            .fontWeight(emphasized ? .semibold : .regular)
            .monospacedDigit()
            .foregroundColor(secondary ? .secondary : .primary)
    }

    /// The column names are the measurement methods; the footnote explains
    /// where each number comes from.
    private var footnote: String {
        if model.sources.contains(.webKit) {
            return "WebKit：WebKit 网站数据接口。目录扫描：累加 Library/WebKit/WebsiteData 与 Library/Caches/WebKit 下的文件大小。两者都是读取时的快照；口径不同，数值可能不同。『其他』包含 Cookie 等未单列的数据。"
        } else {
            return "目录扫描：累加 Library/WebKit/WebsiteData 与 Library/Caches/WebKit 下的文件大小。数字为读取时的快照。『其他』包含 Cookie 等未单列的数据。"
        }
    }

    // MARK: - Shell data

    private var shellDataSection: some View {
        Section {
            HStack {
                Text("最近访问")
                Spacer()
                Text("\(recentVisits.paths.count) 条")
                    .foregroundColor(.secondary)
            }
            .accessibilityElement(children: .combine)
            Button("清空最近访问", role: .destructive) {
                confirmingClearRecentVisits = true
            }
            .disabled(recentVisits.paths.isEmpty)
        } header: {
            Text("壳自身数据")
        } footer: {
            Text("最近访问保存在壳自己的 UserDefaults 里，不属于网站数据。")
        }
    }

    // MARK: - Cleanup

    private var cleanupSection: some View {
        Section {
            // Ticket 04 wires these up; until then they stay disabled
            // placeholders that make the two tiers visible.
            Button("清除缓存（保留登录）") {}
                .disabled(true)
            Button("清除全部网站数据", role: .destructive) {}
                .disabled(true)
        } header: {
            Text("清理")
        } footer: {
            Text("清理功能将在后续接入，按钮暂不可用。")
        }
    }

    // MARK: - Toolbar

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .navigationBarTrailing) {
            Button {
                Task { await model.measure() }
            } label: {
                Label("重新统计", systemImage: "arrow.clockwise")
                    .labelStyle(.titleAndIcon)
            }
            .disabled(model.isMeasuring)
        }
        ToolbarItem(placement: .navigationBarTrailing) {
            Button("完成") {
                dismiss()
            }
            .fontWeight(.semibold)
        }
    }
}

private extension StorageSource {
    var title: String {
        switch self {
        case .webKit: return "WebKit"
        case .directoryScan: return "目录扫描"
        }
    }
}

private extension StorageCategory {
    var title: String {
        switch self {
        case .httpCache: return "HTTP 缓存"
        case .offlineData: return "离线数据"
        case .localData: return "本地数据"
        case .other: return "其他"
        }
    }
}

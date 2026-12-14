import ShellCore
import SwiftUI

/// The 「存储与清理」 sheet: website data usage per source, the shell's own
/// recent-visit list, and the two website-data cleanup tiers.
struct StorageSheet: View {
    @ObservedObject var recentVisits: RecentVisitsModel
    /// Owns the page the reload button acts on and reports whether a web
    /// view is attached.
    @ObservedObject var webController: ShellWebController

    @StateObject private var model: StorageSheetModel
    @State private var confirmingClearRecentVisits = false
    @State private var confirmingClearCache = false
    @State private var confirmingClearAll = false
    @Environment(\.dismiss) private var dismiss

    init(
        recentVisits: RecentVisitsModel,
        webController: ShellWebController
    ) {
        self.recentVisits = recentVisits
        self.webController = webController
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
            .confirmationDialog(
                "清除缓存？",
                isPresented: $confirmingClearCache,
                titleVisibility: .visible
            ) {
                Button("清除缓存", role: .destructive) {
                    Task { await model.clean(.cacheOnly) }
                }
                Button("取消", role: .cancel) {}
            } message: {
                Text("清除 HTTP 缓存、内存缓存、离线数据和 Service Worker 注册。Cookie、localStorage、IndexedDB 等登录数据保留。Service Worker 会注销，下次联网打开子应用时自动重新注册。此操作不可撤销。")
            }
            .confirmationDialog(
                "清除全部网站数据？",
                isPresented: $confirmingClearAll,
                titleVisibility: .visible
            ) {
                Button("清除全部网站数据", role: .destructive) {
                    Task { await model.clean(.all) }
                }
                Button("取消", role: .cancel) {}
            } message: {
                Text("删除所有子应用的 Cookie、localStorage、IndexedDB、缓存与离线数据。所有子应用将退出登录，未同步的本地数据会丢失。最近访问列表保留。此操作不可撤销。")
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
            NavigationLink {
                StorageMethodologyView(sources: model.sources)
            } label: {
                Label("口径说明", systemImage: "info.circle")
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
            Button("清除缓存（保留登录）") {
                confirmingClearCache = true
            }
            .disabled(model.isCleaning)

            Button("清除全部网站数据", role: .destructive) {
                confirmingClearAll = true
            }
            .disabled(model.isCleaning)

            if model.isCleaning {
                HStack(spacing: 8) {
                    ProgressView()
                    Text("正在清理…")
                        .foregroundColor(.secondary)
                }
                .accessibilityElement(children: .combine)
            }

            if model.didFinishCleanup {
                Label("已完成", systemImage: "checkmark.circle.fill")
                    .foregroundColor(.green)
                Button("重新加载当前页") {
                    webController.reload()
                }
                .disabled(!webController.canReload)
            }
        } header: {
            Text("清理")
        } footer: {
            Text("清除缓存保留登录状态；清除全部会退出所有子应用的登录。最近访问列表不受影响。")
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
            .disabled(model.isMeasuring || model.isCleaning)
        }
        ToolbarItem(placement: .navigationBarTrailing) {
            Button("完成") {
                dismiss()
            }
            .fontWeight(.semibold)
        }
    }
}

extension StorageSource {
    var title: String {
        switch self {
        case .webKit: return "WebKit"
        case .directoryScan: return "目录扫描"
        }
    }
}

extension StorageCategory {
    var title: String {
        switch self {
        case .httpCache: return "HTTP 缓存"
        case .offlineData: return "离线数据"
        case .localData: return "本地数据"
        case .other: return "其他"
        }
    }
}

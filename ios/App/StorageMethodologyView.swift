import ShellCore
import SwiftUI

/// Explains how each measurement source maps to the four categories and why
/// the two columns (SPI build) can report different numbers. Only the
/// sources enabled in this build are shown.
struct StorageMethodologyView: View {
    let sources: [StorageSource]

    var body: some View {
        List {
            sourceSection
            categorySection(
                category: .httpCache,
                webKit: "DiskCache",
                directory: "Caches/WebKit/NetworkCache"
            )
            categorySection(
                category: .offlineData,
                webKit: "FetchCache + ServiceWorkerRegistrations + OfflineWebApplicationCache",
                directory: "Caches/WebKit/CacheStorage + ServiceWorkers + OfflineWebApplicationCache",
                note: sources.contains(.webKit)
                    ? "WebKit 的离线数据不含 CacheStorage，所以通常比目录扫描小；差值主要来自 Service Worker 缓存资源。"
                    : nil
            )
            categorySection(
                category: .localData,
                webKit: "LocalStorage + IndexedDBDatabases + WebSQLDatabases + FileSystem",
                directory: "WebsiteData/LocalStorage + IndexedDB + WebSQL + FileSystem"
            )
            categorySection(
                category: .other,
                webKit: "合计减去以上三类；包含 Cookie、SessionStorage、MemoryCache、ResourceLoadStatistics 等未单列的数据。分类之和可能因统计口径或取整略高于合计，此时显示 0。",
                directory: "两个根目录下未归入以上分类目录的全部文件，含 Cookie、ResourceLoadStatistics、DeviceIdHashSalts 等。",
                note: sources.contains(.webKit)
                    ? "两边的『其他』包含内容不同，数值差异可能较大。"
                    : nil
            )
            totalSection
        }
        .listStyle(.insetGrouped)
        .navigationTitle("口径说明")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var sourceSection: some View {
        Section {
            if sources.contains(.webKit) {
                row(
                    title: "WebKit",
                    detail: "WebKit 网站数据接口返回的记录大小（各条记录求和）。"
                )
            }
            if sources.contains(.directoryScan) {
                row(
                    title: "目录扫描",
                    detail: "累加 Library/WebKit/WebsiteData 与 Library/Caches/WebKit 下的文件大小；不跟随符号链接。"
                )
            }
        } header: {
            Text("来源")
        } footer: {
            Text(sourceFooter)
        }
    }

    private var sourceFooter: String {
        if sources.contains(.webKit) {
            return "两者都是读取时的快照；口径不同，数值可能不同。清理或写入数据后重新统计会变化。"
        }
        return "本构建未启用 WebKit 测量，只显示目录扫描口径。数字是读取时的快照；清理或写入数据后重新统计会变化。"
    }

    private func categorySection(
        category: StorageCategory,
        webKit: String,
        directory: String,
        note: String? = nil
    ) -> some View {
        Section {
            ForEach(sources, id: \.self) { source in
                row(
                    title: source.title,
                    detail: source == .webKit ? webKit : directory
                )
            }
        } header: {
            Text(category.title)
        } footer: {
            if let note {
                Text(note)
            }
        }
    }

    private var totalSection: some View {
        Section {
            if sources.contains(.webKit) {
                row(
                    title: "WebKit",
                    detail: "totalSize：各条记录总大小之和。分类之和可能因统计口径或取整略高于合计；此时『其他』按 0 显示。"
                )
            }
            if sources.contains(.directoryScan) {
                row(
                    title: "目录扫描",
                    detail: "两个根目录下全部文件大小之和。"
                )
            }
        } header: {
            Text("合计")
        }
    }

    private func row(title: String, detail: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.subheadline)
                .fontWeight(.semibold)
            Text(detail)
                .font(.footnote)
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, 2)
    }
}

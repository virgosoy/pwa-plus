import Foundation

/// A compact byte count for the storage sheet. Every number is a snapshot
/// taken when measured, so no approximation marker is added.
enum StorageBytesFormatter {
    static func format(_ bytes: Int64) -> String {
        guard bytes > 0 else { return "0 KB" }
        let formatter = ByteCountFormatter()
        formatter.countStyle = .file
        formatter.allowsNonnumericFormatting = false
        return formatter.string(fromByteCount: bytes)
    }
}

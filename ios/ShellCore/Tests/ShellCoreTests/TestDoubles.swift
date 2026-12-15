import Foundation
@testable import ShellCore

final class InMemoryAppSettingsStorage: AppSettingsStorage {
    private(set) var saved: AppSettingsValues?

    init(_ saved: AppSettingsValues? = nil) {
        self.saved = saved
    }

    func read() -> AppSettingsValues? { saved }

    func write(_ values: AppSettingsValues) { saved = values }
}

final class InMemorySessionStorage: SessionStorage {
    private(set) var saved: SessionSnapshot?

    init(_ saved: SessionSnapshot? = nil) {
        self.saved = saved
    }

    func read() -> SessionSnapshot? { saved }

    func write(_ snapshot: SessionSnapshot) { saved = snapshot }
}

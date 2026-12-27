import AppCore

@MainActor
enum LauncherSettings {
    private static let key = "launcher"

    static func value(_ field: String, in modules: ModuleManager?) -> JSONValue? {
        values(modules)[field]
    }

    static func setValue(_ value: JSONValue, for field: String, in modules: ModuleManager?) throws {
        try setValues([field: value], in: modules)
    }

    static func setValues(_ changes: [String: JSONValue], in modules: ModuleManager?) throws {
        let merged = values(modules).merging(changes) { _, new in new }
        try modules?.setValue(merged, for: key)
    }

    private static func values(_ modules: ModuleManager?) -> [String: JSONValue] {
        (try? modules?.value([String: JSONValue].self, for: key)) ?? [:]
    }
}

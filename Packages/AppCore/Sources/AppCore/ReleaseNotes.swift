public import Foundation

public enum ReleaseNotes {
    private static let bulletMarks: Set<String> = ["* ", "- "]
    private static let markLength = 2

    public static func bullets(fromMarkdown markdown: String) -> [String] {
        markdown.split(whereSeparator: \.isNewline).compactMap { raw in
            let line = raw.trimmingCharacters(in: .whitespaces)
            guard bulletMarks.contains(String(line.prefix(markLength))) else { return nil }
            let text = clean(String(line.dropFirst(markLength)))
            return text.isEmpty ? nil : text
        }
    }

    public static func summary(
        size: UInt64, released: Date?, now: Date, calendar: Calendar
    ) -> String {
        let locale = calendar.locale ?? .current
        var parts: [String] = []
        if size > 0 {
            parts.append(
                Int64(clamping: size).formatted(.byteCount(style: .file).locale(locale)))
        }
        if let released {
            let days = calendar.dateComponents(
                [.day], from: calendar.startOfDay(for: released), to: calendar.startOfDay(for: now)
            ).day
            let formatter = RelativeDateTimeFormatter()
            formatter.dateTimeStyle = .named
            formatter.calendar = calendar
            formatter.locale = locale
            let ago = formatter.localizedString(from: DateComponents(day: -max(0, days ?? 0)))
            parts.append("released \(ago)")
        }
        return parts.joined(separator: " · ")
    }

    private static func clean(_ subject: String) -> String {
        var text = subject
        text.replace(/^\*\*[^*]+:\*\*\s*/, with: "")
        text.replace(/,?\s*closes\s+\[[^\]]*\]\([^)]*\)(,\s*\[[^\]]*\]\([^)]*\))*/, with: "")
        text.replace(/\s*\(\[[^\]]*\]\([^)]*\)\)/, with: "")
        text.replace(/\[([^\]]*)\]\([^)]*\)/) { $0.output.1 }
        text.replace("`", with: "")
        text = text.trimmingCharacters(in: .whitespaces)
        return text.prefix(1).uppercased() + text.dropFirst()
    }
}

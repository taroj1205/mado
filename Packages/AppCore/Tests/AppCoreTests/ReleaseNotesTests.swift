import Foundation
import Testing

@testable import AppCore

@Suite struct ReleaseNotesTests {
    private static let day: TimeInterval = 86_400
    private static let size: UInt64 = 37_415_360

    private let calendar: Calendar
    private let now: Date

    init() throws {
        var auckland = Calendar(identifier: .gregorian)
        auckland.timeZone = try #require(TimeZone(identifier: "Pacific/Auckland"))
        auckland.locale = Locale(identifier: "en_NZ")
        calendar = auckland
        now = auckland.startOfDay(for: Date(timeIntervalSince1970: 1_790_000_000)) + Self.day / 2
    }

    @Test func bulletsKeepOnlyTheSubjects() {
        let markdown = """
            ## 0.2.0 (2026-12-08)


            ### Features

            * **updates:** check for and install updates from the menu bar \
            ([#491](https://x/i/491)) ([d8ec658](https://x/c/d8ec658)), \
            closes [#110](https://x/i/110)


            ### Bug Fixes

            * **lyrics:** fill each word up to its real letters, not guessed widths \
            ([#486](https://x/i/486)) ([5cc1801](https://x/c/5cc1801))
            - cancel a staged update before `install.sh` replaces Mado, \
            closes [#1](https://x/1), [#2](https://x/2)
            *
            """
        #expect(
            ReleaseNotes.bullets(fromMarkdown: markdown) == [
                "Check for and install updates from the menu bar",
                "Fill each word up to its real letters, not guessed widths",
                "Cancel a staged update before install.sh replaces Mado",
            ])
    }

    @Test func notesWithoutBulletsHaveNone() {
        #expect(ReleaseNotes.bullets(fromMarkdown: "## 0.2.0\n\nJust a heading.").isEmpty)
    }

    @Test func summaryNamesTheSizeAndTheDay() {
        let today = ReleaseNotes.summary(
            size: Self.size, released: now - Self.day / 4, now: now, calendar: calendar)
        #expect(today == "37.4 MB · released today")
        let yesterday = ReleaseNotes.summary(
            size: 0, released: now - Self.day, now: now, calendar: calendar)
        #expect(yesterday == "released yesterday")
        let older = ReleaseNotes.summary(
            size: 0, released: now - 3 * Self.day, now: now, calendar: calendar)
        #expect(older == "released 3 days ago")
        #expect(ReleaseNotes.summary(size: 0, released: nil, now: now, calendar: calendar).isEmpty)
    }
}

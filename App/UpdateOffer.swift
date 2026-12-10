import AppCore
import Foundation
import Sparkle

struct UpdateOffer {
    let version: String
    let summary: String
    let notes: [String]
    let infoURL: URL?

    init(_ item: SUAppcastItem) {
        version = item.displayVersionString
        summary = ReleaseNotes.summary(
            size: item.contentLength, released: item.date, now: .now, calendar: .current)
        notes = ReleaseNotes.bullets(fromMarkdown: item.itemDescription ?? "")
        infoURL = item.isInformationOnlyUpdate ? item.infoURL : nil
    }
}

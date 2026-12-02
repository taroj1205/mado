import Foundation
import Testing

@testable import AppCore

@MainActor
@Suite struct LyricsSessionTests {
    private final class Server: @unchecked Sendable {
        var status = 200
        var asked = 0

        func answer(_ url: URL) -> LyricsLookup.Reply {
            asked += 1
            let body = """
                {"duration":200,"instrumental":false,"plainLyrics":"A\\nB",
                "syncedLyrics":"[00:10.00] A\\n[00:20.00] B"}
                """
            return .init(
                data: Data((url.path == "/api/search" ? "[\(body)]" : body).utf8), status: status)
        }
    }

    private let server = Server()
    private let session: LyricsSession
    private let song = MusicPlayer.Track(
        id: "A1", title: "Low Tide", artist: "Harbour Lights", isPlaying: true, album: "Salt",
        duration: 200)

    init() {
        session = LyricsSession(lookup: LyricsLookup { [server] url in server.answer(url) })
    }

    private func settle() async {
        await session.pending?.value
    }

    @Test func aPlayingSongLoadsThenFollowsItsPosition() async throws {
        var changes = 0
        session.onChange = { changes += 1 }
        session.update(song, position: 12, enabled: true, at: 100)
        #expect(session.state == .loading)
        await settle()
        let lyrics = try #require(session.lyrics)
        #expect(lyrics.isSynced)
        #expect(changes == 2)
        #expect(session.moment(at: 100)?.index == 0)
        #expect(session.moment(at: 108)?.index == 1)
        #expect(session.start(ofLine: 1) == 20)
        #expect(session.start(ofLine: 5) == nil)
    }

    @Test func aLineShowsJustBeforeItsTimestamp() async {
        session.update(song, position: 9.5, enabled: true, at: 100)
        await settle()
        #expect(session.moment(at: 100)?.index == nil)
        #expect(session.moment(at: 100.25)?.index == 0)
    }

    @Test func wordTimedLyricsFollowThePlaybackTimeWithoutALead() async throws {
        let sung = Lyrics(
            sung: [
                .init(
                    time: 10, text: "Low tide",
                    words: [
                        .init(text: "Low ", time: 10, duration: 0.5),
                        .init(text: "tide", time: 11, duration: 1),
                    ]),
                .init(time: 20, text: "B", words: [.init(text: "B", time: 20, duration: 1)]),
            ], source: .kuGou)
        let timed = LyricsSession(
            lookup: LyricsLookup(load: server.answer, wordTimed: [{ _ in sung }]))
        timed.update(song, position: 9.5, enabled: true, at: 100)
        await timed.pending?.value
        #expect(timed.lyrics == sung)
        #expect(timed.moment(at: 100)?.index == nil)
        #expect(timed.moment(at: 100.75) == sung.moment(at: 10.25, duration: 200))
        let wait = try #require(timed.untilNextLine(at: 100))
        #expect(wait == 0.5)
    }

    @Test func theWaitForTheNextLineCountsFromWhereLinesShow() async throws {
        session.update(song, position: 12, enabled: true, at: 100)
        await settle()
        let wait = try #require(session.untilNextLine(at: 101))
        #expect(abs(wait - 6.7) < 0.001)
        #expect(session.untilNextLine(at: 108) == nil)
        session.moved(to: 19.69, isPlaying: false, at: 110)
        #expect(session.untilNextLine(at: 111) == nil)
    }

    @Test func seekingMovesTheClock() async {
        session.update(song, position: 12, enabled: true, at: 100)
        await settle()
        session.moved(to: 25, isPlaying: true, at: 200)
        #expect(session.moment(at: 201)?.index == 1)
    }

    @Test func theSameSongIsLookedUpOnce() async {
        session.update(song, position: 1, enabled: true, at: 100)
        await settle()
        let asked = server.asked
        session.update(song, position: 3, enabled: true, at: 102)
        #expect(server.asked == asked)
        #expect(session.pending == nil)
    }

    @Test func turningItOffOrStoppingTheMusicClearsTheLyrics() async {
        session.update(song, position: 1, enabled: true, at: 100)
        await settle()
        session.update(song, position: 1, enabled: false, at: 102)
        #expect(session.state == .off && session.lyrics == nil)
        session.update(nil, position: nil, enabled: true, at: 104)
        #expect(session.state == .idle)
        session.update(song, position: 1, enabled: true, at: 106)
        await settle()
        #expect(session.lyrics != nil)
    }

    @Test func aNewSongWithoutAPositionCountsFromTheTopNotFromTheOldSong() {
        session.update(song, position: 90, enabled: true, at: 100)
        let next = MusicPlayer.Track(
            id: "B2", title: "Night Drive", artist: "Neon", isPlaying: true)
        session.update(next, position: nil, enabled: true, at: 101)
        #expect(session.position(at: 105) == 4)
        session.update(next, position: 4, enabled: true, at: 106)
        #expect(session.position(at: 107) == 5)
    }

    @Test func pausingWithoutAFreshPositionStopsTheClockWhereItWas() {
        session.update(song, position: 10, enabled: true, at: 100)
        let paused = MusicPlayer.Track(
            id: "A1", title: "Low Tide", artist: "Harbour Lights", isPlaying: false, album: "Salt",
            duration: 200)
        session.update(paused, position: nil, enabled: true, at: 105)
        #expect(session.position(at: 120) == 15)
        session.update(song, position: nil, enabled: true, at: 120)
        #expect(session.position(at: 124) == 19)
    }

    @Test func aFailedLookupIsRetriedAfterAMinuteNotBefore() async {
        server.status = 500
        session.update(song, position: 1, enabled: true, at: 100)
        await settle()
        #expect(session.state == .failed)
        let asked = server.asked
        session.update(song, position: 3, enabled: true, at: 130)
        #expect(session.state == .failed && server.asked == asked)
        server.status = 200
        session.update(song, position: 63, enabled: true, at: 161)
        #expect(session.state == .loading)
        await settle()
        #expect(session.lyrics != nil)
    }

    @Test func aNewSongReplacesTheOldLookup() async {
        session.update(song, position: 1, enabled: true, at: 100)
        let next = MusicPlayer.Track(
            id: "B2", title: "Night Drive", artist: "Neon", isPlaying: true)
        session.update(next, position: 0, enabled: true, at: 101)
        await settle()
        #expect(server.asked <= 4)
        #expect(session.lyrics != nil)
    }
}

import Foundation
import Testing
@testable import PashtoCore

struct ClipPlaybackTests {
    @Test func playAThenBLeavesOnlyBPlaying() {
        var playback = ClipPlayback<String, Int>()
        playback.begin("a", player: 1)
        #expect(playback.isPlaying("a"))
        playback.begin("b", player: 2)
        #expect(playback.clip == "b")
        #expect(playback.isPlaying("b"))
        #expect(!playback.isPlaying("a"))
    }

    @Test func finishStopAndFailedLoadLeaveNothingPlaying() {
        var finished = ClipPlayback<String, Int>()
        finished.begin("a", player: 1)
        finished.finish(player: 1)
        #expect(finished.clip == nil)
        #expect(!finished.isPlaying("a"))

        var stopped = ClipPlayback<String, Int>()
        stopped.begin("a", player: 1)
        stopped.stop()
        #expect(stopped.clip == nil)

        var failed = ClipPlayback<String, Int>()
        failed.begin("a", player: 1)
        failed.fail()
        #expect(failed.clip == nil)

        var idle = ClipPlayback<String, Int>()
        idle.finish(player: 1)
        idle.stop()
        idle.fail()
        #expect(idle.clip == nil)
    }

    @Test func aStaleFinishFromADoesNotClearB() {
        var playback = ClipPlayback<String, Int>()
        playback.begin("a", player: 1)
        playback.begin("b", player: 2)
        playback.finish(player: 1)
        #expect(playback.clip == "b")
        #expect(playback.isPlaying("b"))
        playback.finish(player: 2)
        #expect(playback.clip == nil)
    }

    /// A second tap plays the same clip from the start on a new player.
    /// The first player's finish must not clear that replay.
    @Test func replayingTheSameClipIgnoresTheOlderPlayer() {
        var playback = ClipPlayback<String, Int>()
        playback.begin("a", player: 1)
        playback.begin("a", player: 2)
        playback.finish(player: 1)
        #expect(playback.clip == "a")
        #expect(playback.isPlaying("a"))
        playback.finish(player: 2)
        #expect(playback.clip == nil)
    }

    @Test func theAppPlayerPublishesThatStateAndTheButtonIsShared() throws {
        let root = repositoryRoot()
        let study = try String(
            contentsOf: root.appendingPathComponent("PashtoApp/Quiz/StudyCardScreen.swift"),
            encoding: .utf8
        )
        let saved = try String(
            contentsOf: root.appendingPathComponent("PashtoApp/Screens/SavedScreen.swift"),
            encoding: .utf8
        )
        let home = try String(
            contentsOf: root.appendingPathComponent("PashtoApp/ContentView.swift"),
            encoding: .utf8
        )
        let rootView = try String(
            contentsOf: root.appendingPathComponent("PashtoApp/Launch/RootView.swift"),
            encoding: .utf8
        )
        let launch = try String(
            contentsOf: root.appendingPathComponent("PashtoApp/PashtoApp.swift"),
            encoding: .utf8
        )

        #expect(study.contains("playback = ClipPlayback<URL, ObjectIdentifier>()"))
        #expect(study.contains("playback.begin"))
        #expect(study.contains("playback.finish(player:"))
        #expect(study.contains("playback.stop()"))
        #expect(study.contains("playback.fail()"))
        #expect(study.contains("struct PronunciationPlayButton"))
        #expect(study.contains("speaker.wave.2.fill"))
        #expect(study.contains("symbolEffect(.variableColor.iterative"))
        #expect(study.contains("accessibilityReduceMotion"))
        #expect(study.contains("ModuleCopy.play"))
        #expect(study.contains("@ScaledMetric(relativeTo: .body) private var iconPointSize: CGFloat = 15"))
        #expect(study.contains("@ScaledMetric(relativeTo: .body) private var circleSide: CGFloat = 30"))
        #expect(study.contains("max(circleSide, 44)"))
        #expect(study.contains("opacity(0.16)"))
        #expect(study.contains("ScreenshotAudioLaunch.playingItemID"))

        let learn = try section("struct LearnListScreen", until: "struct StudyPrimaryButtonStyle", in: study)
        #expect(learn.contains("PronunciationPlayButton("))
        #expect(learn.contains("clipPlayer.play"))
        let cards = try section("struct StudyCardScreen", until: "final class GreetingsClipPlayer", in: study)
        #expect(cards.contains("Capsule(style: .continuous)"))
        #expect(!cards.contains("PronunciationPlayButton"))

        #expect(saved.contains("PronunciationPlayButton("))
        #expect(saved.contains("GreetingsClipPlayer()"))
        #expect(saved.contains("clipPlayer.stop()"))
        #expect(saved.contains("ScreenshotAudioLaunch.savedIDs"))
        #expect(saved.contains("GreetingsAudio.url"))

        let daily = try section("private struct DailyWordCard", until: "private struct DailyWordSpin", in: home)
        #expect(daily.contains("PronunciationPlayButton("))
        #expect(daily.contains("clipPlayer.play"))
        #expect(daily.contains("clipPlayer.stop()"))
        #expect(daily.contains("GreetingsPlaybackRate.rate"))
        #expect(rootView.contains("ScreenshotAudioLaunch.dailyWord"))
        #expect(daily.contains("ApprovedCopy.showMeaning"))
        let celebration = try section("struct CategoryCelebrationScreen", until: "\n#Preview", in: home)
        #expect(!celebration.contains("PronunciationPlayButton"))
        #expect(celebration.contains("Capsule(style: .continuous)"))

        let hook = try section("enum ScreenshotAudioLaunch", until: "enum UITestLaunch", in: launch)
        #expect(hook.contains("#if DEBUG"))
        #expect(hook.contains("-PashtoScreenshotPlayingItem"))
        #expect(hook.contains("#else"))
        #expect(hook.contains("return nil"))
    }

    private func section(_ start: String, until end: String, in source: String) throws -> String {
        let lower = try #require(source.range(of: start))
        let upper = try #require(source.range(of: end, range: lower.upperBound..<source.endIndex))
        return String(source[lower.lowerBound..<upper.lowerBound])
    }

    private func repositoryRoot() -> URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
    }
}

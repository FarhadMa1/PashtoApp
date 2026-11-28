import Foundation
import Testing
@testable import PashtoCore

struct HomeCardFillTests {
    @Test func approvedFamiliesMatchTheDirectionBStops() {
        let expected: [String: (String, String, String, String)] = [
            "sky": ("236782", "0B5674", "0E364A", "0C2230"),
            "olive": ("526F34", "3F5F1E", "283F18", "192A11"),
            "magenta": ("92309A", "86198F", "4C1852", "2C1330"),
            "orange": ("A44E28", "9A3A10", "552711", "30190F"),
            "jade": ("337453", "1C6440", "153F28", "0F2719"),
        ]
        for (name, stops) in expected {
            let family = HomeCardFill.family(named: name)
            let light = HomeCardFill.lightStops(family)
            let dark = HomeCardFill.darkStops(family)
            #expect(hex(light.top) == stops.0)
            #expect(hex(light.bottom) == stops.1)
            #expect(hex(dark.top) == stops.2)
            #expect(hex(dark.bottom) == stops.3)
            #expect(light.bottom == family.hueL)
            #expect(dark.top != family.hueD)
            #expect(dark.bottom != family.hueD)
            #expect(light.top != dark.top)
            #expect(light.bottom != dark.bottom)
            #expect(QuizResultPalette.contrastRatio(foreground: 0xFFFFFF, background: light.top) >= 4.5)
            #expect(QuizResultPalette.contrastRatio(foreground: 0xFFFFFF, background: light.bottom) >= 4.5)
            #expect(QuizResultPalette.contrastRatio(foreground: 0xFFFFFF, background: dark.top) >= 4.5)
            #expect(QuizResultPalette.contrastRatio(foreground: 0xFFFFFF, background: dark.bottom) >= 4.5)
            let counterTop = HomeCardFill.composite(
                foreground: 0xFFFFFF,
                over: light.top,
                opacity: HomeCardFill.Metrics.counterOpacity
            )
            let counterBottom = HomeCardFill.composite(
                foreground: 0xFFFFFF,
                over: dark.bottom,
                opacity: HomeCardFill.Metrics.counterOpacity
            )
            #expect(QuizResultPalette.contrastRatio(foreground: counterTop, background: light.top) >= 4.5)
            #expect(QuizResultPalette.contrastRatio(foreground: counterBottom, background: dark.bottom) >= 4.5)
            let track = HomeCardFill.composite(
                foreground: 0xFFFFFF,
                over: dark.bottom,
                opacity: HomeCardFill.Metrics.trackDarkOpacity
            )
            let ratio = QuizResultPalette.contrastRatio(foreground: track, background: dark.bottom)
            #expect(ratio >= HomeCardFill.Metrics.trackContrast)
        }
    }

    @Test func publishedCounterColoursAndRatios() {
        let rows: [(String, UInt32, UInt32, Double)] = [
            ("sky L 0/n top", 0xEDF3F5, 0x236782, 5.62),
            ("sky L 0/n bot", 0xEBF1F4, 0x0B5674, 7.09),
            ("olive L 0/n top", 0xF1F3EF, 0x526F34, 5.11),
            ("jade L 0/n top", 0xEFF4F1, 0x337453, 5.02),
            ("jade D title bot", 0xFFFFFF, 0x0F2719, 15.85),
            ("orange L title top", 0xFFFFFF, 0xA44E28, 5.68),
        ]
        var lowest = 99.0
        for row in rows {
            let ratio = QuizResultPalette.contrastRatio(foreground: row.1, background: row.2)
            #expect(abs(ratio - row.3) < 0.02, "\(row.0) measured \(ratio)")
            lowest = min(lowest, ratio)
        }
        let jade = HomeCardFill.composite(foreground: 0xFFFFFF, over: 0x337453, opacity: 0.92)
        #expect(jade == 0xEFF4F1)
        #expect(lowest <= 5.03)
        #expect(lowest >= 5.01)
    }

    @Test func darkStopsAreDarkerThanLightAndHueDarkIsNotAFill() {
        for family in HomeCardFill.families {
            let light = HomeCardFill.lightStops(family)
            let dark = HomeCardFill.darkStops(family)
            let lightBottom = QuizResultPalette.contrastRatio(foreground: 0xFFFFFF, background: light.bottom)
            let darkBottom = QuizResultPalette.contrastRatio(foreground: 0xFFFFFF, background: dark.bottom)
            #expect(darkBottom > lightBottom)
            #expect(dark.top != light.top)
            #expect(dark.bottom != light.bottom)
            #expect(dark.top != family.hueD)
            #expect(dark.bottom != family.hueD)
            #expect(light.top != family.hueD)
            #expect(light.bottom != family.hueD)
            let trackTop = HomeCardFill.composite(
                foreground: 0xFFFFFF,
                over: dark.top,
                opacity: HomeCardFill.Metrics.trackDarkOpacity
            )
            let ratio = QuizResultPalette.contrastRatio(foreground: trackTop, background: dark.top)
            if ["sky", "olive", "magenta", "orange", "jade"].contains(family.name) {
                #expect(ratio >= HomeCardFill.Metrics.trackContrast)
            }
        }
    }

    @Test func paletteIngredientsMatchTheMenuCards() throws {
        let source = try String(
            contentsOf: repositoryRoot().appendingPathComponent("PashtoApp/Design/LapisStyle.swift"),
            encoding: .utf8
        )
        for family in HomeCardFill.families {
            let marker = "static let \(family.name) = MenuCard("
            let start = try #require(source.range(of: marker))
            let rest = source[start.upperBound...]
            let end = rest.range(of: "static let ")?.lowerBound ?? rest.endIndex
            let block = String(rest[..<end])
            #expect(block.contains(hex(family.fillD)))
            #expect(block.contains(hex(family.hueL)))
            #expect(block.contains(hex(family.hueD)))
        }
    }

    @Test func speechUsesTheStoredTitleAndTheQuizCount() {
        #expect(HomeCardFill.speech(title: "Numbers & Counting", completed: 0, total: 6) == "Numbers & Counting, 0 of 6 quizzes completed")
        #expect(HomeCardFill.speech(title: "Numbers & Counting", completed: 2, total: 6) == "Numbers & Counting, 2 of 6 quizzes completed")
        #expect(HomeCardFill.counter(completed: 0, total: 6) == "0/6")
        #expect(HomeCardFill.counter(completed: 2, total: 6) == "2/6")
        #expect(HomeCardFill.fraction(completed: 0, total: 6) == 0)
        #expect(HomeCardFill.fraction(completed: 2, total: 6) == 2.0 / 6.0)
        #expect(HomeCardFill.fraction(completed: 6, total: 6) == 1)
        #expect(HomeCardFill.fraction(completed: 0, total: 0) == 0)
        #expect(HomeCardFill.speech(title: "Work & Education", completed: -1, total: -4) == "Work & Education, 0 of 0 quizzes completed")
        let spoken = HomeCardFill.speech(title: "Greetings & Goodbyes", completed: 0, total: 5)
        for marker in ["æ", "ø", "å", "Æ", "Ø", "Å"] {
            #expect(!spoken.contains(marker))
        }
    }

    @Test func gradientRunsDownAndSlightlyRight() {
        let down = HomeCardFill.gradientLine(degrees: 180, width: 200, height: 80)
        #expect(abs(down.startX - 0.5) < 0.001)
        #expect(abs(down.endX - 0.5) < 0.001)
        #expect(abs(down.startY) < 0.001)
        #expect(abs(down.endY - 1) < 0.001)
        let diagonal = HomeCardFill.gradientLine(degrees: HomeCardFill.gradientDegrees, width: 360, height: 72)
        #expect(diagonal.endY > diagonal.startY)
        #expect(diagonal.endX > diagonal.startX)
        #expect(diagonal.startY <= 0.001)
        #expect(diagonal.endY >= 0.999)
    }

    private func hex(_ value: UInt32) -> String {
        String(format: "%06X", value)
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

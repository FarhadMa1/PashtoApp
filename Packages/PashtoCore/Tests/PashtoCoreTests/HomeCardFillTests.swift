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
        }
    }

    /// Title and the solid-white counter share one colour, so one ratio covers both.
    /// Every family, both stops, light and dark.
    @Test func titleAndCounterClearContrastOnEveryFamily() {
        var lowest = 99.0
        var lowestPlace = ""
        for family in HomeCardFill.families {
            let light = HomeCardFill.lightStops(family)
            let dark = HomeCardFill.darkStops(family)
            let formulaTop = HomeCardFill.mix(base: family.hueL, toward: 0xFFFFFF, amount: 0.10)
            if family.name == "saffron" {
                #expect(light.top == HomeCardFill.saffronLightTop)
                #expect(light.bottom == 0x8A5A12)
                #expect(formulaTop == 0x966A2A)
                #expect(light.top != formulaTop)
            } else {
                #expect(light.top == formulaTop)
            }
            #expect(light.bottom == family.hueL)
            let edges = [
                ("light top", light.top),
                ("light bottom", light.bottom),
                ("dark top", dark.top),
                ("dark bottom", dark.bottom),
            ]
            for (edge, background) in edges {
                let ratio = QuizResultPalette.contrastRatio(foreground: 0xFFFFFF, background: background)
                #expect(ratio >= HomeCardFill.Metrics.textContrast, "\(family.name) \(edge) \(ratio)")
                if ratio < lowest {
                    lowest = ratio
                    lowestPlace = "\(family.name) \(edge)"
                }
            }
        }
        #expect(lowestPlace == "saffron light top")
        #expect(abs(lowest - 5.40) < 0.02, "lowest \(lowest) at \(lowestPlace)")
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

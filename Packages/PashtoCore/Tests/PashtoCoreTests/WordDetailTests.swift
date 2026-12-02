import Foundation
import Testing
@testable import PashtoCore

struct WordDetailTests {
    @Test func v1KeepsOnlySectionsThatHaveText() {
        let both = WordDetailContent(
            pronunciationNote: "  The t is soft and dental. ",
            usage: " Informal, to one person "
        )
        #expect(both.sections.map(\.title) == [WordDetailCopy.pronunciationGuide, WordDetailCopy.usage])
        #expect(both.pronunciationNote == "The t is soft and dental.")
        #expect(both.usage == "Informal, to one person")

        let note = WordDetailContent(pronunciationNote: "غ: gh, a voiced kh.", usage: " ")
        #expect(note.sections.map(\.title) == [WordDetailCopy.pronunciationGuide])
        #expect(note.usage == nil)

        let usage = WordDetailContent(
            pronunciationNote: nil,
            usage: "Polite or plural; use with elders and strangers"
        )
        #expect(usage.sections.map(\.title) == [WordDetailCopy.usage])
        #expect(usage.pronunciationNote == nil)

        let empty = WordDetailContent(pronunciationNote: "\n", usage: "")
        #expect(empty.sections.isEmpty)
        #expect(empty.pronunciationNote == nil)
        #expect(empty.usage == nil)

        let titles = Set(both.sections.map(\.title))
        #expect(!titles.contains("Example"))
        #expect(!titles.contains("Formal / informal"))
        #expect(!titles.contains("Dialect note"))
    }

    @Test func approvedDetailCopyIsEnglishSentenceCase() {
        let words = [
            WordDetailCopy.pronunciationGuide,
            WordDetailCopy.usage,
            WordDetailCopy.showDetails,
            WordDetailCopy.hideDetails,
            WordDetailCopy.expanded,
            WordDetailCopy.collapsed,
            SavedCopy.save,
            SavedCopy.saved,
            SavedCopy.notSaved,
        ]
        let markers = ["æ", "ø", "å", "Æ", "Ø", "Å", "Bekreftet"]
        for word in words {
            #expect(word.first?.isUppercase == true, "\(word)")
            #expect(word.first?.isLowercase == false, "\(word)")
            for marker in markers {
                #expect(!word.contains(marker), "\(word) contains \(marker)")
            }
        }
        #expect(Register.neutral.isShown == false)
        #expect(Register.formal.isShown)
        #expect(Register.informal.isShown)
    }

    @Test func shippedItemsLeaveTheNewFieldsEmpty() throws {
        let bundle = try loadBundle()
        #expect(!bundle.items.isEmpty)
        for item in bundle.items {
            #expect(item.exampleId == nil, "\(item.id.rawValue)")
            #expect(item.register == nil, "\(item.id.rawValue)")
            #expect(item.dialectNote == nil, "\(item.id.rawValue)")
        }
    }

    @Test func learnAndSavedRowsCarryOnlyTheTextThatExists() throws {
        let bundle = try loadBundle()
        let list = try #require(LearnList.make(
            for: lessonID("l-introductions-learn-names"),
            in: bundle,
            finishedLessonIDs: [],
            audioItemIDs: []
        ))
        let you = try #require(list.rows.first { $0.itemID.rawValue == "e-ta" })
        #expect(you.pronunciationNote?.hasPrefix("The t is soft and dental:") == true)
        #expect(you.usage == "Informal, to one person")
        let he = try #require(list.rows.first { $0.itemID.rawValue == "e-hagha" })
        #expect(he.pronunciationNote == "غ: gh, a voiced kh, close to French r.")
        #expect(he.usage == nil)
        let name = try #require(list.rows.first { $0.itemID.rawValue == "e-num" })
        #expect(name.pronunciationNote == nil)
        #expect(name.usage == nil)

        let saved = SavedLibrary.entries(
            stored: [you.itemID, he.itemID, name.itemID, try item("e-salam"), try item("e-assalamu-alaykum")],
            in: bundle
        )
        let hello = try #require(saved.first { $0.id.rawValue == "e-salam" })
        #expect(hello.usage == "Common greeting")
        #expect(hello.pronunciationNote == nil)
        let peace = try #require(saved.first { $0.id.rawValue == "e-assalamu-alaykum" })
        #expect(peace.usage == "Formal greeting")
        #expect(peace.pronunciationNote == "ع is not pronounced as a separate sound in Pashto.")
    }

    @Test func learnAndSavedShareTheDetailView() throws {
        let root = repositoryRoot()
        let study = try String(contentsOf: root.appendingPathComponent("PashtoApp/Quiz/StudyCardScreen.swift"), encoding: .utf8)
        let saved = try String(contentsOf: root.appendingPathComponent("PashtoApp/Screens/SavedScreen.swift"), encoding: .utf8)
        let detail = try section("struct WordDetailView", until: "struct LearnListScreen", in: study)
        let learn = try section("struct LearnListScreen", until: "struct StudyPrimaryButtonStyle", in: study)
        let row = try section("private struct SavedWordRow", until: "enum SavedScreenshotMode", in: saved)

        #expect(learn.contains("WordDetailView("))
        #expect(row.contains("WordDetailView("))
        #expect(learn.contains("WordDetailCopy.showDetails"))
        #expect(learn.contains("WordDetailCopy.hideDetails"))
        #expect(learn.contains("WordDetailCopy.expanded"))
        #expect(learn.contains("WordDetailCopy.collapsed"))
        #expect(row.contains("WordDetailCopy.showDetails"))
        #expect(row.contains("WordDetailCopy.expanded"))
        #expect(learn.contains("accessibilityReduceMotion"))
        #expect(saved.contains("accessibilityReduceMotion"))
        #expect(learn.contains("RevealOnOpen"))
        #expect(row.contains("RevealOnOpen"))
        #expect(!learn.contains("Show save"))
        #expect(!row.contains("Show save"))
        #expect(!detail.contains("Formal / informal"))
        #expect(!detail.contains("Dialect note"))
        #expect(!detail.contains("exampleId"))
        #expect(!detail.contains("dialectNote"))
        #expect(!detail.contains("minimumScaleFactor"))
        #expect(!detail.contains("lineLimit"))
        #expect(detail.contains("PronunciationNotes.tips"))
        #expect(detail.contains("PronunciationNotes.displayLine"))
        #expect(detail.contains("shrinksToFit: false"))
        #expect(detail.contains("SavedToggleButton"))
        #expect(detail.contains(".isHeader"))
        #expect(detail.contains("accessibilityHidden(true)"))
        #expect(detail.contains(".frame(maxWidth: .infinity, alignment: .leading)"))
        #expect(detail.contains("static let openInset: CGFloat = 12"))
        #expect(!detail.contains("fixedSize(horizontal: true"))
        #expect(learn.contains(".frame(maxWidth: .infinity, alignment: .leading)"))
        #expect(learn.contains("WordDetailView.openInset"))
        #expect(row.contains(".frame(maxWidth: .infinity, alignment: .leading)"))
        #expect(detailSharesTheEnglishColumn(learn, play: "playSlot(row,"))
        #expect(detailSharesTheEnglishColumn(row, play: "playSlot("))
        #expect(saved.contains(".task(id: expanded)"))
        #expect(saved.contains("proxy.scrollTo(row, anchor: .top)"))
        #expect(scrollAnchorIsTheWordLine(row))
        let shots = try String(
            contentsOf: root.appendingPathComponent("PashtoAppScreenshots/ScreenshotTests.swift"),
            encoding: .utf8
        )
        let savedShot = try section("name: \"word-row-saved\"", until: "private func bringOnScreen", in: shots)
        #expect(savedShot.contains("pinNearTop(row, in: app)"))
        #expect(!savedShot.contains("bringOnScreen"))

        let flow = try section("struct FittingWordFlow", until: "struct WordDetailView", in: study)
        #expect(flow.contains("width.isFinite"))
        #expect(flow.contains("widest(subviews)"))

        let play = try section("private func playSlot", until: "private func isPlaying", in: learn)
        #expect(!play.contains("toggleExpanded"))
        let savedPlay = try section("private func playSlot", until: "private var english", in: row)
        #expect(!savedPlay.contains("onExpand"))

        let markers = ["æ", "ø", "å", "Æ", "Ø", "Å"]
        for marker in markers {
            #expect(!detail.contains(marker))
            #expect(!learn.contains(marker))
        }
    }

    private func loadBundle() throws -> ContentBundle {
        let data = try Data(contentsOf: repositoryRoot().appendingPathComponent("content/content.json"))
        return try JSONDecoder().decode(ContentBundle.self, from: data)
    }

    private func item(_ raw: String) throws -> ItemID {
        try #require(ItemID(rawValue: raw))
    }

    /// The scroll id is a one-point marker above the word, not the open
    /// detail. A tall row would otherwise scroll to its bottom.
    private func scrollAnchorIsTheWordLine(_ source: String) -> Bool {
        guard let marker = source.range(of: ".frame(width: 1, height: 1)"),
              let anchor = source.range(of: ".id(SavedScrollAnchor.button(entry.id))"),
              let word = source.range(of: "accessibilityIdentifier(entry.id.rawValue)"),
              let detail = source.range(of: "if expanded {")
        else { return false }
        return marker.upperBound < anchor.lowerBound
            && anchor.upperBound < word.lowerBound
            && word.upperBound < detail.lowerBound
            && source.components(separatedBy: ".id(SavedScrollAnchor.button(entry.id))").count == 2
    }

    /// The detail sits in the column beside Play, on the same leading edge
    /// as the English word. It is not a full-width block under the word line.
    private func detailSharesTheEnglishColumn(_ source: String, play marker: String) -> Bool {
        guard let play = source.range(of: marker),
              let detail = source.range(of: "WordDetailView("),
              let stack = source.range(of: "HStack(", options: .backwards, range: source.startIndex..<play.lowerBound)
        else { return false }
        var depth = 0
        var started = false
        var index = stack.lowerBound
        while index < source.endIndex {
            let character = source[index]
            if character == "{" {
                depth += 1
                started = true
            } else if character == "}" {
                depth -= 1
                if started, depth == 0 {
                    return index > detail.lowerBound
                }
            }
            index = source.index(after: index)
        }
        return false
    }

    private func section(_ start: String, until end: String, in source: String) throws -> String {
        let lower = try #require(source.range(of: start))
        let upper = try #require(source.range(of: end, range: lower.upperBound..<source.endIndex))
        return String(source[lower.lowerBound..<upper.lowerBound])
    }

    private func repositoryRoot() -> URL {
        var url = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        while url.path != "/" {
            if FileManager.default.fileExists(atPath: url.appendingPathComponent("content/course.json").path) {
                return url
            }
            url.deleteLastPathComponent()
        }
        return URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
    }
}

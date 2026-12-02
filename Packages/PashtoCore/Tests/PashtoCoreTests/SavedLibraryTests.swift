import Foundation
import Testing
@testable import PashtoCore

struct SavedLibraryTests {
    @Test func togglingSaveAddsThenRemovesTheSameId() throws {
        let hello = try item("e-salam")
        let saved = SavedItemStore.toggle(hello, in: [])
        #expect(saved == [hello])
        let cleared = SavedItemStore.toggle(hello, in: saved)
        #expect(cleared.isEmpty)
    }

    @Test func theSavedSetRoundTripsById() throws {
        let suite = "pashto.saved.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }

        let hello = try item("e-salam")
        let mother = try item("e-mor")
        #expect(SavedItemStore.load(from: defaults).isEmpty)

        let once = SavedItemStore.toggleAndSave(hello, defaults: defaults)
        #expect(once == [hello])
        #expect(SavedItemStore.load(from: defaults) == [hello])

        let both = try #require(SavedItemStore.toggleAndSave(mother, defaults: defaults))
        #expect(both == [hello, mother])
        #expect(SavedItemStore.decode(SavedItemStore.encode(both)) == both)

        let withoutHello = SavedItemStore.toggleAndSave(hello, defaults: defaults)
        #expect(withoutHello == [mother])
        #expect(SavedItemStore.load(from: defaults) == [mother])
    }

    @Test func aSaveAfterAnInvalidStoredValueLeavesTheRawValueIntact() throws {
        let suite = "pashto.saved.invalid.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }

        let raw = "{not a saved set"
        defaults.set(raw, forKey: SavedItemStore.key)
        let hello = try item("e-salam")

        #expect(SavedItemStore.load(from: defaults).isEmpty)
        #expect(defaults.string(forKey: SavedItemStore.key) == raw)

        let saved = SavedItemStore.toggleAndSave(hello, defaults: defaults)
        #expect(saved == nil)
        #expect(defaults.string(forKey: SavedItemStore.key) == raw)
        #expect(SavedItemStore.load(from: defaults).isEmpty)
        #expect(defaults.string(forKey: SavedItemStore.key) == raw)
    }

    @Test func anIdMissingFromContentStaysStoredAndIsNotShown() throws {
        let bundle = try loadBundle()
        let suite = "pashto.saved.unknown.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }

        let hello = try item("e-salam")
        let unknown = try item("e-not-in-content")
        let stored: Set<ItemID> = [hello, unknown]
        SavedItemStore.save(stored, to: defaults)

        let loaded = SavedItemStore.load(from: defaults)
        let visible = SavedLibrary.entries(stored: loaded, in: bundle)
        #expect(loaded == stored)
        #expect(visible.map(\.id) == [hello])
        #expect(SavedLibrary.count(stored: loaded, in: bundle) == 1)
        #expect(SavedItemStore.load(from: defaults) == stored)

        let stillThere = try #require(SavedItemStore.toggleAndSave(hello, defaults: defaults))
        #expect(stillThere == [unknown])
        #expect(SavedLibrary.entries(stored: stillThere, in: bundle).isEmpty)
        #expect(SavedItemStore.load(from: defaults) == [unknown])
    }

    @Test func whatStaysUnderWordsEvenThoughItQuizzesAsAPhrase() throws {
        let bundle = try loadBundle()
        let what = try #require(bundle.items.first { $0.id == itemID("e-tsa-q") })
        #expect(what.en == "What")
        #expect(what.pronunciation == "chi-shay")
        #expect(QuizItemType.filterType(what) == .word)
        #expect(QuizItemType.quizType(what) == .phrase)

        let phrase = try item("e-assalamu-alaykum")
        let stored: Set<ItemID> = [what.id, phrase]
        let words = SavedLibrary.groups(stored: stored, in: bundle, filter: .words).flatMap(\.items)
        let phrases = SavedLibrary.groups(stored: stored, in: bundle, filter: .phrases).flatMap(\.items)
        let all = SavedLibrary.groups(stored: stored, in: bundle, filter: .all).flatMap(\.items)

        #expect(words.map(\.id) == [what.id])
        #expect(words.first?.pronunciation == "chi-shay")
        #expect(words.first?.kind == .word)
        #expect(phrases.map(\.id) == [phrase])
        #expect(Set(all.map(\.id)) == stored)
    }

    @Test func savedItemsGroupByCategoryAndKeepTheStoredPronunciation() throws {
        let bundle = try loadBundle()
        let stored: Set<ItemID> = [
            try item("e-salam"),
            try item("e-xoday-paman"),
            try item("e-assalamu-alaykum"),
            try item("e-mor"),
            try item("e-tsa-q"),
        ]
        let groups = SavedLibrary.groups(stored: stored, in: bundle, filter: .all)
        #expect(groups.map(\.title) == [
            "Greetings & Goodbyes",
            "Family Members",
            "Common Questions",
        ])
        #expect(groups.map(\.symbolName) == ["hand.wave", "person.3", "questionmark.bubble"])
        #expect(groups[0].items.map(\.english) == ["Peace be upon you.", "Hello", "Goodbye"])
        #expect(groups[0].items.map(\.pronunciation) == [
            "as-sa-LAAM a-lay-KOOM",
            "sa-LAAM",
            "kho-DAAY paa-MAAN",
        ])
        #expect(groups[1].items.map(\.english) == ["Mother"])
        #expect(groups[2].items.map(\.pronunciation) == ["chi-shay"])
        #expect(SavedLibrary.count(stored: stored, in: bundle) == 5)
    }

    @Test func continueShowsTheCategoryOnce() throws {
        let course = try loadReleasedCourse()
        let listed = RootLessonSession.lessons(
            in: course.bundle,
            releasedUnitIDs: course.releasedUnitIDs
        )
        let menu = MainMenu.make(
            in: course.bundle,
            releasedUnitIDs: course.releasedUnitIDs,
            finishedLessonIDs: [],
            listedLessons: listed
        )
        let target = try #require(menu.continueTarget)
        let category = try #require(menu.categories.first { $0.id == target.unitID })
        let count = try #require(
            category.overview.sections.flatMap(\.rows).first { $0.id == target.lessonID }?.countLabel
        )
        let line = ContinueTitle.line(
            category: category.label,
            lessonTitle: target.lessonTitle,
            countLabel: count
        )
        #expect(target.lessonTitle == "Greetings & Goodbyes words")
        #expect(category.label == "Greetings & Goodbyes")
        #expect(line == "Greetings & Goodbyes · \(count)")
        #expect(line == "Greetings & Goodbyes · 8 words")
        #expect(line.components(separatedBy: "Greetings & Goodbyes").count == 2)
        #expect(line != "\(category.label) · \(target.lessonTitle)")

        let different = ContinueTitle.line(
            category: "Basic Responses & Expressions",
            lessonTitle: "Yes, no and polite words",
            countLabel: "6 words"
        )
        #expect(different == "Yes, no and polite words")
    }

    @Test func continueWrapsBetweenWordsAndDoesNotHyphenateGoodbyes() throws {
        let line = "Greetings & Goodbyes · 8 words"
        let drawn = WordBreakPolicy.display(line)
        #expect(!drawn.contains("-"))
        #expect(WordBreakPolicy.strippingJoiners(drawn) == line)
        let page = try String(
            contentsOf: repositoryRoot().appendingPathComponent("PashtoApp/ContentView.swift"),
            encoding: .utf8
        )
        let words = try functionBody("continueWords", in: page)
        #expect(words.contains("FittingWords("))
        #expect(words.contains("shrinksToFit: false"))
        #expect(words.contains("joinLatinWords: true"))
        #expect(!words.contains("lineLimit"))
        #expect(!words.contains("minimumScaleFactor"))
        let title = try functionBody("continueTitle", in: page)
        #expect(title.contains("ContinueTitle.line"))
    }

    @Test func screenshotExportKeepsTheSavedShotsAndTheJobLimit() throws {
        let root = repositoryRoot()
        let exporter = try String(contentsOf: root.appendingPathComponent("scripts/export-screenshots.py"), encoding: .utf8)
        let workflow = try String(contentsOf: root.appendingPathComponent(".github/workflows/screenshots.yml"), encoding: .utf8)
        let devices = ["iphone-se", "iphone-pro-max"]
        let variants = ["light", "dark", "xl"]
        let screens = [
            "learn-saved-row",
            "saved-list",
            "saved-empty",
            "saved-row-expanded",
            "home-continue",
        ]
        for screen in screens {
            for device in devices {
                for variant in variants {
                    #expect(exporter.contains("\"\(screen)-\(device)-\(variant).png\""))
                }
            }
        }
        #expect(workflow.contains("timeout-minutes: 120"))
        #expect(exporter.contains("word-row-{kind}-{device}-{variant}.png"))
        #expect(exporter.contains("\"both\", \"pronunciation\", \"save\", \"saved\""))
        #expect(workflow.contains("testSavedRowAndEmpty"))
        #expect(workflow.contains("testSavedListAndExpanded"))
        #expect(workflow.contains("testHomeCardsB"))
    }

    @Test func theLearnScreenKeepsTheSavedRowAndTheCategories() throws {
        let source = try String(
            contentsOf: repositoryRoot().appendingPathComponent("PashtoApp/ContentView.swift"),
            encoding: .utf8
        )
        let start = try #require(source.range(of: "private func lessonScroll("))
        let end = try #require(source.range(of: "private func continueStrip("))
        let scroll = String(source[start.lowerBound..<end.lowerBound])
        let saved = try #require(scroll.range(of: "SavedLearnRow(bundle: content)"))
        let categories = try #require(scroll.range(of: "ForEach(section.categories)"))
        #expect(scroll.contains("if !showsDashboard"))
        #expect(scroll.contains("categoryRow(category, path: path, rowsAreIdentifiable: rowsAreIdentifiable)"))
        #expect(saved.lowerBound < categories.lowerBound)
    }

    private func item(_ raw: String) throws -> ItemID {
        try #require(ItemID(rawValue: raw))
    }

    private func functionBody(_ name: String, in source: String) throws -> String {
        let start = try #require(source.range(of: "private func \(name)"))
        let rest = source[start.lowerBound...]
        let end = rest.range(of: "\n    private ") ?? rest.endIndex..<rest.endIndex
        return String(rest[..<end.lowerBound])
    }

    private func loadBundle() throws -> ContentBundle {
        let data = try Data(contentsOf: repositoryRoot().appendingPathComponent("content/content.json"))
        return try JSONDecoder().decode(ContentBundle.self, from: data)
    }

    private func loadReleasedCourse() throws -> BundledCourse {
        let root = repositoryRoot()
        let content = try Data(contentsOf: root.appendingPathComponent("content/content.json"))
        let release = try Data(contentsOf: root.appendingPathComponent("content/release-units.json"))
        guard case .ready(let course) = BundledCourseLoader.load(content: content, releaseUnits: release) else {
            throw SavedLibraryTestError.missing
        }
        return course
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

private enum SavedLibraryTestError: Error {
    case missing
}

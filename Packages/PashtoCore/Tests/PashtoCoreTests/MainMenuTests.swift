import Foundation
import Testing
@testable import PashtoCore

struct MainMenuTests {
    @Test func labelsCoverExactlyTheReleasedUnits() throws {
        let course = try loadReleasedCourse()
        let mapped = MainMenuLabels.entries.map(\.unitID)
        #expect(mapped == course.releasedUnitIDs)
        #expect(Set(mapped) == Set(course.releasedUnitIDs))
        #expect(MainMenuLabels.entries.map(\.english) == [
            "Basics", "Greetings", "Introduction", "Family", "Travel", "Time",
            "Numbers", "Food", "Town", "Conversation",
        ])
        #expect(MainMenuLabels.entries.map(\.catalogKey) == [
            "menu.unit.basics",
            "menu.unit.greetings",
            "menu.unit.introduction",
            "menu.unit.family",
            "menu.unit.travel",
            "menu.unit.time",
            "menu.unit.numbers",
            "menu.unit.food",
            "menu.unit.town",
            "menu.unit.conversation",
        ])
        let bundleIDs = Set(course.bundle.units.map(\.id))
        #expect(bundleIDs.subtracting(Set(mapped)) == [unitID("u-sounds")])
        #expect(!mapped.map(\.rawValue).contains("u-sounds"))
        #expect(mapped.map(\.rawValue).contains("u-numbers"))
    }

    @Test func rowsUseTheReleaseListInCourseOrder() throws {
        let basics = unit("u-basics", title: "The basics", lessons: [
            lesson("l-basics-learn-1", "I am", .learn),
            lesson("l-basics-phrases", "About me", .phrases),
            lesson("l-basics-1", "Practice: The basics", .practice),
        ])
        let greetings = unit("u-greetings", title: "Greetings and politeness", lessons: [
            lesson("l-greetings-learn", "Key words", .learn),
            lesson("l-greetings-1", "Practice: Saying hello", .practice),
            lesson("l-greetings-2", "Practice: How are you?", .practice),
            lesson("l-greetings-3", "Practice: Goodbye", .practice),
        ])
        let numbers = unit("u-numbers", title: "Numbers 1–10", lessons: [
            lesson("l-numbers-1", "One to five", .practice),
        ])
        let bundle = ContentBundle(
            contentVersion: "test",
            variant: ContentBundle.kabulVariant,
            romanization: Romanization(table: [], difficultCharacters: [], unstressedWords: []),
            items: [],
            units: [basics, greetings, numbers],
            nonDistractorGroups: []
        )
        let listed = releasedRows(basics) + releasedRows(greetings) + releasedRows(numbers)
        let menu = MainMenu.make(
            in: bundle,
            releasedUnitIDs: [greetings.id, basics.id],
            finishedLessonIDs: [],
            listedLessons: listed
        )
        #expect(menu.categories.map(\.id.rawValue) == ["u-basics", "u-greetings"])
        #expect(menu.categories.map(\.title) == ["The basics", "Greetings and politeness"])
        #expect(!menu.categories.map(\.id.rawValue).contains("u-numbers"))
    }

    @Test func practiceProgressIgnoresLearnAndPhrases() throws {
        let course = try loadReleasedCourse()
        let listed = RootLessonSession.lessons(
            in: course.bundle,
            releasedUnitIDs: course.releasedUnitIDs
        )
        let fresh = MainMenu.make(
            in: course.bundle,
            releasedUnitIDs: course.releasedUnitIDs,
            finishedLessonIDs: [],
            listedLessons: listed
        )
        #expect(fresh.categories.map(\.id.rawValue) == [
            "u-cat-1", "u-cat-2", "u-cat-3", "u-cat-4", "u-cat-5", "u-cat-6",
            "u-cat-7", "u-cat-8", "u-cat-9", "u-cat-10", "u-cat-11", "u-cat-12", "u-cat-13", "u-cat-14", "u-cat-18",
        ])
        #expect(fresh.categories.map(\.practiceCompleted) == [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])
        #expect(fresh.categories.map(\.practiceTotal) == [5, 5, 5, 5, 7, 6, 6, 5, 8, 5, 4, 5, 5, 3, 0])
        #expect(fresh.categories.map(\.label) == [
            "Greetings & Goodbyes",
            "Basic Responses & Expressions",
            "Introducing Yourself",
            "Pronouns & Possession",
            "Family Members",
            "Numbers & Counting",
            "Time & Dates",
            "Common Questions",
            "Food & Drinks",
            "Common Verbs",
            "Daily Routine",
            "Home & Household",
            "Shopping & Money",
            "Transportation & Directions",
            "Work & Education",
        ])
        #expect(fresh.categories.map(\.colorFamily) == [
            "saffron", "lapis", "teal", "cocoa", "rose", "sky", "olive", "magenta",
            "orange", "jade", "olive", "cocoa", "slate", "violet", "lapis",
        ])
        #expect(fresh.continueTarget?.lessonID == lessonID("l-c1-learn-1"))
        #expect(fresh.continueTarget?.unitLabel == "Greetings & Goodbyes")

        let nonPractice = Set(listed.filter { $0.kind != .practice }.map(\.id))
        var finished = nonPractice
        finished.insert(lessonID("l-greetings-1"))
        finished.insert(lessonID("l-family-1"))
        let menu = MainMenu.make(
            in: course.bundle,
            releasedUnitIDs: course.releasedUnitIDs,
            finishedLessonIDs: finished,
            listedLessons: listed
        )
        #expect(menu.categories.map(\.practiceCompleted) == [1, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])
        #expect(menu.categories.map(\.practiceTotal) == [5, 5, 5, 5, 7, 6, 6, 5, 8, 5, 4, 5, 5, 3, 0])
        #expect(menu.categories[0].fraction == 0.2)
        #expect(menu.categories[0].isComplete == false)
        #expect(menu.categories[1].fraction == 0)
        let greetingsPractice = menu.categories[0].lessons.filter { $0.kind == .practice }
        #expect(greetingsPractice.map(\.isComplete) == [true, false, false, false, false])
        #expect(menu.categories[0].lessons.filter { $0.kind != .practice }.allSatisfy { !$0.isComplete })
        #expect(menu.continueTarget?.lessonID == lessonID("l-greetings-how"))

        let greetingsDone = finished.union([
            lessonID("l-greetings-1"), lessonID("l-greetings-how"),
            lessonID("l-c1-quiz-1"), lessonID("l-c1-quiz-2"), lessonID("l-c1-quiz-3"),
        ])
        let afterGreetings = MainMenu.make(
            in: course.bundle,
            releasedUnitIDs: course.releasedUnitIDs,
            finishedLessonIDs: greetingsDone,
            listedLessons: listed
        )
        #expect(afterGreetings.categories[0].isComplete)
        #expect(afterGreetings.categories[0].fraction == 1)
        #expect(afterGreetings.continueTarget?.lessonID == lessonID("l-basics-learn-polite"))
        #expect(afterGreetings.continueTarget?.unitLabel == "Basic Responses & Expressions")

        let allPractice = Set(listed.filter { $0.kind == .practice }.map(\.id))
        let done = MainMenu.make(
            in: course.bundle,
            releasedUnitIDs: course.releasedUnitIDs,
            finishedLessonIDs: allPractice,
            listedLessons: listed
        )
        #expect(done.categories.filter { $0.practiceTotal > 0 }.allSatisfy { $0.isComplete })
        #expect(done.categories.contains { $0.practiceTotal == 0 && $0.isComplete == false })
        #expect(done.continueTarget == nil)

        let familyOnly = MainMenu.make(
            in: course.bundle,
            releasedUnitIDs: [unitID("u-family")],
            finishedLessonIDs: [lessonID("l-family-1")],
            listedLessons: listed
        )
        #expect(familyOnly.categories.map(\.id.rawValue) == ["u-cat-5"])
        #expect(familyOnly.categories[0].practiceCompleted == 1)
        #expect(familyOnly.categories[0].practiceTotal == 7)
        #expect(familyOnly.continueTarget?.lessonID == lessonID("l-family-2"))
    }

    @Test func homeHidesACategoryWithNoQuiz() throws {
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
        #expect(menu.categories.map(\.id.rawValue) == [
            "u-cat-1", "u-cat-2", "u-cat-3", "u-cat-4", "u-cat-5", "u-cat-6",
            "u-cat-7", "u-cat-8", "u-cat-9", "u-cat-10", "u-cat-11", "u-cat-12", "u-cat-13", "u-cat-14", "u-cat-18",
        ])
        #expect(menu.categories.map(\.practiceTotal) == [5, 5, 5, 5, 7, 6, 6, 5, 8, 5, 4, 5, 5, 3, 0])

        let shopping = try #require(menu.categories.first { $0.id.rawValue == "u-cat-13" })
        #expect(shopping.title == "Shopping & Money")
        #expect(shopping.practiceTotal == 5)
        #expect(shopping.lessons.map(\.id) == [
            lessonID("l-travel-2"),
            lessonID("l-c13-learn-1"), lessonID("l-c13-learn-2"), lessonID("l-c13-learn-3"),
            lessonID("l-c13-phrases-1"), lessonID("l-c13-phrases-2"),
            lessonID("l-c13-quiz-1"), lessonID("l-c13-quiz-2"),
            lessonID("l-c13-quiz-3"), lessonID("l-c13-quiz-4"),
        ])
        #expect(shopping.lessons.contains { $0.kind == .learn })
        #expect(shopping.lessons.contains { $0.kind == .phrases })
        #expect(shopping.lessons.contains { $0.id == lessonID("l-travel-2") && $0.kind == .practice })
        #expect(shopping.showsOnHome)

        let work = try #require(menu.categories.first { $0.id.rawValue == "u-cat-18" })
        #expect(work.title == "Work & Education")
        #expect(work.practiceTotal == 0)
        #expect(work.lessons.contains { $0.kind == .phrases })
        #expect(!work.showsOnHome)

        let transportation = try #require(menu.categories.first { $0.id.rawValue == "u-cat-14" })
        #expect(transportation.title == "Transportation & Directions")
        #expect(transportation.practiceTotal == 3)
        #expect(transportation.lessons.contains { $0.kind == .learn })
        #expect(transportation.lessons.contains { $0.kind == .phrases })
        #expect(transportation.showsOnHome)

        let hidden = menu.categories.filter { !$0.showsOnHome }.map(\.title)
        #expect(hidden == ["Work & Education"])
        #expect(menu.categories.filter(\.showsOnHome).map(\.id.rawValue) == [
            "u-cat-1", "u-cat-2", "u-cat-3", "u-cat-4", "u-cat-5", "u-cat-6",
            "u-cat-7", "u-cat-8", "u-cat-9", "u-cat-10", "u-cat-11", "u-cat-12", "u-cat-13", "u-cat-14",
        ])

        let home = HomeCategoryGrouping.sections(in: menu.categories.filter(\.showsOnHome))
        #expect(home.map(\.heading) == [nil, "Level 2"])
        #expect(home[1].categories.map(\.title) == [
            "Daily Routine", "Home & Household", "Shopping & Money", "Transportation & Directions",
        ])

        let level1 = menu.categories.filter { ($0.level ?? 1) <= 1 && $0.showsOnHome }
        #expect(HomeCategoryGrouping.sections(in: level1).map(\.heading) == [nil])

        #expect(homeRuleCategory(kinds: [.practice], practiceTotal: 1).showsOnHome)
        #expect(!homeRuleCategory(kinds: [.phrases], practiceTotal: 0).showsOnHome)
        #expect(!homeRuleCategory(kinds: [.learn], practiceTotal: 0).showsOnHome)
        #expect(!homeRuleCategory(kinds: [.practice], practiceTotal: 0).showsOnHome)
        #expect(homeRuleCategory(kinds: [.learn], practiceTotal: 1).showsOnHome)
        #expect(homeRuleCategory(kinds: [.learn, .practice], practiceTotal: 2).showsOnHome)
        #expect(homeRuleCategory(kinds: [.phrases, .practice], practiceTotal: 1).showsOnHome)
    }

    @Test func continueAfterDailyRoutineSkipsACategoryWithNoQuiz() throws {
        let course = try loadReleasedCourse()
        let listed = RootLessonSession.lessons(
            in: course.bundle,
            releasedUnitIDs: course.releasedUnitIDs
        )
        func menu(_ finished: Set<LessonID>) -> MainMenu {
            MainMenu.make(
                in: course.bundle,
                releasedUnitIDs: course.releasedUnitIDs,
                finishedLessonIDs: finished,
                listedLessons: listed
            )
        }
        let fresh = menu([])
        let daily = try #require(fresh.categories.firstIndex { $0.id.rawValue == "u-cat-11" })
        let throughDaily = Set(fresh.categories.prefix(through: daily).compactMap(\.categoryNumber))
        let released = Set(course.releasedUnitIDs)
        var finished = Set<LessonID>()
        for unit in course.bundle.units where released.contains(unit.id) {
            for lesson in unit.lessons where lesson.kind == .practice {
                if let number = lesson.categoryNumber, throughDaily.contains(number) {
                    finished.insert(lesson.id)
                }
            }
        }
        let afterDaily = menu(finished)
        let target = try #require(afterDaily.continueTarget)
        let row = try #require(afterDaily.categories.first { $0.id == target.unitID })
        #expect(row.showsOnHome)
        #expect(row.practiceTotal > 0)
        #expect(row.title == "Home & Household")
        #expect(target.unitID == unitID("u-cat-12"))
        #expect(target.unitLabel == "Home & Household")
        #expect(target.unitLabel != "Work & Education")

        let visibleNumbers = Set(fresh.categories.filter(\.showsOnHome).compactMap(\.categoryNumber))
        var everyQuiz = Set<LessonID>()
        for unit in course.bundle.units where released.contains(unit.id) {
            for lesson in unit.lessons where lesson.kind == .practice {
                if let number = lesson.categoryNumber, visibleNumbers.contains(number) {
                    everyQuiz.insert(lesson.id)
                }
            }
        }
        let afterEveryQuiz = menu(everyQuiz)
        #expect(afterEveryQuiz.continueTarget == nil)
        #expect(afterEveryQuiz.categories.contains { $0.title == "Work & Education" && !$0.showsOnHome })
    }

    @Test func continueFollowsTheFirstUnitThatStillHasPractice() throws {
        let course = try loadReleasedCourse()
        let listed = RootLessonSession.lessons(
            in: course.bundle,
            releasedUnitIDs: course.releasedUnitIDs
        )
        func menu(_ finished: Set<LessonID>) -> MainMenu {
            MainMenu.make(
                in: course.bundle,
                releasedUnitIDs: course.releasedUnitIDs,
                finishedLessonIDs: finished,
                listedLessons: listed
            )
        }

        let fresh = menu([])
        #expect(fresh.continueTarget?.lessonID == lessonID("l-c1-learn-1"))
        #expect(fresh.continueTarget?.unitID == unitID("u-cat-1"))
        #expect(fresh.continueTarget?.unitLabel == "Greetings & Goodbyes")

        let partial = menu([lessonID("l-greetings-1")])
        #expect(partial.continueTarget?.lessonID == lessonID("l-greetings-how"))
        #expect(partial.continueTarget?.unitID == unitID("u-cat-1"))
        #expect(partial.continueTarget?.unitLabel == "Greetings & Goodbyes")

        let nextCategory = menu([
            lessonID("l-greetings-1"), lessonID("l-greetings-how"),
            lessonID("l-c1-quiz-1"), lessonID("l-c1-quiz-2"), lessonID("l-c1-quiz-3"),
        ])
        #expect(nextCategory.continueTarget?.lessonID == lessonID("l-basics-learn-polite"))
        #expect(nextCategory.continueTarget?.unitID == unitID("u-cat-2"))
        #expect(nextCategory.continueTarget?.unitLabel == "Basic Responses & Expressions")

        let allPractice = Set(listed.filter { $0.kind == .practice }.map(\.id))
        #expect(menu(allPractice).continueTarget == nil)

        let phrasesThenPractice = unit("u-numbers", title: "Numbers 1–10", lessons: [
            lesson("l-numbers-phrases", "Counts", .phrases),
            lesson("l-numbers-1", "One to five", .practice),
        ])
        let noLearn = MainMenu.make(
            in: ContentBundle(
                contentVersion: "test",
                variant: ContentBundle.kabulVariant,
                romanization: Romanization(table: [], difficultCharacters: [], unstressedWords: []),
                items: [],
                units: [phrasesThenPractice],
                nonDistractorGroups: []
            ),
            releasedUnitIDs: [phrasesThenPractice.id],
            finishedLessonIDs: [],
            listedLessons: releasedRows(phrasesThenPractice)
        )
        #expect(noLearn.continueTarget?.lessonID == lessonID("l-numbers-phrases"))
    }

    @Test func catalogAddsOnlyTheFourMenuLabelsAndDropsTheBasicsButton() throws {
        let url = repositoryRoot().appendingPathComponent("PashtoApp/Localizable.xcstrings")
        let data = try Data(contentsOf: url)
        let root = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let strings = try #require(root["strings"] as? [String: Any])
        let keys = Set(strings.keys)
        let added = [
            "menu.unit.basics": "Basics",
            "menu.unit.greetings": "Greetings",
            "menu.unit.introduction": "Introduction",
            "menu.unit.family": "Family",
            "menu.unit.travel": "Travel",
            "menu.unit.time": "Time",
            "menu.unit.numbers": "Numbers",
            "menu.unit.food": "Food",
            "menu.unit.town": "Town",
            "menu.unit.conversation": "Conversation",
            "learn.list.practiceLesson": "Practice lesson →",
            "learn.list.practiceLessonSpoken": "Practice lesson",
            "learn.list.flashcards": "Flashcards",
            "learn.list.words": "%lld of %lld words",
            "learn.list.play": "Play",
            "module.section.quiz": "Quiz",
        ]
        for (key, english) in added {
            #expect(try catalogValue(key, in: strings) == english)
        }
        #expect(keys == Set(menuCatalogKeysBeforeThisChange).subtracting(["basics.button"]).union(added.keys))
        #expect(!keys.contains("basics.button"))
        let text = String(decoding: data, as: UTF8.self)
        #expect(!text.contains("basics.button"))
        #expect(!text.contains("\"value\" : \"INTRODUCTION\""))
        #expect(!text.contains("\"value\" : \"The basics\""))

        let sources = try swiftSources()
        #expect(!sources.contains("struct BasicsSheet"))
        #expect(!sources.contains("BasicsBrowser"))
        #expect(!sources.contains("BasicsCatalog"))
        #expect(!sources.contains("ApprovedBasicsCopy"))
        #expect(!sources.contains("basics.button"))
        #expect(!sources.contains("basicsOpen"))
        #expect(!sources.contains("basicsCards"))
        let sheet = repositoryRoot().appendingPathComponent("PashtoApp/Quiz/BasicsSheet.swift")
        #expect(!FileManager.default.fileExists(atPath: sheet.path))
    }

    @Test func theHomeDrawsTheStoredCategoryName() throws {
        let source = try String(
            contentsOf: repositoryRoot().appendingPathComponent("PashtoApp/ContentView.swift"),
            encoding: .utf8
        )
        let rowStart = try #require(source.range(of: "private func categoryRow("))
        let rowEnd = try #require(source.range(of: "private func homeCardSymbol"))
        let row = String(source[rowStart.lowerBound..<rowEnd.lowerBound])
        #expect(row.contains("menuWord(category)"))
        #expect(row.contains("HomeCardFill.speech"))
        #expect(row.contains("category.id.rawValue"))
        #expect(!row.contains("practiceRing"))
        #expect(!row.contains("minimumScaleFactor"))
        #expect(!row.contains("textCase"))
        #expect(!row.contains(".uppercased()"))
        let cardStart = try #require(source.range(of: "// home-category-card\n"))
        let cardEnd = try #require(source.range(of: "// home-category-card-end"))
        let card = String(source[cardStart.lowerBound..<cardEnd.lowerBound])
        #expect(card.contains("fixedSize(horizontal: true, vertical: true)"))
        #expect(card.contains("weight: .semibold"))
        #expect(card.contains(".foregroundStyle(Color.white)"))
        #expect(!card.contains("counterOpacity"))
        #expect(card.contains("HomeCardFill.Metrics.corner"))
        #expect(card.contains(".clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))"))
        #expect(card.contains("HomeCardFill.fraction"))
        let scrollStart = try #require(source.range(of: "private func lessonScroll("))
        let scrollEnd = try #require(source.range(of: "private func continueStrip("))
        let scroll = String(source[scrollStart.lowerBound..<scrollEnd.lowerBound])
        #expect(scroll.contains("menu.categories.filter(\\.showsOnHome)"))
        #expect(scroll.contains("sections.filter { !$0.categories.isEmpty }"))
        #expect(!card.contains("minimumScaleFactor"))
        #expect(!card.contains("textCase"))
        #expect(!card.contains(".uppercased()"))
        #expect(!card.contains("practiceRing"))
        for marker in ["æ", "ø", "å", "Æ", "Ø", "Å", "Bekreftet"] {
            #expect(!card.contains(marker))
            #expect(!row.contains(marker))
        }
    }

    @Test func eachMenuUnitHasItsOwnPalette() throws {
        let source = try String(
            contentsOf: repositoryRoot().appendingPathComponent("PashtoApp/Design/LapisStyle.swift"),
            encoding: .utf8
        )
        let parsed = try menuPalettes(in: source)
        let expected: [String: MenuPalette] = [
            "u-basics": MenuPalette(
                fillLight: 0xDCE5FB, fillDark: 0x1B2A4A, hueLight: 0x1E3A8A, hueDark: 0x93B4F5, trackLight: 0xA8B8E0, trackDark: 0x334155
            ),
            "u-greetings": MenuPalette(
                fillLight: 0xFBE3BC, fillDark: 0x3A2A12, hueLight: 0x8A5A12, hueDark: 0xF2B85B, trackLight: 0xE0C080, trackDark: 0x5C4A28
            ),
            "u-introductions": MenuPalette(
                fillLight: 0xCDEDE7, fillDark: 0x12352F, hueLight: 0x0F5E55, hueDark: 0x5EEAD4, trackLight: 0x7DB5AB, trackDark: 0x2A4A44
            ),
            "u-family": MenuPalette(
                fillLight: 0xF6D6DC, fillDark: 0x3A1A24, hueLight: 0x8E2F45, hueDark: 0xFDA4AF, trackLight: 0xD4A0A8, trackDark: 0x5C3340
            ),
            "u-travel": MenuPalette(
                fillLight: 0xE6DDF7, fillDark: 0x2A1E42, hueLight: 0x5B2E91, hueDark: 0xC4B5FD, trackLight: 0xC1B1DF, trackDark: 0x4A3A6B
            ),
            "u-time": MenuPalette(
                fillLight: 0xDDEBCF, fillDark: 0x1F3315, hueLight: 0x3F5F1E, hueDark: 0xBEF264, trackLight: 0xB3C6A2, trackDark: 0x3A5229
            ),
            "u-numbers": MenuPalette(
                fillLight: 0xD4ECF7, fillDark: 0x0F2A3A, hueLight: 0x0B5674, hueDark: 0x7DD3FC, trackLight: 0xA2C6D6, trackDark: 0x2A546A
            ),
            "u-food": MenuPalette(
                fillLight: 0xFADDC9, fillDark: 0x3A1F12, hueLight: 0x9A3A10, hueDark: 0xFDBA74, trackLight: 0xE2B49B, trackDark: 0x6B462A
            ),
            "u-town": MenuPalette(
                fillLight: 0xDEE4EE, fillDark: 0x1A2433, hueLight: 0x2E4560, hueDark: 0xBCCDE3, trackLight: 0xB2BCCA, trackDark: 0x424E5F
            ),
            "u-conversation": MenuPalette(
                fillLight: 0xF5DAF0, fillDark: 0x36173A, hueLight: 0x86198F, hueDark: 0xF0ABFC, trackLight: 0xD9AAD8, trackDark: 0x643C6A
            ),
        ]
        #expect(parsed == expected)
        #expect(Set(parsed.values).count == 10)
    }
}

private let menuCatalogKeysBeforeThisChange = [
    "Pashto",
    "basics.button",
    "celebration.correct",
    "celebration.dailyGoal",
    "celebration.dayStreak",
    "celebration.goalReached",
    "celebration.lessonComplete",
    "celebration.streakFreezeEarned",
    "celebration.toGo",
    "celebration.word.one",
    "celebration.word.other",
    "module.section.learn",
    "module.section.phrases",
    "module.section.practice",
    "path.locked",
    "path.now",
    "quiz.continue.button",
    "quiz.feedback.correct",
    "quiz.feedback.incorrect",
    "quiz.letterHint.da.plain",
    "quiz.letterHint.da.ring",
    "quiz.letterHint.ra.plain",
    "quiz.letterHint.ra.ring",
    "quiz.letterHint.ta.plain",
    "quiz.letterHint.ta.ring",
    "quiz.letterHint.za.dalDot",
    "quiz.letterHint.za.raDot",
    "quiz.option.1",
    "quiz.option.2",
    "quiz.option.3",
    "quiz.option.4",
    "storageError.body",
    "storageError.startOver.button",
    "storageError.startOver.cancel",
    "storageError.startOver.confirmMessage",
    "storageError.startOver.confirmTitle",
    "storageError.title",
    "storageError.tryAgain.button",
    "study.newWords",
    "study.next",
    "study.skipToPractice",
    "study.startPractice",
    "today.showMeaning",
    "today.wordOfTheDay",
    "updateNeeded.body",
    "updateNeeded.openAppStore.button",
    "updateNeeded.title",
    "welcomeBack.body",
    "welcomeBack.startReview.button",
    "welcomeBack.title",
]

private func catalogValue(_ key: String, in strings: [String: Any]) throws -> String {
    let entry = try #require(strings[key] as? [String: Any])
    let localizations = try #require(entry["localizations"] as? [String: Any])
    let english = try #require(localizations["en"] as? [String: Any])
    let unit = try #require(english["stringUnit"] as? [String: Any])
    return try #require(unit["value"] as? String)
}

private func swiftSources() throws -> String {
    let root = repositoryRoot()
    let directories = [
        root.appendingPathComponent("PashtoApp"),
        root.appendingPathComponent("Packages/PashtoCore/Sources"),
    ]
    var text = ""
    for directory in directories {
        guard let enumerator = FileManager.default.enumerator(at: directory, includingPropertiesForKeys: nil) else {
            continue
        }
        for case let url as URL in enumerator where url.pathExtension == "swift" {
            text += try String(contentsOf: url, encoding: .utf8)
            text += "\n"
        }
    }
    return text
}

private func loadReleasedCourse() throws -> BundledCourse {
    let root = repositoryRoot()
    let content = try Data(contentsOf: root.appendingPathComponent("content/content.json"))
    let release = try Data(contentsOf: root.appendingPathComponent("content/release-units.json"))
    guard case .ready(let course) = BundledCourseLoader.load(content: content, releaseUnits: release) else {
        Issue.record("The bundled course did not decode")
        throw MainMenuTestError.missing
    }
    return course
}

private func homeRuleCategory(kinds: [LessonKind], practiceTotal: Int) -> MainMenuCategory {
    MainMenuCategory(
        id: unitID("u-home-rule"),
        title: "Rule",
        catalogKey: "rule",
        label: "Rule",
        practiceCompleted: 0,
        practiceTotal: practiceTotal,
        lessons: kinds.enumerated().map { index, kind in
            MainMenuLesson(
                id: lessonID("l-home-rule-\(index)"),
                title: "Rule",
                kind: kind,
                isComplete: false
            )
        }
    )
}

private func repositoryRoot() -> URL {
    URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .deletingLastPathComponent()
}

private func lesson(_ id: String, _ title: String, _ kind: LessonKind) -> Lesson {
    Lesson(id: lessonID(id), title: title, items: [], kind: kind)
}

private func unit(_ id: String, title: String, lessons: [Lesson]) -> CourseUnit {
    CourseUnit(id: unitID(id), track: "main", title: title, lessons: lessons)
}

private func releasedRows(_ unit: CourseUnit) -> [ReleasedLesson] {
    unit.lessons.map { ReleasedLesson(id: $0.id, title: $0.title, unitID: unit.id, kind: $0.kind) }
}

private enum MainMenuTestError: Error {
    case missing
}

private struct MenuPalette: Equatable, Hashable {
    var fillLight: UInt32
    var fillDark: UInt32
    var hueLight: UInt32
    var hueDark: UInt32
    var trackLight: UInt32
    var trackDark: UInt32
}

private func menuPalettes(in source: String) throws -> [String: MenuPalette] {
    let resolve = try #require(source.range(of: "static func resolve(_ unitID: UnitID) -> MenuCard {"))
    let body = source[resolve.upperBound...]
    let names = [
        "u-greetings", "u-introductions", "u-family", "u-time", "u-travel",
        "u-numbers", "u-food", "u-town", "u-conversation", "default",
    ]
    var blocks: [String: String] = [:]
    for (index, name) in names.enumerated() {
        let marker = name == "default" ? "default:" : "case \"\(name)\":"
        guard let start = body.range(of: marker) else { continue }
        let rest = body[start.upperBound...]
        let end = names[(index + 1)...].compactMap { next -> String.Index? in
            let token = next == "default" ? "default:" : "case \"\(next)\":"
            return rest.range(of: token)?.lowerBound
        }.min() ?? rest.endIndex
        blocks[name] = String(rest[..<end])
    }
    var parsed: [String: MenuPalette] = [:]
    for (name, block) in blocks {
        let card: String
        if let literal = block.range(of: "MenuCard(") {
            card = String(block[literal.lowerBound...])
        } else {
            let token = block.split(whereSeparator: { $0.isWhitespace || $0 == "\n" }).first.map(String.init) ?? ""
            let declaration = "static let \(token) = MenuCard("
            guard let found = source.range(of: declaration) else { continue }
            card = String(source[found.upperBound...])
        }
        let pairs = dynamicPairs(in: card).prefix(3)
        guard pairs.count == 3 else { continue }
        let key = name == "default" ? "u-basics" : name
        parsed[key] = MenuPalette(
            fillLight: pairs[0].0, fillDark: pairs[0].1,
            hueLight: pairs[1].0, hueDark: pairs[1].1,
            trackLight: pairs[2].0, trackDark: pairs[2].1
        )
    }
    return parsed
}

private func dynamicPairs(in source: String) -> [(UInt32, UInt32)] {
    var pairs: [(UInt32, UInt32)] = []
    var rest = Substring(source)
    let light = "light: 0x"
    let dark = "dark: 0x"
    while let lightRange = rest.range(of: light) {
        rest = rest[lightRange.upperBound...]
        let lightHex = rest.prefix { $0.isHexDigit }
        guard let darkRange = rest.range(of: dark) else { break }
        rest = rest[darkRange.upperBound...]
        let darkHex = rest.prefix { $0.isHexDigit }
        if let lightValue = UInt32(lightHex, radix: 16), let darkValue = UInt32(darkHex, radix: 16) {
            pairs.append((lightValue, darkValue))
        }
        if pairs.count == 3 { break }
    }
    return pairs
}

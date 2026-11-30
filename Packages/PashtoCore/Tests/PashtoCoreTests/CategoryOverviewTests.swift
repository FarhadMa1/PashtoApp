import Foundation
import Testing
@testable import PashtoCore

struct CategoryOverviewTests {
    private let today = LocalDay(year: 2026, month: 11, day: 15)

    @Test func displayTitlesDropThePracticePrefixAndKeepIds() {
        let stored = [
            ("l-basics-1", "Practice: The basics", "The Basics"),
            ("l-basics-verbs", "Practice: Am, are and is", "Build Simple Sentences"),
            ("l-basics-polite", "Practice: Yes, no and polite words", "Essential Expressions"),
            ("l-c5-quiz-1", "Practice: Husband, wife and relatives", "Husband, wife and relatives"),
            ("l-c5-quiz-2", "Practice: Cousins, children and parents", "Cousins, children and parents"),
            ("l-c5-quiz-3", "Practice: Brothers, sisters and children", "Brothers, sisters and children"),
            ("l-c5-quiz-4", "Practice: I miss my family", "I miss my family"),
            ("l-greetings-1", "Practice: Saying hello", "Saying hello"),
        ]
        for (raw, title, shown) in stored {
            let id = lessonID(raw)
            #expect(id.rawValue == raw)
            #expect(LessonDisplayTitle.quizLabel(id: id, storedTitle: title) == shown)
            #expect(LessonDisplayTitle.label(id: id, storedTitle: title, kind: .practice) == shown)
        }
        #expect(LessonDisplayTitle.label(
            id: lessonID("l-basics-learn-1"),
            storedTitle: "I am, you are, we are",
            kind: .learn
        ) == "Introducing Yourself")
        #expect(LessonDisplayTitle.label(
            id: lessonID("l-basics-learn-polite"),
            storedTitle: "Yes, no and polite words",
            kind: .learn
        ) == "Essential Expressions")
        #expect(LessonDisplayTitle.label(
            id: lessonID("l-basics-phrases"),
            storedTitle: "About me and others",
            kind: .phrases
        ) == "Talking About Yourself")
        #expect(LessonDisplayTitle.quizLabel(
            id: lessonID("l-basics-learn-1"),
            storedTitle: "I am, you are, we are"
        ) == "I am, you are, we are")
        #expect(LessonDisplayTitle.quizLabel(
            id: lessonID("l-c9-quiz-1"),
            storedTitle: "Food & Drinks quiz"
        ) == "Food & Drinks quiz")
    }

    @Test func storedCourseTitlesStayPrefixed() throws {
        let course = try loadOverviewCourse()
        let titles = Dictionary(uniqueKeysWithValues: course.bundle.units.flatMap(\.lessons).map {
            ($0.id.rawValue, $0.title)
        })
        #expect(titles["l-basics-1"] == "Practice: The basics")
        #expect(titles["l-basics-learn-1"] == "I am, you are, we are")
        #expect(titles["l-c5-quiz-4"] == "Practice: I miss my family")
        #expect(titles["l-basics-learn-polite"] == "Yes, no and polite words")
    }

    @Test func countLabelsFollowTheItems() {
        #expect(LessonCountLabel.isSentence("I am Farhad") == true)
        #expect(LessonCountLabel.isSentence("hello") == false)
        #expect(LessonCountLabel.isSentence(nil) == false)
        #expect(LessonCountLabel.isSentence("This is my brother") == true)
        #expect(LessonCountLabel.label(kind: .practice, pieces: [
            piece("e-1", .word, .introduce, "hello"),
            piece("e-2", .letter, .introduce, "alif"),
            piece("e-3", .word, .soundExample, "sound"),
        ]) == "1 question")
        #expect(LessonCountLabel.label(kind: .learn, pieces: [
            piece("e-1", .word, .present, "yes"),
            piece("e-2", .phrase, .present, "please"),
            piece("e-3", .phrase, .present, nil),
        ]) == "3 phrases")
        let phrases = (0..<4).map { piece("e-w-\($0)", .word, .present, "yes") }
        let sentences = (0..<4).map { piece("e-s-\($0)", .phrase, .present, "I am here") }
        #expect(LessonCountLabel.label(kind: .phrases, pieces: phrases + sentences) == "8 expressions")
    }

    @Test func theReleasedBasicsRowsUseContentCounts() throws {
        let menu = try releasedMenu()
        let rows = menu.categories.flatMap { $0.overview.sections.flatMap(\.rows) }
        func row(_ raw: String) throws -> CategoryOverview.Row {
            try #require(rows.first { $0.id.rawValue == raw })
        }
        let introducing = try row("l-basics-learn-1")
        #expect(introducing.title == "Introducing Yourself")
        #expect(introducing.countLabel == "8 expressions")
        #expect(introducing.icon == .person)
        let polite = try row("l-basics-learn-polite")
        #expect(polite.title == "Essential Expressions")
        #expect(polite.countLabel == "6 words")
        #expect(polite.icon == .check)
        let talking = try row("l-basics-phrases")
        #expect(talking.title == "Talking About Yourself")
        #expect(talking.countLabel == "9 expressions")
        #expect(talking.icon == .chat)
        let basics = try row("l-basics-1")
        #expect(basics.title == "The Basics")
        #expect(basics.countLabel == "11 questions")
        #expect(basics.icon == .target)
        #expect(try row("l-basics-verbs").title == "Build Simple Sentences")
        #expect(try row("l-basics-verbs").countLabel == "5 questions")
        #expect(try row("l-basics-polite").title == "Essential Expressions")
        #expect(try row("l-basics-polite").countLabel == "6 questions")
        let stored = menu.categories.flatMap(\.lessons).first { $0.id.rawValue == "l-c5-quiz-4" }
        #expect(stored?.title == "Practice: I miss my family")
        #expect(try row("l-c5-quiz-4").title == "I miss my family")
        #expect(try row("l-c5-quiz-4").id.rawValue == "l-c5-quiz-4")
    }

    @Test func previewCountsMatchTheCourse() throws {
        let menu = try releasedMenu()
        let rows = Dictionary(uniqueKeysWithValues: menu.categories.flatMap { category in
            category.overview.sections.flatMap(\.rows).map { ($0.id, $0) }
        })
        for section in CategoryOverview.previewEveryStatus.sections {
            for preview in section.rows {
                let live = try #require(rows[preview.id])
                #expect(live.title == preview.title)
                #expect(live.countLabel == preview.countLabel)
                #expect(live.icon == preview.icon)
            }
        }
        #expect(CategoryOverview.previewEveryStatus.progressLabel == "1 of 3 quizzes completed")
        #expect(CategoryOverview.previewEveryStatus.subtitle == "Start speaking Pashto")
    }

    @Test func progressCountsOnlyFinishedQuizzes() {
        let overview = CategoryOverview.make(
            title: "The basics",
            subtitle: "Start speaking Pashto",
            lessons: [
                input("l-learn", "Learn one", .learn, .done),
                input("l-phrases", "Phrases", .phrases, .done),
                input("l-done", "Practice: Done", .practice, .done),
                input("l-review", "Practice: Review", .practice, .done),
                input("l-open", "Practice: Open", .practice, .started),
                input("l-new", "Practice: New", .practice, .notStarted),
            ],
            cards: [ReviewCard.introduced(itemID: itemID("e-review-w"), on: today)],
            today: today
        )
        #expect(overview.title == "The Basics")
        #expect(overview.progressLabel == "2 of 4 quizzes completed")
        #expect(overview.totalQuizzes == 4)
        #expect(overview.completedQuizzes == 2)
        let review = overview.sections.flatMap(\.rows).first { $0.id.rawValue == "l-review" }
        #expect(review?.status == .needsReview)
        #expect(review?.title == "Review")
        let open = overview.sections.flatMap(\.rows).first { $0.id.rawValue == "l-open" }
        #expect(open?.status == .inProgress)
        #expect(overview.sections.map(\.kind) == [.learn, .phrases, .practice])
        #expect(overview.fraction == 0.5)
    }

    @Test func needsReviewRequiresAFinishedLessonAndAWordDueToday() {
        let word = itemID("e-za-yam")
        let other = itemID("e-ho")
        let due = ReviewCard.introduced(itemID: word, on: today)
        #expect(CategoryLessonStatus.resolve(study: .done, wordIDs: [word], cards: [due], on: today) == .needsReview)
        #expect(CategoryLessonStatus.resolve(study: .started, wordIDs: [word], cards: [due], on: today) == .inProgress)
        #expect(CategoryLessonStatus.resolve(study: .notStarted, wordIDs: [word], cards: [due], on: today) == .notStarted)
        #expect(CategoryLessonStatus.resolve(study: .done, wordIDs: [word], cards: [], on: today) == .completed)
        #expect(CategoryLessonStatus.resolve(study: .done, wordIDs: [word], cards: [due], on: nil) == .completed)
        let overdue = card(word, due: today.adding(days: -4), reviewed: today.adding(days: -10), state: .active)
        #expect(CategoryLessonStatus.isDue(wordIDs: [word], cards: [overdue], on: today))
        let reviewed = card(word, due: today, reviewed: today, state: .active)
        #expect(!CategoryLessonStatus.isDue(wordIDs: [word], cards: [reviewed], on: today))
        let later = card(word, due: today.adding(days: 2), reviewed: nil, state: .active)
        #expect(!CategoryLessonStatus.isDue(wordIDs: [word], cards: [later], on: today))
        let paused = card(word, due: today, reviewed: nil, state: .paused)
        #expect(!CategoryLessonStatus.isDue(wordIDs: [word], cards: [paused], on: today))
        #expect(!CategoryLessonStatus.isDue(wordIDs: [other], cards: [due], on: today))
        #expect(CategoryLessonStatus.resolve(study: .done, wordIDs: [word], cards: [overdue], on: today) == .needsReview)
        #expect(CategoryLessonStatus.resolve(study: .done, wordIDs: [word], cards: [reviewed], on: today) == .completed)
    }

    @Test func aFinishedLessonNeedsReviewWhenOneOfItsWordsIsDue() throws {
        let course = try loadOverviewCourse()
        let lesson = try #require(course.bundle.units.flatMap(\.lessons).first { $0.id.rawValue == "l-basics-learn-polite" })
        let words = lesson.items.filter { $0.role != .soundExample }.map(\.item)
        let learned = Set(words)
        let due = ReviewCard.introduced(itemID: words[0], on: today)
        let listed = RootLessonSession.lessons(in: course.bundle, releasedUnitIDs: course.releasedUnitIDs)
        let menu = MainMenu.make(
            in: course.bundle,
            releasedUnitIDs: course.releasedUnitIDs,
            finishedLessonIDs: [],
            listedLessons: listed,
            learnedItemIDs: learned,
            reviewCards: [due],
            today: today
        )
        let row = try #require(menu.categories.flatMap { $0.overview.sections.flatMap(\.rows) }.first {
            $0.id == lesson.id
        })
        #expect(row.status == .needsReview)
        let stored = try #require(menu.categories.flatMap(\.lessons).first { $0.id == lesson.id })
        #expect(stored.title == "Yes, no and polite words")
        #expect(stored.status == .done)

        let fresh = MainMenu.make(
            in: course.bundle,
            releasedUnitIDs: course.releasedUnitIDs,
            finishedLessonIDs: [],
            listedLessons: listed,
            reviewCards: [due],
            today: today
        )
        let untouched = try #require(fresh.categories.flatMap { $0.overview.sections.flatMap(\.rows) }.first {
            $0.id == lesson.id
        })
        #expect(untouched.status == .notStarted)
    }

    @Test func levelTwoCategoriesStayVisibleUnderTheirHeading() throws {
        let menu = try releasedMenu()
        let sections = HomeCategoryGrouping.sections(in: menu.categories)
        #expect(sections.map(\.heading) == [nil, "Level 2"])
        #expect(sections.flatMap(\.categories).map(\.id) == menu.categories.map(\.id))
        let level2 = sections[1].categories
        #expect(level2.map(\.title) == [
            "Daily Routine",
            "Home & Household",
            "Shopping & Money",
            "Transportation & Directions",
            "Work & Education",
        ])
        #expect(level2.map(\.id.rawValue) == ["u-cat-11", "u-cat-12", "u-cat-13", "u-cat-14", "u-cat-18"])
        #expect(sections[0].categories.map(\.level) == Array(repeating: 1, count: 10))
        let food = try #require(menu.categories.first { $0.categoryNumber == 9 })
        #expect(food.overview.subtitle == "Order, eat and drink")
        #expect(food.overview.title == "Food & Drinks")
    }

    @Test func theOverviewViewWrapsAndUsesTheV2Colours() throws {
        let root = overviewRoot()
        let source = try String(contentsOf: root.appendingPathComponent("PashtoApp/ContentView.swift"), encoding: .utf8)
        let start = try #require(source.range(of: "// category-overview-views\n"))
        let end = try #require(source.range(of: "// category-overview-views-end"))
        let region = String(source[start.lowerBound..<end.lowerBound])
        #expect(region.contains("ViewThatFits"))
        #expect(region.contains("accessibilityReduceMotion"))
        #expect(region.contains("0x1F7A57"))
        #expect(region.contains("0x8A5A12"))
        #expect(region.contains("0x636F82"))
        #expect(region.contains("0x101625"))
        #expect(region.contains("0x8EADF5"))
        #expect(!region.contains("lineLimit"))
        #expect(!region.contains("minimumScaleFactor"))
        #expect(!region.contains("scaleEffect"))
        let pageStart = try #require(source.range(of: "private func categoryPage"))
        let pageEnd = try #require(source.range(of: "private var categoryKinds"))
        let page = String(source[pageStart.lowerBound..<pageEnd.lowerBound])
        #expect(page.contains("categorySection(kind, in: category, rowsAreIdentifiable: rowsAreIdentifiable)"))
        #expect(page.contains("FamilyWordListView(rows: category.wordList)"))
        #expect(!page.contains("lineLimit"))
        #expect(!page.contains("minimumScaleFactor"))
        let core = try String(
            contentsOf: root.appendingPathComponent("Packages/PashtoCore/Sources/PashtoCore/Quiz/CategoryOverview.swift"),
            encoding: .utf8
        )
        for marker in ["æ", "ø", "å", "Æ", "Ø", "Å", "Bekreftet"] {
            #expect(!region.contains(marker))
            #expect(!core.contains(marker))
        }
    }

    private func releasedMenu() throws -> MainMenu {
        let course = try loadOverviewCourse()
        return MainMenu.make(
            in: course.bundle,
            releasedUnitIDs: course.releasedUnitIDs,
            finishedLessonIDs: [],
            listedLessons: RootLessonSession.lessons(in: course.bundle, releasedUnitIDs: course.releasedUnitIDs)
        )
    }

    private func input(_ raw: String, _ title: String, _ kind: LessonKind, _ status: LessonStudyStatus) -> CategoryOverview.LessonInput {
        let word = "e-" + String(raw.dropFirst(2)) + "-w"
        return CategoryOverview.LessonInput(
            id: lessonID(raw),
            storedTitle: title,
            kind: kind,
            status: status,
            pieces: [piece(word, .word, kind == .practice ? .introduce : .present, "hello")]
        )
    }

    private func piece(_ raw: String, _ kind: ContentKind, _ role: LessonItemRole, _ english: String?) -> LessonCountPiece {
        LessonCountPiece(id: itemID(raw), kind: kind, role: role, english: english)
    }

    private func card(_ id: ItemID, due: LocalDay, reviewed: LocalDay?, state: ReviewCardState) -> ReviewCard {
        ReviewCard(
            itemID: id,
            easeFactor: ReviewCard.initialEaseFactor,
            intervalDays: 1,
            repetitions: 1,
            lapses: 0,
            dueDay: due,
            lastReviewedDay: reviewed,
            createdDay: today.adding(days: -10),
            state: state,
            source: .lesson
        )
    }
}

private func loadOverviewCourse() throws -> BundledCourse {
    let root = overviewRoot()
    let content = try Data(contentsOf: root.appendingPathComponent("content/content.json"))
    let release = try Data(contentsOf: root.appendingPathComponent("content/release-units.json"))
    guard case .ready(let course) = BundledCourseLoader.load(content: content, releaseUnits: release) else {
        Issue.record("The bundled course did not decode")
        throw OverviewTestError.missing
    }
    return course
}

private func overviewRoot() -> URL {
    URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .deletingLastPathComponent()
}

private enum OverviewTestError: Error {
    case missing
}

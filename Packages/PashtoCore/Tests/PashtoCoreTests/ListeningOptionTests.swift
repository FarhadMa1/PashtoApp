import Foundation
import Testing
@testable import PashtoCore

/// Listening questions play the Pashto and offer English meanings.
/// Two options with the same Pashto would both be correct.
struct ListeningOptionTests {
    @Test func listeningQuestionsNeverOfferTwoOptionsWithTheSamePashto() throws {
        let bus = makeItem(
            "e-bas",
            pashto: "بس",
            translit: "bas",
            pronunciation: "bas",
            en: "Bus"
        )
        let enough = makeItem(
            "e-bas-2",
            pashto: "بس",
            translit: "bas",
            pronunciation: "bas",
            en: "Enough"
        )
        let taxi = makeItem(
            "e-tak-see",
            pashto: "ټکسي",
            translit: "ṭaksí",
            pronunciation: "tak-SEE",
            en: "Taxi"
        )
        let road = makeItem(
            "e-sa-rak",
            pashto: "سړک",
            translit: "saṛák",
            pronunciation: "sa-RAK",
            en: "Road"
        )
        let items = [taxi, bus, enough, road]
        let lesson = Lesson(
            id: lessonID("l-listen"),
            title: "Listen",
            items: items.map { LessonItemRef(item: $0.id, role: .introduce) }
        )
        let bundle = makeBundle(
            items: items,
            units: [CourseUnit(id: unitID("u-listen"), track: "main", title: "Listen", lessons: [lesson])]
        )
        let context = QuizContext(bundle: bundle, seenLessonIDs: [lesson.id])
        let byID = Dictionary(uniqueKeysWithValues: items.map { ($0.id, $0) })

        var sawQuestion = false
        for seed in UInt64(1)...8 {
            var rng = SplitMix64(seed: seed)
            let task = try #require(
                PashtoToEnglishChoice().makeTask(for: taxi, in: context, using: &rng),
                "seed \(seed) built no listening question"
            )
            sawQuestion = true
            #expect(task.kind == .meaningPashtoToEnglish)
            let ids = Set(task.options.map(\.itemID.rawValue))
            #expect(!ids.isSuperset(of: ["e-bas", "e-bas-2"]), "seed \(seed) offered Bus and Enough together")
            try expectUniquePashto(task, items: byID)
        }
        #expect(sawQuestion)

        try expectCourseListeningQuestionsKeepUniquePashto()
    }

    private func expectCourseListeningQuestionsKeepUniquePashto() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let content = try Data(contentsOf: root.appendingPathComponent("content/content.json"))
        let release = try Data(contentsOf: root.appendingPathComponent("content/release-units.json"))
        guard case .ready(let course) = BundledCourseLoader.load(content: content, releaseUnits: release) else {
            Issue.record("The bundled course did not decode")
            return
        }
        var items: [ItemID: ContentItem] = [:]
        for item in course.bundle.items where items[item.id] == nil {
            items[item.id] = item
        }
        var seen: [LessonID] = []
        var sawBus = false
        var sawEnough = false
        var rng = SplitMix64(seed: 1)
        for lesson in course.bundle.units.flatMap(\.lessons) {
            seen.append(lesson.id)
            let session = LessonSessionBuilder.build(
                for: lesson.id,
                in: course.bundle,
                seenLessonIDs: seen,
                maxQuestions: nil,
                releasedUnitIDs: course.releasedUnitIDs,
                using: &rng
            )
            for task in session.tasks {
                guard case .choice(let quiz) = task.payload, quiz.kind == .meaningPashtoToEnglish else { continue }
                let ids = Set(quiz.options.map(\.itemID.rawValue))
                if ids.contains("e-bas") { sawBus = true }
                if ids.contains("e-bas-2") { sawEnough = true }
                #expect(!ids.isSuperset(of: ["e-bas", "e-bas-2"]), "\(lesson.id.rawValue) offered Bus and Enough together")
                try expectUniquePashto(quiz, items: items)
            }
        }
        #expect(sawBus)
        #expect(sawEnough)
    }

    private func expectUniquePashto(_ task: QuizTask, items: [ItemID: ContentItem]) throws {
        var seen: [String] = []
        for option in task.options {
            let item = try #require(items[option.itemID])
            let key = Normalization.nfc(item.pashto)
            #expect(!seen.contains(key), "\(task.targetID.rawValue) repeats \(item.pashto)")
            seen.append(key)
        }
    }
}

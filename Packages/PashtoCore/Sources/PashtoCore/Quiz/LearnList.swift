import Foundation

/// One row on a learn lesson's word list.
///
/// `pronunciation` is the stored field, capitals included. The screen draws
/// that field with `PronunciationText`. `displayedPronunciation` is the same
/// lowercase line, with U+2011 in place of an ASCII hyphen so a check can
/// read the letters without the weight. `picture` is nil when this unit does
/// not show one. The taxi picture is Town only, so Travel's taxi row has none.
public struct LearnListRow: Equatable, Sendable {
    public let itemID: ItemID
    public let english: String
    public let pronunciation: String
    public let pashto: String
    /// True when a bundled clip exists for this item. The screen plays it only after a tap.
    public let showsPlayButton: Bool
    public let picture: FamilyPictures.Picture?
    /// Trimmed pronunciation note. Nil when the item has none.
    public let pronunciationNote: String?
    /// Trimmed usage. Nil when the item has none.
    public let usage: String?

    public init(
        itemID: ItemID,
        english: String,
        pronunciation: String,
        pashto: String,
        showsPlayButton: Bool,
        picture: FamilyPictures.Picture?,
        pronunciationNote: String? = nil,
        usage: String? = nil
    ) {
        self.itemID = itemID
        self.english = english
        self.pronunciation = pronunciation
        self.pashto = pashto
        self.showsPlayButton = showsPlayButton
        self.picture = picture
        self.pronunciationNote = pronunciationNote
        self.usage = usage
    }

    /// Lowercase display line. Capitals stay on `pronunciation`.
    public var displayedPronunciation: String {
        LearnListPronunciation.display(pronunciation)
    }
}

/// Display form of a stored pronunciation.
///
/// Letters are lowercase. An ASCII hyphen becomes U+2011. Stress is a weight
/// on the screen, not a capital in this string.
public enum LearnListPronunciation {
    public static let nonBreakingHyphen: Character = PronunciationDisplay.nonBreakingHyphen

    public static func display(_ stored: String) -> String {
        PronunciationDisplay.displayText(stored: stored)
    }

    /// ASCII hyphens in place of display hyphens. Capitals are not restored.
    public static func stored(fromDisplayed displayed: String) -> String {
        String(displayed.map { character in
            character == nonBreakingHyphen ? "-" : character
        })
    }
}

/// The words of one learn lesson, in lesson order.
///
/// Phrases and practice return nil. `completedCount` is how many of these
/// words a finished practice lesson introduces. Opening the list does not
/// change that count and does not finish the lesson.
public struct LearnList: Equatable, Sendable {
    public let lessonID: LessonID
    public let unitID: UnitID
    public let title: String
    public let rows: [LearnListRow]
    public let completedCount: Int
    /// The unit's first practice lesson. Nil when the unit has none.
    public let practiceLessonID: LessonID?
    /// Card color. Comes from the lesson's category, never from the unit id.
    public let colorFamily: String

    public init(
        lessonID: LessonID,
        unitID: UnitID,
        title: String,
        rows: [LearnListRow],
        completedCount: Int,
        practiceLessonID: LessonID?,
        colorFamily: String = "lapis"
    ) {
        self.lessonID = lessonID
        self.unitID = unitID
        self.title = title
        self.rows = rows
        self.completedCount = completedCount
        self.practiceLessonID = practiceLessonID
        self.colorFamily = colorFamily
    }

    public var wordCount: Int { rows.count }

    /// `3 of 7 words`. The noun stays `words` for every count.
    public var countLabel: String {
        ModuleCopy.wordsCount(completed: completedCount, total: wordCount)
    }

    /// Looking at the list. The completed count stays where it was.
    public func viewed() -> LearnList { self }

    /// Rows for a learn lesson. Nil for phrases, practice, and an unknown id.
    ///
    /// `audioItemIDs` are the items that have a bundled clip. A finished
    /// learn lesson id does not raise `completedCount`. Only a finished
    /// practice lesson that introduces the word does.
    ///
    /// `learnedItemIDs` counts the row when that item is learned, including
    /// an item that moved from another lesson. When it is nil, a finished
    /// practice lesson id is what counts the word.
    public static func make(
        for lessonID: LessonID,
        in bundle: ContentBundle,
        finishedLessonIDs: Set<LessonID>,
        audioItemIDs: Set<ItemID>,
        learnedItemIDs: Set<ItemID>? = nil
    ) -> LearnList? {
        guard let found = StudyCourse.lesson(lessonID, in: bundle) else { return nil }
        guard found.lesson.kind == .learn else { return nil }
        var itemsByID: [ItemID: ContentItem] = [:]
        for item in bundle.items where itemsByID[item.id] == nil {
            itemsByID[item.id] = item
        }
        let introduced = introducedByFinishedPractice(in: bundle, finishedLessonIDs: finishedLessonIDs)
        var rows: [LearnListRow] = []
        for reference in found.lesson.items where reference.role == .present {
            guard let item = itemsByID[reference.item] else { continue }
            let english = item.en?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let detail = WordDetailContent(pronunciationNote: item.pronunciationNote, usage: item.usage)
            rows.append(LearnListRow(
                itemID: item.id,
                english: english,
                pronunciation: item.pronunciation,
                pashto: item.pashto,
                showsPlayButton: audioItemIDs.contains(item.id),
                picture: FamilyPictures.picture(
                    for: item.id,
                    english: item.en,
                    lessonKind: .learn,
                    unitID: found.unit.id
                ),
                pronunciationNote: detail.pronunciationNote,
                usage: detail.usage
            ))
        }
        guard !rows.isEmpty else { return nil }
        let completed = rows.reduce(into: 0) { count, row in
            if let learnedItemIDs {
                if learnedItemIDs.contains(row.itemID) { count += 1 }
            } else if introduced.contains(row.itemID) {
                count += 1
            }
        }
        let family = bundle.categories.first { $0.number == found.lesson.categoryNumber }?.colorFamily ?? "lapis"
        return LearnList(
            lessonID: found.lesson.id,
            unitID: found.unit.id,
            title: found.lesson.title,
            rows: rows,
            completedCount: completed,
            practiceLessonID: StudyCourse.firstPracticeLesson(for: found.lesson.id, in: bundle),
            colorFamily: family
        )
    }

    /// Item ids introduced by a finished practice lesson. Learn and phrases add nothing.
    private static func introducedByFinishedPractice(
        in bundle: ContentBundle,
        finishedLessonIDs: Set<LessonID>
    ) -> Set<ItemID> {
        var ids: Set<ItemID> = []
        for unit in bundle.units {
            for lesson in unit.lessons where lesson.kind == .practice && finishedLessonIDs.contains(lesson.id) {
                for reference in lesson.items where reference.role == .introduce {
                    ids.insert(reference.item)
                }
            }
        }
        return ids
    }
}

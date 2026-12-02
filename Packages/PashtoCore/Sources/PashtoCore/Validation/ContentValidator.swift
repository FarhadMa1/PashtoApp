import Foundation

/// Checks a decoded content bundle.
///
/// Every problem is returned. The check does not stop at the first one.
/// `validate(_:mode:)` uses `PashtoStressRule`. Pass `stress` to run a different rule.
///
/// Release-unit membership, lesson size, and a warning for audio in v1.0 are not checked.
/// The content tool owns those gates.
/// A `soundExample` must point at an item introduced in exactly one later unit.
/// Letters are introduced through `letters`. U+0640 is allowed only in letter `forms`.
/// A learn or phrases lesson only shows cards. Learn shows a word or a phrase.
/// Phrases shows a phrase. The item is introduced by exactly one practice lesson
/// in the course. The lesson has no letters and no quiz.
public enum ContentValidator {
    public static func validate(_ bundle: ContentBundle, mode: ValidationMode) -> [ValidationIssue] {
        validate(bundle, mode: mode, stress: PashtoStressRule())
    }

    public static func validate<Rule: StressRule>(
        _ bundle: ContentBundle,
        mode: ValidationMode,
        stress: Rule
    ) -> [ValidationIssue] {
        // Release-unit membership and lesson size are not applied in either mode.
        switch mode {
        case .authoring, .release:
            break
        }

        var report = Report()
        if bundle.variant != ContentBundle.kabulVariant {
            report.add(.error, id: nil, field: "variant", "variant must be \(ContentBundle.kabulVariant).")
        }
        report.add(contentsOf: difficultCharacterIssues(bundle.romanization.difficultCharacters))
        report.add(contentsOf: stress.unstressedListIssues(
            bundle.romanization.unstressedWords,
            tableTransliterations: bundle.romanization.table.map(\.translit)
        ))

        var itemsByID: [String: ContentItem] = [:]
        for item in bundle.items where itemsByID[item.id.rawValue] == nil {
            itemsByID[item.id.rawValue] = item
        }
        let known = Set(itemsByID.keys)
        var seenItemIDs: Set<String> = []
        var meanings: [Meaning: String] = [:]
        var firstResponse: [String: String] = [:]
        for item in bundle.items {
            let id = item.id.rawValue
            if !seenItemIDs.insert(id).inserted {
                report.add(.error, id: id, field: "id", "Item \(id) is duplicated.")
            }
            checkItem(item, bundle: bundle, stress: stress, report: &report)
            checkExampleID(item, itemsByID: itemsByID, report: &report)
            recordMeaning(item, seen: &meanings, report: &report)
            recordResponse(item, known: known, first: &firstResponse, report: &report)
        }

        var introductions: [String: [String]] = [:]
        var regularIntroductions: [String: [String]] = [:]
        var soundExamples: [String: [String]] = [:]
        var seenUnits: Set<String> = []
        var seenLessons: Set<String> = []
        var seenDialogs: Set<String> = []
        let firstUnit = bundle.units.first?.id.rawValue
        for (unitIndex, unit) in bundle.units.enumerated() {
            let unitID = unit.id.rawValue
            if !seenUnits.insert(unitID).inserted {
                report.add(.error, id: unitID, field: "id", "Unit \(unitID) is duplicated.")
            }
            for lesson in unit.lessons {
                let lessonID = lesson.id.rawValue
                if !seenLessons.insert(lessonID).inserted {
                    report.add(.error, id: lessonID, field: "id", "Lesson \(lessonID) is duplicated.")
                }
                let hasTurns = lesson.dialogs.contains { !$0.turns.isEmpty }
                if lesson.items.isEmpty, lesson.letters.isEmpty, !hasTurns {
                    report.add(.error, id: lessonID, field: "items", "Lesson \(lessonID) is empty.")
                }
                var lessonItems: [String] = []
                for ref in lesson.items {
                    let itemID = ref.item.rawValue
                    lessonItems.append(itemID)
                    if !known.contains(itemID) {
                        report.add(.error, id: itemID, field: "items", "Lesson \(lessonID) references \(itemID), which does not exist.")
                    }
                    switch ref.role {
                    case .introduce:
                        if lesson.kind == .practice {
                            introductions[itemID, default: []].append(lessonID)
                            if unitIndex > 0 {
                                regularIntroductions[itemID, default: []].append(lessonID)
                            }
                        } else {
                            report.add(
                                .error,
                                id: lessonID,
                                field: "role",
                                "\(lessonID) is \(lesson.kind.rawValue) and cannot introduce \(itemID)."
                            )
                        }
                    case .present:
                        if lesson.kind == .practice {
                            report.add(
                                .error,
                                id: lessonID,
                                field: "role",
                                "\(lessonID) is practice and cannot present \(itemID)."
                            )
                        }
                    case .soundExample:
                        if lesson.kind != .practice {
                            report.add(
                                .error,
                                id: lessonID,
                                field: "role",
                                "\(lessonID) is \(lesson.kind.rawValue) and cannot use a sound example."
                            )
                        }
                        soundExamples[itemID, default: []].append(lessonID)
                        if unitIndex != 0 {
                            let allowed = firstUnit ?? "(none)"
                            report.add(
                                .error,
                                id: itemID,
                                field: "role",
                                "soundExample \(itemID) is in \(unitID). It is only allowed in the first unit (\(allowed))."
                            )
                        }
                        if Text.isBlank(ref.sound) {
                            report.add(.error, id: itemID, field: "sound", "soundExample \(itemID) needs a sound.")
                        }
                    }
                }
                for letter in lesson.letters {
                    let itemID = letter.rawValue
                    lessonItems.append(itemID)
                    if !known.contains(itemID) {
                        report.add(.error, id: itemID, field: "letters", "Lesson \(lessonID) lists letter \(itemID), which does not exist.")
                    } else if itemsByID[itemID]?.kind != .letter {
                        report.add(.error, id: itemID, field: "letters", "\(itemID) is listed in letters but its kind is \(itemsByID[itemID]?.kind.rawValue ?? "unknown").")
                    }
                    if lesson.kind == .practice {
                        introductions[itemID, default: []].append(lessonID)
                        if unitIndex > 0 {
                            regularIntroductions[itemID, default: []].append(lessonID)
                        }
                    } else {
                        report.add(
                            .error,
                            id: lessonID,
                            field: "letters",
                            "\(lessonID) is \(lesson.kind.rawValue) and cannot list letters."
                        )
                    }
                }
                for dialog in lesson.dialogs {
                    let dialogID = dialog.id.rawValue
                    if !seenDialogs.insert(dialogID).inserted {
                        report.add(.error, id: dialogID, field: "id", "Dialog \(dialogID) is duplicated.")
                    }
                    for turn in dialog.turns {
                        let itemID = turn.item.rawValue
                        lessonItems.append(itemID)
                        if !known.contains(itemID) {
                            report.add(
                                .error,
                                id: itemID,
                                field: "turns",
                                "Dialog \(dialogID) in \(lessonID) references \(itemID), which does not exist."
                            )
                        }
                    }
                }
                checkLessonMeanings(lessonItems, lessonID: lessonID, itemsByID: itemsByID, report: &report)
            }
        }

        for item in bundle.items {
            let id = item.id.rawValue
            let intros = introductions[id] ?? []
            let regular = regularIntroductions[id] ?? []
            let isSoundExample = !(soundExamples[id] ?? []).isEmpty
            if isSoundExample {
                // Unit 0 is the sounds unit. A regular lesson is a later unit.
                if regular.count != 1 {
                    if regular.isEmpty {
                        report.add(.error, id: id, field: "role", "\(id) is not introduced in a lesson.")
                    } else {
                        report.add(
                            .error,
                            id: id,
                            field: "role",
                            "\(id) is introduced in \(regular.joined(separator: ", ")). An item is introduced once."
                        )
                    }
                } else if intros.count != regular.count {
                    report.add(
                        .error,
                        id: id,
                        field: "role",
                        "\(id) is introduced in \(intros.joined(separator: ", ")). An item is introduced once."
                    )
                }
            } else if intros.count > 1 {
                report.add(
                    .error,
                    id: id,
                    field: "role",
                    "\(id) is introduced in \(intros.joined(separator: ", ")). An item is introduced once."
                )
            } else if intros.isEmpty {
                report.add(.error, id: id, field: "role", "\(id) is not introduced in a lesson.")
            }
        }

        checkStudyLessons(bundle, introductions: introductions, itemsByID: itemsByID, report: &report)
        report.add(contentsOf: slashReviews(in: bundle))
        for group in bundle.nonDistractorGroups {
            for item in group where !known.contains(item.rawValue) {
                report.add(
                    .error,
                    id: item.rawValue,
                    field: "nonDistractorGroups",
                    "nonDistractorGroups references \(item.rawValue), which does not exist."
                )
            }
        }
        return report.issues
    }

    /// Learn lists words or phrases. Phrases lists phrases. Both only show items
    /// exactly one practice lesson introduces. Neither has letters or a dialog.
    private static func checkStudyLessons(
        _ bundle: ContentBundle,
        introductions: [String: [String]],
        itemsByID: [String: ContentItem],
        report: inout Report
    ) {
        for unit in bundle.units {
            for lesson in unit.lessons where lesson.kind == .learn || lesson.kind == .phrases {
                let lessonID = lesson.id.rawValue
                let kindName = lesson.kind.rawValue
                if !lesson.dialogs.isEmpty {
                    report.add(
                        .error,
                        id: lessonID,
                        field: "dialogs",
                        "\(lessonID) is a \(kindName) lesson and cannot contain a quiz."
                    )
                }
                if lesson.items.isEmpty {
                    report.add(
                        .error,
                        id: lessonID,
                        field: "items",
                        "\(lessonID) is a \(kindName) lesson and has no cards."
                    )
                }
                let allowed: Set<ContentKind> = lesson.kind == .learn ? [.word, .phrase] : [.phrase]
                let expected = lesson.kind == .learn ? "word or phrase" : "phrase"
                for ref in lesson.items where ref.role == .present {
                    let itemID = ref.item.rawValue
                    if ref.sound != nil {
                        report.add(.error, id: itemID, field: "sound", "\(itemID) on \(lessonID) is a card, not a sound example.")
                    }
                    if let item = itemsByID[itemID], !allowed.contains(item.kind) {
                        report.add(
                            .error,
                            id: itemID,
                            field: "kind",
                            "\(itemID) on \(lessonID) is \(item.kind.rawValue). A \(kindName) card must be a \(expected)."
                        )
                    }
                    let practiceIntroductions = introductions[itemID] ?? []
                    if practiceIntroductions.count != 1 {
                        report.add(
                            .error,
                            id: itemID,
                            field: "role",
                            "\(itemID) on \(lessonID) must be introduced by exactly one practice lesson."
                        )
                    }
                }
            }
        }
    }

    private static func checkItem<Rule: StressRule>(
        _ item: ContentItem,
        bundle: ContentBundle,
        stress: Rule,
        report: inout Report
    ) {
        let id = item.id.rawValue
        if Text.isBlank(item.pashto) {
            report.add(.error, id: id, field: "pashto", "pashto is required.")
        } else {
            report.add(contentsOf: PashtoScript.issues(in: item.pashto, id: id, field: "pashto"))
        }
        if Text.isBlank(item.translit) {
            report.add(.error, id: id, field: "translit", "translit is required.")
        } else {
            report.add(contentsOf: TranslitRules.issues(in: item.translit, id: id))
            if item.kind != .letter {
                report.add(contentsOf: stress.issues(
                    in: item.translit,
                    unstressedWords: bundle.romanization.unstressedWords,
                    id: id
                ))
            }
        }
        if Text.isBlank(item.pronunciation) {
            report.add(.error, id: id, field: "pronunciation", "pronunciation is required.")
        } else if !Text.isBlank(item.translit) {
            report.add(contentsOf: PronunciationRules.issues(
                translit: item.translit,
                pronunciation: item.pronunciation,
                id: id,
                syllableCount: { stress.syllableCount(in: $0) },
                requireHyphenWhenMultiSyllable: item.kind != .letter,
                tokenPronunciations: item.tokenPronunciations,
                pashto: item.pashto
            ))
        }
        if Text.isBlank(item.en) {
            report.add(.error, id: id, field: "en", "en is required.")
        }

        let hits = bundle.romanization.difficultCharacters.filter { character in
            !Text.isBlank(character) && PashtoScript.containsSequence(character, in: item.pashto)
        }
        // ق stays on the difficult-character list. The approved learner notes
        // have no ق sentence, so a word whose only difficult character is ق
        // does not need a pronunciation note. Any other difficult character does.
        let needsNote = hits.contains { character in
            if character == "ق" { return false }
            // څ pronounced "chi" (chi-shay) is not the ts of cats.
            if character == "څ", item.pronunciation.lowercased().contains("chi") { return false }
            return true
        }
        if let verified = item.verified, verified != (item.verification.status == .verified) {
            report.add(.error, id: id, field: "verified", "verified must match verification.status.")
        }
        if let quizKind = item.quizKind, quizKind != .word, quizKind != .phrase {
            report.add(.error, id: id, field: "quizKind", "quizKind is word or phrase.")
        }
        if needsNote, Text.isBlank(item.pronunciationNote) {
            report.add(
                .error,
                id: id,
                field: "pronunciationNote",
                "pronunciationNote is required because pashto contains \(hits.joined(separator: ", "))."
            )
        }

        if item.kind == .letter {
            checkLetterFields(item, report: &report)
        } else {
            if item.name != nil {
                report.add(.error, id: id, field: "name", "name is only used on letters.")
            }
            if item.forms != nil {
                report.add(.error, id: id, field: "forms", "forms is only used on letters.")
            }
            if item.sound != nil {
                report.add(.error, id: id, field: "sound", "sound is only used on letters.")
            }
            if item.contrastHint != nil {
                report.add(.error, id: id, field: "contrastHint", "contrastHint is only used on letters.")
            }
            report.add(contentsOf: TokenRules.issues(for: item))
        }

        if item.verification.status == .verified {
            if Text.isBlank(item.verification.checkedBy) {
                report.add(.error, id: id, field: "verification.checkedBy", "verified items need a non-empty checkedBy.")
            }
            if !ISO8601Date.isValid(item.verification.checkedOn ?? "") {
                report.add(.error, id: id, field: "verification.checkedOn", "verified items need a valid ISO-8601 date in checkedOn.")
            }
        }
    }

    /// `exampleId` points at a phrase in this bundle. An unknown id is an error.
    /// A blank value is an error. A missing key is allowed. v1 does not draw the phrase.
    private static func checkExampleID(
        _ item: ContentItem,
        itemsByID: [String: ContentItem],
        report: inout Report
    ) {
        guard let raw = item.exampleId else { return }
        let id = item.id.rawValue
        let example = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if example.isEmpty {
            report.add(.error, id: id, field: "exampleId", "exampleId is empty.")
            return
        }
        guard let target = itemsByID[example] else {
            report.add(.error, id: id, field: "exampleId", "exampleId \(example) does not exist.")
            return
        }
        if target.kind != .phrase {
            report.add(.error, id: id, field: "exampleId", "exampleId \(example) is not a phrase.")
        }
    }

    private static func checkLetterFields(_ item: ContentItem, report: inout Report) {
        let id = item.id.rawValue
        if Text.isBlank(item.name) {
            report.add(.error, id: id, field: "name", "name is required on a letter.")
        } else if let name = item.name {
            report.add(contentsOf: PashtoScript.issues(in: name, id: id, field: "name"))
        }
        if let forms = item.forms {
            let parts = [
                ("forms.isolated", forms.isolated),
                ("forms.initial", forms.initial),
                ("forms.medial", forms.medial),
                ("forms.final", forms.final),
            ]
            for (field, value) in parts {
                if Text.isBlank(value) {
                    report.add(.error, id: id, field: field, "\(field) is required on a letter.")
                } else {
                    report.add(contentsOf: PashtoScript.issues(in: value, id: id, field: field, allowTatweel: true))
                }
            }
        } else {
            report.add(.error, id: id, field: "forms", "forms is required on a letter.")
        }
        if Text.isBlank(item.sound) {
            report.add(.error, id: id, field: "sound", "sound is required on a letter.")
        }
        if let hint = item.contrastHint {
            if Text.isBlank(hint) {
                report.add(.error, id: id, field: "contrastHint", "contrastHint is empty.")
            } else if let expected = LetterContrasts.entry(matching: item.pashto)?.hint, hint != expected {
                report.add(.error, id: id, field: "contrastHint", "contrastHint must be \"\(expected)\".")
            }
        }
        if item.tokens != nil {
            report.add(.error, id: id, field: "tokens", "tokens are only used on words and phrases.")
        }
        if item.tokenPronunciations != nil {
            report.add(.error, id: id, field: "tokenPronunciations", "tokenPronunciations are only used on words and phrases.")
        }
        if item.acceptedOrders != nil {
            report.add(.error, id: id, field: "acceptedOrders", "acceptedOrders is only used on words and phrases.")
        }
        if item.responseTo != nil {
            report.add(.error, id: id, field: "responseTo", "responseTo is only used on words and phrases.")
        }
    }

    private static func recordMeaning(_ item: ContentItem, seen: inout [Meaning: String], report: inout Report) {
        let meaning = Meaning(
            pashto: Normalization.nfc(item.pashto),
            en: Normalization.comparisonKey(item.en ?? ""),
            usage: Normalization.comparisonKey(item.usage ?? "")
        )
        let id = item.id.rawValue
        if let first = seen[meaning] {
            report.add(.error, id: id, field: "pashto", "pashto, en, and usage match \(first).")
        } else {
            seen[meaning] = id
        }
    }

    private static func recordResponse(
        _ item: ContentItem,
        known: Set<String>,
        first: inout [String: String],
        report: inout Report
    ) {
        guard item.kind != .letter, let target = item.responseTo else { return }
        let id = item.id.rawValue
        if !known.contains(target.rawValue) {
            report.add(.error, id: id, field: "responseTo", "responseTo \(target.rawValue) does not exist.")
        }
        let key = target.rawValue + "\n" + Normalization.comparisonKey(item.usage ?? "")
        if let earlier = first[key] {
            report.add(
                .error,
                id: id,
                field: "responseTo",
                "responseTo \(target.rawValue) and usage match \(earlier). usage must distinguish the answers."
            )
        } else {
            first[key] = id
        }
    }

    private static func checkLessonMeanings(
        _ itemIDs: [String],
        lessonID: String,
        itemsByID: [String: ContentItem],
        report: inout Report
    ) {
        var seenIDs: Set<String> = []
        var seenKeys: [String: String] = [:]
        for itemID in itemIDs {
            guard seenIDs.insert(itemID).inserted, let item = itemsByID[itemID] else { continue }
            guard let en = item.en, !Text.isBlank(en) else { continue }
            let key = Normalization.comparisonKey(en) + "\n" + Normalization.comparisonKey(item.usage ?? "")
            if let first = seenKeys[key] {
                report.add(.error, id: itemID, field: "en", "en and usage match \(first) in \(lessonID).")
            } else {
                seenKeys[key] = itemID
            }
        }
    }

    private static func slashReviews(in bundle: ContentBundle) -> [ValidationIssue] {
        var issues: [ValidationIssue] = []
        for item in bundle.items {
            guard let en = item.en, en.contains("/") else { continue }
            let segments = en.split(separator: "/").map { segment -> String in
                Normalization.comparisonKey(trim(String(segment)))
            }.filter { !$0.isEmpty }
            guard !segments.isEmpty else { continue }
            for other in bundle.items where other.id != item.id {
                guard let otherEn = other.en, !Text.isBlank(otherEn) else { continue }
                let otherKey = Normalization.comparisonKey(otherEn)
                guard segments.contains(otherKey) else { continue }
                guard !sharesGroup(item.id, other.id, bundle.nonDistractorGroups) else { continue }
                issues.append(ValidationIssue(
                    id: item.id.rawValue,
                    field: "en",
                    message: "en \"\(en)\" overlaps \(other.id.rawValue) (\"\(otherEn)\"), and they are not in the same nonDistractorGroup.",
                    severity: .review
                ))
            }
        }
        return issues
    }

    private static func sharesGroup(_ lhs: ItemID, _ rhs: ItemID, _ groups: [[ItemID]]) -> Bool {
        for group in groups where group.contains(lhs) && group.contains(rhs) {
            return true
        }
        return false
    }

    private static func difficultCharacterIssues(_ characters: [String]) -> [ValidationIssue] {
        var issues: [ValidationIssue] = []
        var seen: [String] = []
        for character in characters {
            if Text.isBlank(character) {
                issues.append(ValidationIssue(
                    id: nil,
                    field: "difficultCharacters",
                    message: "difficultCharacters contains an empty entry.",
                    severity: .error
                ))
                continue
            }
            let scalars = Normalization.unicodeScalars(Normalization.nfc(character))
            if scalars.count != 1 {
                issues.append(ValidationIssue(
                    id: nil,
                    field: "difficultCharacters",
                    message: "difficultCharacters entry \"\(character)\" must be one character.",
                    severity: .error
                ))
                continue
            }
            let key = Normalization.nfc(character)
            if seen.contains(key) {
                issues.append(ValidationIssue(
                    id: nil,
                    field: "difficultCharacters",
                    message: "difficultCharacters repeats \(character).",
                    severity: .error
                ))
            } else {
                seen.append(key)
            }
        }
        return issues
    }

    private static func trim(_ text: String) -> String {
        var scalars = Array(text.unicodeScalars)
        while let first = scalars.first, Character(first).isWhitespace {
            scalars.removeFirst()
        }
        while let last = scalars.last, Character(last).isWhitespace {
            scalars.removeLast()
        }
        return String(String.UnicodeScalarView(scalars))
    }

    private struct Meaning: Hashable {
        var pashto: String
        var en: String
        var usage: String
    }

    private struct Report {
        var issues: [ValidationIssue] = []

        mutating func add(_ severity: ValidationSeverity, id: String?, field: String, _ message: String) {
            issues.append(ValidationIssue(id: id, field: field, message: message, severity: severity))
        }

        mutating func add(contentsOf newIssues: [ValidationIssue]) {
            issues.append(contentsOf: newIssues)
        }
    }
}

import Foundation

/// Presentation title for a lesson row.
///
/// Stored titles and lesson ids stay as they are. Progress keys off the id.
public enum LessonDisplayTitle {
    /// Category overview label. Learn, phrases, and practice each have their own names.
    public static func label(id: LessonID, storedTitle: String, kind: LessonKind) -> String {
        if let renamed = renames[id.rawValue] {
            return renamed
        }
        if kind == .practice {
            return strippingPracticePrefix(storedTitle)
        }
        return storedTitle
    }

    /// Quiz row, Continue, and the quiz header. Learn titles are left stored.
    public static func quizLabel(id: LessonID, storedTitle: String) -> String {
        if let renamed = practiceRenames[id.rawValue] {
            return renamed
        }
        return strippingPracticePrefix(storedTitle)
    }

    /// `Practice: I miss my family` becomes `I miss my family`.
    public static func strippingPracticePrefix(_ title: String) -> String {
        let prefix = "Practice:"
        guard title.hasPrefix(prefix) else { return title }
        var rest = title.dropFirst(prefix.count)
        if rest.first == " " {
            rest = rest.dropFirst()
        }
        let trimmed = String(rest)
        return trimmed.isEmpty ? title : trimmed
    }

    private static let practiceRenames: [String: String] = [
        "l-basics-1": "The Basics",
        "l-basics-verbs": "Build Simple Sentences",
        "l-basics-polite": "Essential Expressions",
    ]

    private static let renames: [String: String] = [
        "l-basics-learn-1": "Introducing Yourself",
        "l-basics-learn-polite": "Essential Expressions",
        "l-basics-phrases": "Talking About Yourself",
        "l-basics-1": "The Basics",
        "l-basics-verbs": "Build Simple Sentences",
        "l-basics-polite": "Essential Expressions",
    ]
}

/// How far a category row is, for the overview only.
///
/// Needs review is a completed lesson with at least one of its words due in SM-2 today.
public enum CategoryLessonStatus: String, Equatable, Sendable {
    case notStarted
    case inProgress
    case completed
    case needsReview

    public var title: String {
        switch self {
        case .notStarted: "Not started"
        case .inProgress: "In progress"
        case .completed: "Completed"
        case .needsReview: "Needs review"
        }
    }

    /// `today` nil skips the review rule, so a finished lesson stays completed.
    public static func resolve(
        study: LessonStudyStatus,
        wordIDs: some Sequence<ItemID>,
        cards: [ReviewCard],
        on today: LocalDay?
    ) -> CategoryLessonStatus {
        let completed = study == .done
        if completed, let today, isDue(wordIDs: wordIDs, cards: cards, on: today) {
            return .needsReview
        }
        switch study {
        case .notStarted: return .notStarted
        case .started: return .inProgress
        case .done: return .completed
        }
    }

    /// Active card, due on or before today, and not already reviewed today.
    public static func isDue(
        wordIDs: some Sequence<ItemID>,
        cards: [ReviewCard],
        on today: LocalDay
    ) -> Bool {
        let words = Set(wordIDs)
        return cards.contains { card in
            guard words.contains(card.itemID) else { return false }
            guard card.state == .active else { return false }
            guard card.dueDay <= today else { return false }
            if let reviewed = card.lastReviewedDay, reviewed >= today { return false }
            return true
        }
    }
}

/// One counted item on a lesson row.
public struct LessonCountPiece: Equatable, Sendable {
    public var id: ItemID
    public var kind: ContentKind
    public var role: LessonItemRole
    public var english: String?

    public init(id: ItemID, kind: ContentKind, role: LessonItemRole, english: String?) {
        self.id = id
        self.kind = kind
        self.role = role
        self.english = english
    }
}

/// `8 expressions`, `6 words`, `11 questions`. The noun comes from the items.
public enum LessonCountLabel {
    public enum Noun: Equatable, Sendable {
        case word
        case phrase
        case expression
        case question
    }

    /// Practice counts introduced items as questions.
    /// Learn and phrases count presented items.
    /// A word is a word. A sentence is an expression. A shorter phrase stays a phrase.
    /// Mixed rows use the noun that fits the most items. A tie prefers expression, then phrase, then word.
    public static func label(kind: LessonKind, pieces: [LessonCountPiece]) -> String {
        let counted = countable(kind: kind, pieces: pieces)
        let noun: Noun = kind == .practice ? .question : majority(of: counted)
        return spell(count: counted.count, noun: noun)
    }

    public static func isSentence(_ english: String?) -> Bool {
        guard let english else { return false }
        let text = english.lowercased()
        let starters = [
            "i ", "i'm ", "i’m ", "you ", "he ", "she ", "we ", "they ", "it ", "this ", "that ",
        ]
        if starters.contains(where: { text.hasPrefix($0) }) { return true }
        let verbs: Set<String> = [
            "am", "is", "are", "was", "were", "have", "has", "do", "does",
            "don't", "doesn't", "isn't", "aren't",
        ]
        let words = text.split { character in
            !character.isLetter && character != "'" && character != "’"
        }
        return words.contains { verbs.contains(String($0)) }
    }

    private static func countable(kind: LessonKind, pieces: [LessonCountPiece]) -> [LessonCountPiece] {
        let preferred: LessonItemRole = kind == .practice ? .introduce : .present
        let matched = pieces.filter { $0.role == preferred && $0.kind != .letter }
        if !matched.isEmpty { return matched }
        let fallback = pieces.filter { $0.role != .soundExample && $0.kind != .letter }
        return fallback.isEmpty ? pieces.filter { $0.role != .soundExample } : fallback
    }

    private static func majority(of pieces: [LessonCountPiece]) -> Noun {
        var counts: [Noun: Int] = [.word: 0, .phrase: 0, .expression: 0]
        for piece in pieces {
            counts[classify(piece), default: 0] += 1
        }
        // Equal counts keep the earlier noun: expression, then phrase, then word.
        let order: [Noun] = [.expression, .phrase, .word]
        return order.max { (counts[$0] ?? 0) < (counts[$1] ?? 0) } ?? .expression
    }

    private static func classify(_ piece: LessonCountPiece) -> Noun {
        switch piece.kind {
        case .word, .letter:
            return .word
        case .phrase, .dialogLine:
            return isSentence(piece.english) ? .expression : .phrase
        }
    }

    private static func spell(count: Int, noun: Noun) -> String {
        let word: String
        switch noun {
        case .word: word = count == 1 ? "word" : "words"
        case .phrase: word = count == 1 ? "phrase" : "phrases"
        case .expression: word = count == 1 ? "expression" : "expressions"
        case .question: word = count == 1 ? "question" : "questions"
        }
        return "\(count) \(word)"
    }
}

/// One glyph on a category row. Category color stays on this icon.
public enum CategoryRowIcon: String, Equatable, Sendable {
    case person
    case check
    case chat
    case target
    case bowl
    case cup

    public static func resolve(id: LessonID, kind: LessonKind, title: String) -> CategoryRowIcon {
        if kind == .practice { return .target }
        switch id.rawValue {
        case "l-basics-learn-1": return .person
        case "l-basics-learn-polite": return .check
        case "l-basics-phrases": return .chat
        default: break
        }
        if id.rawValue.contains("drink") { return .cup }
        if kind == .phrases { return .chat }
        let lower = title.lowercased()
        if lower.contains("drink") && !lower.contains("food") { return .cup }
        if lower.contains("food") || id.rawValue.contains("food") { return .bowl }
        if lower.contains("polite") || lower.contains("expression") || lower.contains("yes, no") {
            return .check
        }
        return .person
    }
}

/// The category page: title, quiz progress, and the three sections.
public struct CategoryOverview: Equatable, Sendable {
    public var title: String
    public var subtitle: String
    public var completedQuizzes: Int
    public var totalQuizzes: Int
    public var sections: [Section]

    public init(
        title: String,
        subtitle: String,
        completedQuizzes: Int,
        totalQuizzes: Int,
        sections: [Section]
    ) {
        self.title = title
        self.subtitle = subtitle
        self.completedQuizzes = completedQuizzes
        self.totalQuizzes = totalQuizzes
        self.sections = sections
    }

    /// `1 of 3 quizzes completed`. Only finished quizzes count, including ones that need review.
    public var progressLabel: String {
        "\(completedQuizzes) of \(totalQuizzes) quizzes completed"
    }

    public var fraction: Double {
        guard totalQuizzes > 0 else { return 0 }
        return min(1, Double(completedQuizzes) / Double(totalQuizzes))
    }

    public struct Section: Equatable, Sendable, Identifiable {
        public var kind: LessonKind
        public var rows: [Row]

        public var id: LessonKind { kind }

        public init(kind: LessonKind, rows: [Row]) {
            self.kind = kind
            self.rows = rows
        }
    }

    public struct Row: Equatable, Sendable, Identifiable {
        public var id: LessonID
        public var title: String
        public var countLabel: String
        public var status: CategoryLessonStatus
        public var icon: CategoryRowIcon

        public init(
            id: LessonID,
            title: String,
            countLabel: String,
            status: CategoryLessonStatus,
            icon: CategoryRowIcon
        ) {
            self.id = id
            self.title = title
            self.countLabel = countLabel
            self.status = status
            self.icon = icon
        }
    }

    public struct LessonInput: Equatable, Sendable {
        public var id: LessonID
        public var storedTitle: String
        public var kind: LessonKind
        public var status: LessonStudyStatus
        public var pieces: [LessonCountPiece]

        public init(
            id: LessonID,
            storedTitle: String,
            kind: LessonKind,
            status: LessonStudyStatus,
            pieces: [LessonCountPiece]
        ) {
            self.id = id
            self.storedTitle = storedTitle
            self.kind = kind
            self.status = status
            self.pieces = pieces
        }
    }

    public static let empty = CategoryOverview(
        title: "",
        subtitle: "",
        completedQuizzes: 0,
        totalQuizzes: 0,
        sections: []
    )

    /// The Basics sketch with every status on one screen. Screenshot capture only.
    public static let previewEveryStatus: CategoryOverview = {
        func lesson(_ raw: String) -> LessonID {
            guard let id = LessonID(rawValue: raw) else {
                preconditionFailure("\(raw) is not a lesson id")
            }
            return id
        }
        return CategoryOverview(
            title: "The Basics",
            subtitle: "Start speaking Pashto",
            completedQuizzes: 1,
            totalQuizzes: 3,
            sections: [
                Section(kind: .learn, rows: [
                    Row(
                        id: lesson("l-basics-learn-1"),
                        title: "Introducing Yourself",
                        countLabel: "8 expressions",
                        status: .inProgress,
                        icon: .person
                    ),
                    Row(
                        id: lesson("l-basics-learn-polite"),
                        title: "Essential Expressions",
                        countLabel: "6 words",
                        status: .notStarted,
                        icon: .check
                    ),
                ]),
                Section(kind: .phrases, rows: [
                    Row(
                        id: lesson("l-basics-phrases"),
                        title: "Talking About Yourself",
                        countLabel: "9 expressions",
                        status: .needsReview,
                        icon: .chat
                    ),
                ]),
                Section(kind: .practice, rows: [
                    Row(
                        id: lesson("l-basics-1"),
                        title: "The Basics",
                        countLabel: "11 questions",
                        status: .completed,
                        icon: .target
                    ),
                    Row(
                        id: lesson("l-basics-verbs"),
                        title: "Build Simple Sentences",
                        countLabel: "5 questions",
                        status: .notStarted,
                        icon: .target
                    ),
                    Row(
                        id: lesson("l-basics-polite"),
                        title: "Essential Expressions",
                        countLabel: "6 questions",
                        status: .notStarted,
                        icon: .target
                    ),
                ]),
            ]
        )
    }()

    public static func make(
        title: String,
        subtitle: String,
        lessons: [LessonInput],
        cards: [ReviewCard],
        today: LocalDay?
    ) -> CategoryOverview {
        let rows = lessons.map { lesson in
            let words = lesson.pieces.filter { $0.role != .soundExample && $0.kind != .letter }.map(\.id)
            return Row(
                id: lesson.id,
                title: LessonDisplayTitle.label(id: lesson.id, storedTitle: lesson.storedTitle, kind: lesson.kind),
                countLabel: LessonCountLabel.label(kind: lesson.kind, pieces: lesson.pieces),
                status: CategoryLessonStatus.resolve(
                    study: lesson.status,
                    wordIDs: words,
                    cards: cards,
                    on: today
                ),
                icon: CategoryRowIcon.resolve(id: lesson.id, kind: lesson.kind, title: lesson.storedTitle)
            )
        }
        let quizzes = rows.filter { lesson in
            lessons.first { $0.id == lesson.id }?.kind == .practice
        }
        let completed = quizzes.filter { $0.status == .completed || $0.status == .needsReview }.count
        let sections = [LessonKind.learn, .phrases, .practice].compactMap { kind -> Section? in
            let matching = rows.filter { row in
                lessons.first { $0.id == row.id }?.kind == kind
            }
            guard !matching.isEmpty else { return nil }
            return Section(kind: kind, rows: matching)
        }
        return CategoryOverview(
            title: pageTitle(title),
            subtitle: subtitle,
            completedQuizzes: completed,
            totalQuizzes: quizzes.count,
            sections: sections
        )
    }

    /// The stored unit title, with the sketch's capital B on The Basics.
    public static func pageTitle(_ stored: String) -> String {
        stored == "The basics" ? "The Basics" : stored
    }
}

/// Short line under the category title. English only.
public enum CategoryOverviewCopy {
    public static func subtitle(categoryNumber: Int?, unitID: UnitID) -> String {
        if let categoryNumber, let line = byNumber[categoryNumber] {
            return line
        }
        switch unitID.rawValue {
        case "u-basics": return "Start speaking Pashto"
        case "u-food": return "Order, eat and drink"
        default: return ""
        }
    }

    private static let byNumber: [Int: String] = [
        1: "Say hello and goodbye",
        2: "Start speaking Pashto",
        3: "Names and where you are from",
        4: "People and what is theirs",
        5: "Talk about your family",
        6: "Count and say your age",
        7: "Times of day and days",
        8: "Ask and answer",
        9: "Order, eat and drink",
        10: "Everyday actions",
        13: "Buy things and talk about money",
        14: "Get around and ask the way",
        18: "Talk about work and study",
    ]
}

/// Home rows split so level 2 sits under its own heading. Nothing is dropped.
public struct HomeCategorySection: Equatable, Sendable, Identifiable {
    public var id: String
    public var heading: String?
    public var categories: [MainMenuCategory]

    public init(id: String, heading: String?, categories: [MainMenuCategory]) {
        self.id = id
        self.heading = heading
        self.categories = categories
    }
}

public enum HomeCategoryGrouping {
    /// Level 1 stays unheaded. Level 2 and later each get `Level N`.
    public static func sections(in categories: [MainMenuCategory]) -> [HomeCategorySection] {
        var leading: [MainMenuCategory] = []
        var grouped: [Int: [MainMenuCategory]] = [:]
        var levels: [Int] = []
        for category in categories {
            let level = category.level ?? 1
            if level <= 1 {
                leading.append(category)
            } else {
                if grouped[level] == nil { levels.append(level) }
                grouped[level, default: []].append(category)
            }
        }
        var sections: [HomeCategorySection] = []
        if !leading.isEmpty || grouped.isEmpty {
            sections.append(HomeCategorySection(id: "level-1", heading: nil, categories: leading))
        }
        for level in levels {
            sections.append(HomeCategorySection(
                id: "level-\(level)",
                heading: "Level \(level)",
                categories: grouped[level] ?? []
            ))
        }
        return sections
    }
}

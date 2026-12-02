import Foundation

/// English for Saved. VoiceOver reads these words.
public enum SavedCopy {
    public static let title = "Saved"
    public static let save = "Save"
    public static let saved = "Saved"
    public static let notSaved = "Not saved"
    public static let emptyTitle = "Nothing saved yet"
    public static let emptyDetail = "Save words to practice later"
    public static let browse = "Browse lessons"
    public static let back = "Learn"
    public static let all = "All"
    public static let words = "Words"
    public static let phrases = "Phrases"

    /// `0 saved`, `1 saved`, `4 saved`. The word stays `saved` for every count.
    public static func count(_ count: Int) -> String {
        "\(count) saved"
    }
}

/// All, Words, or Phrases. Words and Phrases use the item kind, not the quiz shape.
public enum SavedFilter: String, Equatable, Sendable, CaseIterable, Identifiable {
    case all
    case words
    case phrases

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .all: SavedCopy.all
        case .words: SavedCopy.words
        case .phrases: SavedCopy.phrases
        }
    }

    /// `filterType` is the item kind. A word that quizzes as a phrase stays under Words.
    public func includes(_ item: ContentItem) -> Bool {
        includes(kind: QuizItemType.filterType(item))
    }

    public func includes(kind: ContentKind) -> Bool {
        switch self {
        case .all:
            return true
        case .words:
            return kind == .word || kind == .letter
        case .phrases:
            return kind == .phrase || kind == .dialogLine
        }
    }
}

/// SF Symbol for a category icon. The color stays on the icon, not the row.
public enum CategoryMark {
    public static func symbol(number: Int, colorFamily: String) -> String {
        switch number {
        case 1: "hand.wave"
        case 2: "bubble.left.and.bubble.right"
        case 3: "person"
        case 4: "person.2"
        case 5: "person.3"
        case 6: "textformat.123"
        case 7: "clock"
        case 8: "questionmark.bubble"
        case 9: "fork.knife"
        case 10: "bolt"
        case 11: "sun.max"
        case 12: "house"
        case 13: "cart"
        case 14: "location"
        case 18: "briefcase"
        default:
            switch colorFamily {
            case "saffron": "hand.wave"
            case "teal": "person"
            case "cocoa": "person.2"
            case "rose": "person.3"
            case "olive": "clock"
            case "sky": "textformat.123"
            case "magenta": "questionmark.bubble"
            case "orange": "fork.knife"
            case "jade": "bolt"
            case "slate": "cart"
            case "violet": "location"
            default: "book"
            }
        }
    }
}

/// One saved word or phrase that is still in the content.
public struct SavedEntry: Equatable, Sendable, Identifiable {
    public var id: ItemID
    public var english: String
    public var pronunciation: String
    public var pashto: String
    /// The filter kind. This is `ContentItem.kind`, not the quiz shape.
    public var kind: ContentKind
    public var categoryNumber: Int
    public var categoryTitle: String
    public var colorFamily: String
    public var symbolName: String
    /// Trimmed pronunciation note. Nil when the item has none.
    public var pronunciationNote: String?
    /// Trimmed usage. Nil when the item has none.
    public var usage: String?

    public init(
        id: ItemID,
        english: String,
        pronunciation: String,
        pashto: String,
        kind: ContentKind,
        categoryNumber: Int,
        categoryTitle: String,
        colorFamily: String,
        symbolName: String,
        pronunciationNote: String? = nil,
        usage: String? = nil
    ) {
        self.id = id
        self.english = english
        self.pronunciation = pronunciation
        self.pashto = pashto
        self.kind = kind
        self.categoryNumber = categoryNumber
        self.categoryTitle = categoryTitle
        self.colorFamily = colorFamily
        self.symbolName = symbolName
        self.pronunciationNote = pronunciationNote
        self.usage = usage
    }
}

/// Saved items in one category, in course order.
public struct SavedGroup: Equatable, Sendable, Identifiable {
    public var categoryNumber: Int
    public var title: String
    public var colorFamily: String
    public var symbolName: String
    public var level: Int
    public var items: [SavedEntry]

    public var id: Int { categoryNumber }

    public init(
        categoryNumber: Int,
        title: String,
        colorFamily: String,
        symbolName: String,
        level: Int,
        items: [SavedEntry]
    ) {
        self.categoryNumber = categoryNumber
        self.title = title
        self.colorFamily = colorFamily
        self.symbolName = symbolName
        self.level = level
        self.items = items
    }
}

/// The saved set, stored as item ids.
///
/// An id that is not in the current content stays in the set and is left off
/// the screen. Reading the list does not delete it.
public enum SavedItemStore {
    public static let key = "saved.itemIDs"

    public static func load(from defaults: UserDefaults) -> Set<ItemID> {
        switch read(from: defaults) {
        case .missing:
            return []
        case .decoded(let ids):
            return ids
        case .invalid:
            logUnreadable()
            return []
        }
    }

    public static func save(_ ids: Set<ItemID>, to defaults: UserDefaults) {
        defaults.set(encode(ids), forKey: key)
    }

    public static func toggle(_ id: ItemID, in ids: Set<ItemID>) -> Set<ItemID> {
        var next = ids
        if next.contains(id) {
            next.remove(id)
        } else {
            next.insert(id)
        }
        return next
    }

    /// Loads the stored set, toggles one id, and writes every id back.
    /// Ids missing from content stay stored.
    ///
    /// A value that cannot be decoded is left byte for byte. The in-memory
    /// set stays empty, and this returns nil so the caller does not write.
    public static func toggleAndSave(_ id: ItemID, defaults: UserDefaults) -> Set<ItemID>? {
        switch read(from: defaults) {
        case .invalid:
            logUnreadable()
            return nil
        case .missing:
            let next = toggle(id, in: [])
            save(next, to: defaults)
            return next
        case .decoded(let ids):
            let next = toggle(id, in: ids)
            save(next, to: defaults)
            return next
        }
    }

    /// Missing is an empty set. A present value that is not a JSON array of
    /// strings is invalid and must not be replaced.
    private enum StoredRead {
        case missing
        case decoded(Set<ItemID>)
        case invalid
    }

    private static func read(from defaults: UserDefaults) -> StoredRead {
        guard defaults.object(forKey: key) != nil else { return .missing }
        guard let raw = defaults.string(forKey: key), let ids = decodeIfValid(raw) else {
            return .invalid
        }
        return .decoded(ids)
    }

    private static func decodeIfValid(_ raw: String) -> Set<ItemID>? {
        guard
            let data = raw.data(using: .utf8),
            let list = try? JSONDecoder().decode([String].self, from: data)
        else {
            return nil
        }
        return Set(list.compactMap(ItemID.init(rawValue:)))
    }

    private static func logUnreadable() {
        let message = "Saved item ids could not be read. The stored value was left unchanged.\n"
        try? FileHandle.standardError.write(contentsOf: Data(message.utf8))
    }

    public static func encode(_ ids: Set<ItemID>) -> String {
        let list = ids.map(\.rawValue).sorted()
        guard
            let data = try? JSONEncoder().encode(list),
            let text = String(data: data, encoding: .utf8)
        else {
            return "[]"
        }
        return text
    }

    /// An unreadable string is an empty set for the screen. It does not write.
    public static func decode(_ raw: String) -> Set<ItemID> {
        decodeIfValid(raw) ?? []
    }
}

/// Saved rows built from the content. Unknown ids are ignored, not removed.
public enum SavedLibrary {
    public static func count(stored: Set<ItemID>, in bundle: ContentBundle) -> Int {
        entries(stored: stored, in: bundle).count
    }

    public static func entries(stored: Set<ItemID>, in bundle: ContentBundle) -> [SavedEntry] {
        let items = Dictionary(uniqueKeysWithValues: bundle.items.map { ($0.id, $0) })
        let order = appearanceOrder(in: bundle)
        var built: [SavedEntry] = []
        for id in stored {
            guard let item = items[id], let placed = place(item, in: bundle) else { continue }
            let english = item.en?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let detail = WordDetailContent(pronunciationNote: item.pronunciationNote, usage: item.usage)
            built.append(SavedEntry(
                id: item.id,
                english: english,
                pronunciation: item.pronunciation,
                pashto: item.pashto,
                kind: QuizItemType.filterType(item),
                categoryNumber: placed.category.number,
                categoryTitle: placed.category.title,
                colorFamily: placed.category.colorFamily,
                symbolName: CategoryMark.symbol(number: placed.category.number, colorFamily: placed.category.colorFamily),
                pronunciationNote: detail.pronunciationNote,
                usage: detail.usage
            ))
        }
        built.sort { lhs, rhs in
            let left = order[lhs.id] ?? Int.max
            let right = order[rhs.id] ?? Int.max
            if left != right { return left < right }
            return lhs.id.rawValue < rhs.id.rawValue
        }
        return built
    }

    public static func groups(
        stored: Set<ItemID>,
        in bundle: ContentBundle,
        filter: SavedFilter
    ) -> [SavedGroup] {
        let shown = entries(stored: stored, in: bundle).filter { filter.includes(kind: $0.kind) }
        var buckets: [Int: [SavedEntry]] = [:]
        var meta: [Int: SavedEntry] = [:]
        for entry in shown {
            buckets[entry.categoryNumber, default: []].append(entry)
            if meta[entry.categoryNumber] == nil {
                meta[entry.categoryNumber] = entry
            }
        }
        let levels = Dictionary(uniqueKeysWithValues: bundle.categories.map { ($0.number, $0.level) })
        return buckets.keys.sorted { lhs, rhs in
            let left = (levels[lhs] ?? 0, lhs)
            let right = (levels[rhs] ?? 0, rhs)
            return left < right
        }.compactMap { number in
            guard let sample = meta[number] else { return nil }
            return SavedGroup(
                categoryNumber: number,
                title: sample.categoryTitle,
                colorFamily: sample.colorFamily,
                symbolName: sample.symbolName,
                level: levels[number] ?? 0,
                items: buckets[number] ?? []
            )
        }
    }

    /// Lowest category that lists the item. A lesson category is the fallback.
    private static func place(_ item: ContentItem, in bundle: ContentBundle) -> (category: CourseCategory, order: Int)? {
        let numbers = Set(bundle.memberships.filter { $0.item == item.id }.map(\.category))
        let members = bundle.categories.filter { numbers.contains($0.number) }
        if let category = members.min(by: { ($0.level, $0.number) < ($1.level, $1.number) }) {
            return (category, 0)
        }
        for unit in bundle.units {
            for lesson in unit.lessons {
                guard lesson.items.contains(where: { $0.item == item.id }) else { continue }
                guard
                    let number = lesson.categoryNumber,
                    let category = bundle.categories.first(where: { $0.number == number })
                else { continue }
                return (category, 0)
            }
        }
        return nil
    }

    /// First time each item is presented or introduced. Later repeats stay put.
    private static func appearanceOrder(in bundle: ContentBundle) -> [ItemID: Int] {
        var order: [ItemID: Int] = [:]
        var next = 0
        for unit in bundle.units {
            for lesson in unit.lessons {
                for reference in lesson.items where reference.role == .present || reference.role == .introduce {
                    if order[reference.item] == nil {
                        order[reference.item] = next
                        next += 1
                    }
                }
            }
        }
        return order
    }
}

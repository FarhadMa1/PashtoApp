import Foundation

/// English for the expanded word row. VoiceOver reads these words.
public enum WordDetailCopy {
    public static let pronunciationGuide = "Pronunciation guide"
    public static let usage = "Usage"
    public static let showDetails = "Show details"
    public static let hideDetails = "Hide details"
    public static let expanded = "Expanded"
    public static let collapsed = "Collapsed"
}

/// One block under an open word row. v1 has only the two sections that already have text.
public struct WordDetailSection: Equatable, Sendable {
    public var title: String
    public var text: String

    public init(title: String, text: String) {
        self.title = title
        self.text = text
    }
}

/// Pronunciation guide and Usage for one row.
///
/// A blank field is left out, so the row does not draw an empty heading.
/// Example, register, and dialect note are not sections in v1.
public struct WordDetailContent: Equatable, Sendable {
    public var pronunciationNote: String?
    public var usage: String?

    public init(pronunciationNote: String?, usage: String?) {
        self.pronunciationNote = PronunciationNotes.presented(pronunciationNote)
        self.usage = Self.presentedUsage(usage)
    }

    public var sections: [WordDetailSection] {
        var result: [WordDetailSection] = []
        if let pronunciationNote {
            result.append(WordDetailSection(title: WordDetailCopy.pronunciationGuide, text: pronunciationNote))
        }
        if let usage {
            result.append(WordDetailSection(title: WordDetailCopy.usage, text: usage))
        }
        return result
    }

    public static func presentedUsage(_ usage: String?) -> String? {
        guard let trimmed = usage?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else {
            return nil
        }
        return trimmed
    }
}

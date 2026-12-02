import Foundation
import PashtoCore
import Testing
@testable import PashtoContentTool

/// Shipped English is sentence case: the first letter is uppercase.
///
/// Words later in the same string keep the case they were written with.
/// `englishSentenceCaseAllowlist` is the only escape. It is empty. A brand
/// that is written in lowercase would be added here as that exact string.
private let englishSentenceCaseAllowlist: Set<String> = []

struct EnglishSentenceCaseTests {
    @Test func englishDisplayTextStartsWithAnUppercaseLetter() throws {
        let root = try repositoryRoot()
        let outcome = ContentMerger.merge(root: root)
        let merged = try #require(outcome.merged)
        let committed = try JSONDecoder().decode(
            ContentBundle.self,
            from: Data(contentsOf: root.appendingPathComponent("content/content.json"))
        )
        var failures: [String] = []
        check(merged.bundle, label: "sources", into: &failures)
        check(committed, label: "content.json", into: &failures)
        try checkLetterHints(root: root, into: &failures)
        #expect(failures.isEmpty, "\(failures.joined(separator: "\n"))")
    }

    private func check(_ bundle: ContentBundle, label: String, into failures: inout [String]) {
        for item in bundle.items {
            let id = item.id.rawValue
            record(item.en, id: id, field: "en", label: label, into: &failures)
            for (index, alt) in (item.enAlt ?? []).enumerated() {
                record(alt, id: id, field: "enAlt[\(index)]", label: label, into: &failures)
            }
            record(item.usage, id: id, field: "usage", label: label, into: &failures)
            record(item.pronunciationNote, id: id, field: "pronunciationNote", label: label, into: &failures)
            record(item.dialectNote, id: id, field: "dialectNote", label: label, into: &failures)
            record(item.contrastHint, id: id, field: "contrastHint", label: label, into: &failures)
        }
        for unit in bundle.units {
            record(unit.title, id: unit.id.rawValue, field: "title", label: label, into: &failures)
            for lesson in unit.lessons {
                record(lesson.title, id: lesson.id.rawValue, field: "title", label: label, into: &failures)
            }
        }
        for category in bundle.categories {
            record(category.title, id: "category-\(category.number)", field: "title", label: label, into: &failures)
        }
        for row in bundle.romanization.table {
            record(row.description, id: row.letter, field: "description", label: label, into: &failures)
        }
    }

    /// Letter-quiz hints are the option text for the eight paired shapes.
    /// The catalog string is what the app shows. It has to match the core hint.
    private func checkLetterHints(root: URL, into failures: inout [String]) throws {
        let data = try Data(contentsOf: root.appendingPathComponent("PashtoApp/Localizable.xcstrings"))
        let object = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        let strings = object?["strings"] as? [String: Any]
        for entry in LetterContrasts.entries {
            record(entry.hint, id: entry.localizationKey, field: "hint", label: "LetterContrasts", into: &failures)
            guard
                let item = strings?[entry.localizationKey] as? [String: Any],
                let localizations = item["localizations"] as? [String: Any],
                let english = localizations["en"] as? [String: Any],
                let unit = english["stringUnit"] as? [String: Any],
                let value = unit["value"] as? String
            else {
                failures.append("\(entry.localizationKey) catalog value is missing")
                continue
            }
            record(value, id: entry.localizationKey, field: "catalog", label: "Localizable.xcstrings", into: &failures)
            if value != entry.hint {
                failures.append("\(entry.localizationKey) catalog \"\(value)\" does not match hint \"\(entry.hint)\"")
            }
        }
    }

    private func record(
        _ text: String?,
        id: String,
        field: String,
        label: String,
        into failures: inout [String]
    ) {
        guard let text else { return }
        let shown = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !shown.isEmpty else { return }
        if englishSentenceCaseAllowlist.contains(text) || englishSentenceCaseAllowlist.contains(shown) {
            return
        }
        guard let first = shown.first, first.isLetter, first.isLowercase else { return }
        let preview = shown.replacingOccurrences(of: "\n", with: " ")
        failures.append("\(label) \(id) \(field) starts with a lowercase letter: \(preview)")
    }
}

private func repositoryRoot() throws -> URL {
    var url = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
    while url.path != "/" {
        if FileManager.default.fileExists(atPath: url.appendingPathComponent("content/course.json").path) {
            return url
        }
        url.deleteLastPathComponent()
    }
    Issue.record("content/course.json was not found from \(#filePath)")
    throw CancellationError()
}

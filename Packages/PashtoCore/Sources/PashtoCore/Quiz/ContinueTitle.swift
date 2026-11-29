import Foundation

/// The Continue card's one line.
///
/// A lesson title that repeats the category name is replaced with the count,
/// so the category is drawn once. A different lesson title is the whole line.
public enum ContinueTitle {
    public static func line(category: String, lessonTitle: String, countLabel: String) -> String {
        let categoryName = category.trimmingCharacters(in: .whitespacesAndNewlines)
        let lesson = lessonTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard repeatsCategory(lesson, category: categoryName) else { return lesson }
        let count = countLabel.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !categoryName.isEmpty else { return lesson }
        guard !count.isEmpty else { return categoryName }
        return "\(categoryName) · \(count)"
    }

    /// True when the lesson title is the category, or the category plus more words.
    public static func repeatsCategory(_ lessonTitle: String, category: String) -> Bool {
        let lesson = lessonTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        let name = category.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return false }
        if lesson == name { return true }
        return lesson.hasPrefix(name + " ")
    }
}

import Foundation
import Testing
@testable import PashtoCore

/// Week stays on the same three ids. Only the Pashto, transliteration,
/// pronunciation, and audio moved from the old form to hafta.
struct HaftaWeekContentTests {
    @Test func weekItemsUseHaftaAndKeepTheirIds() throws {
        let course = try loadCourse()
        let unitItems = try unitItemsByID()
        let oldWord = "\u{0627}\u{0648}\u{0646}\u{06CD}"

        for row in haftaRows {
            let matches = course.bundle.items.filter { $0.id.rawValue == row.id }
            #expect(matches.count == 1, "\(row.id) should exist once")
            let item = try #require(matches.first)
            #expect(item.id.rawValue == row.id)
            #expect(item.pashto == row.pashto, "\(row.id) pashto")
            #expect(item.pronunciation == row.pronunciation, "\(row.id) pronunciation")
            #expect(item.translit == row.translit, "\(row.id) translit")
            #expect(item.en == row.english, "\(row.id) english")

            let source = try #require(unitItems[row.id])
            #expect(source.pashto == row.pashto)
            #expect(source.pronunciation == row.pronunciation)
            #expect(source.translit == row.translit)
            #expect(source.english == row.english)

            for text in texts(of: item) + [source.pashto, source.pronunciation, source.translit, source.english] {
                #expect(!text.contains(oldWord), "\(row.id) still has the old week word")
                #expect(!text.contains("o-NAY"), "\(row.id) still has the old pronunciation")
                #expect(!text.lowercased().contains("o-nay"), "\(row.id) still spells the old pronunciation")
            }

            let audio = audioFile(row.id)
            #expect(FileManager.default.fileExists(atPath: audio.path), "\(row.id) audio")
            let size = try FileManager.default.attributesOfItem(atPath: audio.path)[.size] as? NSNumber
            #expect(size?.intValue == row.bytes, "\(row.id) audio bytes")
        }

        let root = repositoryRoot()
        for relative in ["content/units/u-time.json", "content/content.json"] {
            let text = try String(contentsOf: root.appendingPathComponent(relative), encoding: .utf8)
            #expect(!text.contains(oldWord), "\(relative) still has the old week word")
            #expect(!text.contains("o-NAY"), "\(relative) still has the old pronunciation")
        }
    }

    private func texts(of item: ContentItem) -> [String] {
        var texts = [item.pashto, item.translit, item.pronunciation]
        if let en = item.en { texts.append(en) }
        if let usage = item.usage { texts.append(usage) }
        if let note = item.pronunciationNote { texts.append(note) }
        if let tokens = item.tokens { texts.append(contentsOf: tokens) }
        if let spoken = item.tokenPronunciations { texts.append(contentsOf: spoken) }
        if let alts = item.enAlt { texts.append(contentsOf: alts) }
        return texts
    }

    private func unitItemsByID() throws -> [String: UnitWeekItem] {
        let data = try Data(contentsOf: repositoryRoot().appendingPathComponent("content/units/u-time.json"))
        let object = try JSONSerialization.jsonObject(with: data)
        let root = try #require(object as? [String: Any])
        let items = try #require(root["items"] as? [[String: Any]])
        var found: [String: UnitWeekItem] = [:]
        for item in items {
            guard let id = item["id"] as? String, haftaIDs.contains(id) else { continue }
            found[id] = UnitWeekItem(
                pashto: item["pashto"] as? String ?? "",
                pronunciation: item["pronunciation"] as? String ?? "",
                translit: item["translit"] as? String ?? "",
                english: item["en"] as? String ?? ""
            )
        }
        #expect(Set(found.keys) == haftaIDs)
        return found
    }

    private func audioFile(_ id: String) -> URL {
        repositoryRoot()
            .appendingPathComponent("PashtoApp/Audio")
            .appendingPathComponent("\(id).m4a")
    }

    private func loadCourse() throws -> BundledCourse {
        let root = repositoryRoot()
        let content = try Data(contentsOf: root.appendingPathComponent("content/content.json"))
        let release = try Data(contentsOf: root.appendingPathComponent("content/release-units.json"))
        guard case .ready(let course) = BundledCourseLoader.load(content: content, releaseUnits: release) else {
            Issue.record("The bundled course did not decode")
            throw HaftaWeekTestError.missing
        }
        return course
    }

    private func repositoryRoot() -> URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
    }
}

private struct UnitWeekItem {
    var pashto: String
    var pronunciation: String
    var translit: String
    var english: String
}

private struct HaftaRow {
    var id: String
    var pashto: String
    var pronunciation: String
    var translit: String
    var english: String
    var bytes: Int
}

private let haftaIDs: Set<String> = [
    "e-onay",
    "e-da-o-nay-paay",
    "e-raa-tlun-ke-o-nay-ba-sa-ra-wu-wee-no",
]

private let haftaRows: [HaftaRow] = [
    HaftaRow(
        id: "e-onay",
        pashto: "هفته",
        pronunciation: "haf-TA",
        translit: "haftá",
        english: "Week",
        bytes: 12915
    ),
    HaftaRow(
        id: "e-da-o-nay-paay",
        pashto: "د هفتې پای",
        pronunciation: "da haf-TEY paay",
        translit: "da haftéy pāy",
        english: "Weekend",
        bytes: 14071
    ),
    HaftaRow(
        id: "e-raa-tlun-ke-o-nay-ba-sa-ra-wu-wee-no",
        pashto: "راتلونکې هفته به سره ووینو",
        pronunciation: "raa-tlun-KE haf-TA ba sa-RA wu-WEE-no",
        translit: "rā-tlun-ké haftá ba sa-rá wu-wī́-no",
        english: "See you next week.",
        bytes: 15288
    ),
]

private enum HaftaWeekTestError: Error {
    case missing
}

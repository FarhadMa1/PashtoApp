import Foundation
import Testing
@testable import PashtoCore

struct DailyRoutineContentTests {
    private let reusedIDs = [
        "e-paa-tse-dal", "e-gaiz-ma-ray", "e-kaar", "e-wee-da-ke-dal",
    ]

    private let wordIDs = [
        "e-paa-tse-dal", "e-lam-baa", "e-ghaa-khu-na-meen-dzal", "e-jaa-me-a-ghos-tal",
        "e-gaiz-ma-ray", "e-kaar", "e-dars-wa-yal", "e-war-zish",
        "e-pakh-lay-ka-wal", "e-paa-ka-wal", "e-aa-raam-ka-wal", "e-da-ma",
        "e-wee-da-ke-dal", "e-sta-ray", "e-mas-roof", "e-waz-gaar-wakht",
    ]

    private let phraseIDs = [
        "e-za-ham-daa-os-raa-paa-tse-dam", "e-kha-wee-da-shwey", "e-za-tay-yaa-re-gam",
        "e-za-kaar-ta-dzam", "e-maa-ham-daa-os-kaar-kha-laas-kar", "e-za-jim-ta-dzam",
        "e-za-lam-baa-ka-wam", "e-za-gaiz-ma-ray-jo-ra-wam",
        "e-nan-za-der-mas-roof-yam", "e-nan-dey-tsa-plaan-day", "e-za-wee-da-ke-gam",
        "e-za-der-sta-ray-yam", "e-la-kaar-wrus-ta-ba-dar-ta-zang-wu-wa-ham",
        "e-za-lag-da-ma-ghwaa-ram", "e-maa-khaam-dey-wee-nam",
    ]

    @Test func categoryElevenHasTheApprovedDailyRoutineRows() throws {
        let bundle = try loadCourse()
        let members = bundle.memberships.filter { $0.category == 11 }.map(\.item.rawValue)
        #expect(members == wordIDs + phraseIDs)

        let category = try #require(bundle.categories.first { $0.number == 11 })
        #expect(category.title == "Daily Routine")
        #expect(category.level == 2)
        #expect(category.colorFamily == "olive")

        let items = Dictionary(uniqueKeysWithValues: bundle.items.map { ($0.id.rawValue, $0) })
        for row in newRows {
            let item = try #require(items[row.id])
            #expect(item.kind == row.kind, "\(row.id) kind")
            #expect(item.en == row.en, "\(row.id) english")
            #expect(item.pashto == row.pashto, "\(row.id) pashto")
            #expect(item.pronunciation == row.pronunciation, "\(row.id) pronunciation")
            #expect(item.translit == row.translit, "\(row.id) translit")
            #expect(item.level == 2, "\(row.id) level")
            #expect(item.dialect == "eastern", "\(row.id) dialect")
            #expect(item.verified == true, "\(row.id) verified")
            #expect(item.verification.status == .verified, "\(row.id) status")
            #expect(item.tokens == nil, "\(row.id) tokens")
        }

        let breakfast = try #require(items["e-gaiz-ma-ray"])
        #expect(breakfast.pashto == "ګهیځ مړۍ")
        #expect(breakfast.pronunciation == "gaiz ma-RAY")
        #expect(breakfast.en == "Breakfast")
        #expect(breakfast.level == 1)

        let work = try #require(items["e-kaar"])
        #expect(work.pashto == "کار")
        #expect(work.pronunciation == "kaar")
        #expect(work.en == "Work (noun)")
        #expect(work.level == 1)

        let wake = try #require(items["e-paa-tse-dal"])
        #expect(wake.pashto == "پاڅېدل")
        #expect(wake.pronunciation == "paa-tse-DAL")
        #expect(wake.en == "Wake up")
        #expect(wake.level == 1)

        let sleep = try #require(items["e-wee-da-ke-dal"])
        #expect(sleep.pashto == "ویده کېدل")
        #expect(sleep.pronunciation == "wee-DA ke-DAL")
        #expect(sleep.en == "Sleep")
        #expect(sleep.level == 1)

        for id in reusedIDs {
            #expect(items[id] != nil)
            #expect(bundle.items.filter { $0.id.rawValue == id }.count == 1, "\(id) must not be duplicated")
        }
    }

    @Test func dailyRoutineLessonsFollowTheCategoryPattern() throws {
        let bundle = try loadCourse()
        let conversation = try #require(bundle.units.first { $0.id.rawValue == "u-conversation" })

        expectLesson(
            "l-c11-learn-1", "Daily Routine words", .learn, Array(wordIDs.prefix(8)), .present, in: conversation
        )
        expectLesson(
            "l-c11-learn-2", "Daily Routine words", .learn, Array(wordIDs.suffix(8)), .present, in: conversation
        )
        expectLesson(
            "l-c11-phrases-1", "Daily Routine phrases", .phrases, Array(phraseIDs.prefix(8)), .present, in: conversation
        )
        expectLesson(
            "l-c11-phrases-2", "Daily Routine phrases", .phrases, Array(phraseIDs.suffix(7)), .present, in: conversation
        )
        let newWords = [
            "e-lam-baa", "e-ghaa-khu-na-meen-dzal", "e-jaa-me-a-ghos-tal",
            "e-dars-wa-yal", "e-war-zish", "e-pakh-lay-ka-wal", "e-paa-ka-wal",
            "e-aa-raam-ka-wal", "e-da-ma", "e-sta-ray", "e-mas-roof", "e-waz-gaar-wakht",
        ]
        expectLesson(
            "l-c11-quiz-1", "Daily Routine quiz", .practice, Array(newWords.prefix(8)), .introduce, in: conversation
        )
        expectLesson(
            "l-c11-quiz-2", "Daily Routine quiz", .practice, Array(newWords.suffix(4)) + Array(phraseIDs.prefix(3)), .introduce, in: conversation
        )
        expectLesson(
            "l-c11-quiz-3", "Daily Routine quiz", .practice, Array(phraseIDs[3..<9]), .introduce, in: conversation
        )
        expectLesson(
            "l-c11-quiz-4", "Daily Routine quiz", .practice, Array(phraseIDs.suffix(6)), .introduce, in: conversation
        )
    }

    private func expectLesson(
        _ id: String,
        _ title: String,
        _ kind: LessonKind,
        _ itemIDs: [String],
        _ role: LessonItemRole,
        in unit: CourseUnit
    ) {
        let lesson = unit.lessons.first { $0.id.rawValue == id }
        #expect(lesson?.title == title)
        #expect(lesson?.kind == kind)
        #expect(lesson?.categoryNumber == 11)
        #expect(lesson?.items.map(\.item.rawValue) == itemIDs)
        #expect(lesson?.items.allSatisfy { $0.role == role } == true)
    }

    private func loadCourse() throws -> ContentBundle {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let data = try Data(contentsOf: root.appendingPathComponent("content/content.json"))
        return try JSONDecoder().decode(ContentBundle.self, from: data)
    }

    private struct Row {
        let id: String
        let kind: ContentKind
        let en: String
        let pashto: String
        let pronunciation: String
        let translit: String
    }

    private let newRows: [Row] = [
        Row(id: "e-lam-baa", kind: .word, en: "Shower", pashto: "لمبا", pronunciation: "lam-BAA", translit: "lam-bā́"),
        Row(id: "e-ghaa-khu-na-meen-dzal", kind: .word, en: "Brush teeth", pashto: "غاښونه مینځل", pronunciation: "ghaa-KHU-na meen-DZAL", translit: "ghā-khú-na mīn-dzál"),
        Row(id: "e-jaa-me-a-ghos-tal", kind: .word, en: "Get dressed", pashto: "جامې اغوستل", pronunciation: "jaa-ME a-ghos-TAL", translit: "jā-mé a-ghos-tál"),
        Row(id: "e-dars-wa-yal", kind: .word, en: "Study", pashto: "درس ویل", pronunciation: "dars wa-YAL", translit: "dars wa-yál"),
        Row(id: "e-war-zish", kind: .word, en: "Exercise", pashto: "ورزش", pronunciation: "war-ZISH", translit: "war-zísh"),
        Row(id: "e-pakh-lay-ka-wal", kind: .word, en: "Cook", pashto: "پخلی کول", pronunciation: "pakh-LAY ka-WAL", translit: "pakh-láy ka-wál"),
        Row(id: "e-paa-ka-wal", kind: .word, en: "Clean", pashto: "پاکول", pronunciation: "paa-ka-WAL", translit: "pā-ka-wál"),
        Row(id: "e-aa-raam-ka-wal", kind: .word, en: "Relax", pashto: "آرام کول", pronunciation: "aa-RAAM ka-WAL", translit: "ā-rā́m ka-wál"),
        Row(id: "e-da-ma", kind: .word, en: "Rest", pashto: "دمه", pronunciation: "da-MA", translit: "da-má"),
        Row(id: "e-sta-ray", kind: .word, en: "Tired", pashto: "ستړی", pronunciation: "STA-ray", translit: "stá-ray"),
        Row(id: "e-mas-roof", kind: .word, en: "Busy", pashto: "مصروف", pronunciation: "mas-ROOF", translit: "mas-rū́f"),
        Row(id: "e-waz-gaar-wakht", kind: .word, en: "Free time", pashto: "وزګار وخت", pronunciation: "waz-GAAR wakht", translit: "waz-gā́r wakht"),
        Row(id: "e-za-ham-daa-os-raa-paa-tse-dam", kind: .phrase, en: "I just woke up.", pashto: "زه همدا اوس راپاڅېدم", pronunciation: "za ham-DAA os raa-paa-TSE-dam", translit: "za ham-dā́ os rā-pā-tsé-dam"),
        Row(id: "e-kha-wee-da-shwey", kind: .phrase, en: "Did you sleep well?", pashto: "ښه ویده شوې؟", pronunciation: "kha wee-DA shwey?", translit: "kha wī-dá shwey"),
        Row(id: "e-za-tay-yaa-re-gam", kind: .phrase, en: "I'm getting ready.", pashto: "زه تیارېږم", pronunciation: "za tay-yaa-RE-gam", translit: "za tay-yā-ré-gam"),
        Row(id: "e-za-kaar-ta-dzam", kind: .phrase, en: "I'm going to work.", pashto: "زه کار ته ځم", pronunciation: "za kaar ta dzam", translit: "za kār ta dzam"),
        Row(id: "e-maa-ham-daa-os-kaar-kha-laas-kar", kind: .phrase, en: "I just finished work.", pashto: "ما همدا اوس کار خلاص کړ", pronunciation: "maa ham-DAA os kaar kha-LAAS kar", translit: "mā ham-dā́ os kār kha-lā́s kar"),
        Row(id: "e-za-jim-ta-dzam", kind: .phrase, en: "I'm going to the gym.", pashto: "زه جم ته ځم", pronunciation: "za jim ta dzam", translit: "za jim ta dzam"),
        Row(id: "e-za-lam-baa-ka-wam", kind: .phrase, en: "I'm taking a shower.", pashto: "زه لمبا کوم", pronunciation: "za lam-BAA ka-WAM", translit: "za lam-bā́ ka-wám"),
        Row(id: "e-za-gaiz-ma-ray-jo-ra-wam", kind: .phrase, en: "I'm making breakfast.", pashto: "زه ګهیځ مړۍ جوړوم", pronunciation: "za gaiz ma-RAY jo-ra-WAM", translit: "za gayz ma-ráy jo-ra-wám"),
        Row(id: "e-nan-za-der-mas-roof-yam", kind: .phrase, en: "I have a busy day today.", pashto: "نن زه ډېر مصروف یم", pronunciation: "nan za der mas-ROOF yam", translit: "nan za der mas-rū́f yam"),
        Row(id: "e-nan-dey-tsa-plaan-day", kind: .phrase, en: "What are your plans today?", pashto: "نن دې څه پلان دی؟", pronunciation: "nan dey tsa plaan day?", translit: "nan dey tsa plān day"),
        Row(id: "e-za-wee-da-ke-gam", kind: .phrase, en: "I'm going to bed.", pashto: "زه ویده کېږم", pronunciation: "za wee-DA ke-GAM", translit: "za wī-dá ke-gám"),
        Row(id: "e-za-der-sta-ray-yam", kind: .phrase, en: "I'm really tired.", pashto: "زه ډېر ستړی یم", pronunciation: "za der STA-ray yam", translit: "za der stá-ray yam"),
        Row(id: "e-la-kaar-wrus-ta-ba-dar-ta-zang-wu-wa-ham", kind: .phrase, en: "I'll call you after work.", pashto: "له کار وروسته به درته زنګ ووهم", pronunciation: "la kaar wrus-TA ba DAR-ta zang wu-WA-ham", translit: "la kār wrus-tá ba dár-ta zang wu-wá-ham"),
        Row(id: "e-za-lag-da-ma-ghwaa-ram", kind: .phrase, en: "I need some rest.", pashto: "زه لږ دمه غواړم", pronunciation: "za lag da-MA ghwaa-RAM", translit: "za lag da-má ghwā-rám"),
        Row(id: "e-maa-khaam-dey-wee-nam", kind: .phrase, en: "See you in the evening.", pashto: "ماښام دې وینم", pronunciation: "maa-KHAAM dey WEE-nam", translit: "mā-khā́m dey wī́-nam"),
    ]
}

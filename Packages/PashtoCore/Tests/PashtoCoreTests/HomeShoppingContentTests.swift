import Foundation
import Testing
@testable import PashtoCore

struct HomeShoppingContentTests {
    private let homeWordIDs = [
        "e-kor",
        "e-a-paart-maan",
        "e-kota",
        "e-da-khob-ko-ta",
        "e-tash-naab",
        "e-pakh-lan-dzay",
        "e-da-naas-tey-ko-ta",
        "e-dar-waa-za",
        "e-kar-kay",
        "e-farsh",
        "e-de-waal",
        "e-chat",
        "e-kat",
        "e-kawch",
        "e-mez",
        "e-chaw-kay",
        "e-yakh-chaal",
        "e-gaaz",
        "e-da-kaa-lo-meen-dza-lo-maa-sheen",
        "e-tsa-raagh",
        "e-kee-lee",
    ]

    private let homePhraseIDs = [
        "e-za-pa-kor-ke-yam",
        "e-ta-pa-kor-ke-ye",
        "e-da-na-na-raa-sha",
        "e-dar-waa-za-ban-da-ka-ra",
        "e-kar-kay-khlaa-sa-ka-ra",
        "e-tsa-raagh-mar-ka-ra",
        "e-zmaa-kee-lee-cher-ta-dee",
        "e-khpa-la-ko-ta-paa-ka-ka-ra",
        "e-kor-yakh-day",
        "e-za-pa-pakh-lan-dzee-ke-yam",
        "e-da-maa-khaam-do-day-pa-yakh-chaal-ke-da",
        "e-pa-paa-ka-wa-lo-ke-la-maa-sa-ra-mras-ta-ko-laay-shey",
        "e-za-por-ta-dzam",
        "e-pa-tash-naab-ke-tsok-shta",
    ]

    private let shopWordIDs = [
        "e-doo-kaan",
        "e-baa-zaar",
        "e-ma-ghaa-za",
        "e-qee-mat",
        "e-pay-se",
        "e-nagh-de-pay-se",
        "e-kaart",
        "e-graan",
        "e-ar-zaan",
        "e-takh-feef",
        "e-ar-zaan-plor",
        "e-saa-yiz",
        "e-rang",
        "e-ra-seed",
        "e-paa-te-pay-se",
        "e-ba-twa",
        "e-mush-ta-ree",
        "e-plo-run-kay",
    ]

    private let shopPhraseIDs = [
        "e-daa-pa-tso-day",
        "e-der-graan-day",
        "e-lag-ye-ar-zaan-ka-ra",
        "e-bal-saa-yiz-la-ray",
        "e-za-yaw-aa-ze-go-ram",
        "e-za-daa-a-khis-tal-ghwaa-ram",
        "e-pa-kaart-pay-se-war-ko-laay-sham",
        "e-nagh-de-pay-se-akh-lay",
        "e-baa-zaar-cher-ta-day",
        "e-daa-pa-tor-rang-la-ray",
        "e-daa-a-ghos-ta-laay-sham",
        "e-daa-akh-lam",
        "e-ra-seed-raa-ko-laay-shay",
        "e-za-dom-ra-pay-se-na-la-ram",
        "e-aa-khir-ye-pa-tso-war-ko-wey",
    ]

    @Test func categoryTwelveAndThirteenUseTheApprovedRowsOnce() throws {
        let bundle = try loadCourse()
        let ids = bundle.items.map(\.id.rawValue)
        #expect(Set(ids).count == ids.count)

        let home = bundle.memberships.filter { $0.category == 12 }.map(\.item.rawValue)
        let shop = bundle.memberships.filter { $0.category == 13 }.map(\.item.rawValue)
        #expect(home == homeWordIDs + homePhraseIDs)
        #expect(shop == shopWordIDs + shopPhraseIDs)
        #expect(home.count == 35)
        #expect(shop.count == 33)
        #expect(Set(home).count == home.count)
        #expect(Set(shop).count == shop.count)

        let homeCategory = try #require(bundle.categories.first { $0.number == 12 })
        #expect(homeCategory.title == "Home & Household")
        #expect(homeCategory.level == 2)
        #expect(homeCategory.colorFamily == "cocoa")
        let shopCategory = try #require(bundle.categories.first { $0.number == 13 })
        #expect(shopCategory.title == "Shopping & Money")
        #expect(shopCategory.level == 2)
        #expect(shopCategory.colorFamily == "slate")

        let items = Dictionary(uniqueKeysWithValues: bundle.items.map { ($0.id.rawValue, $0) })
        for row in newRows {
            let item = try #require(items[row.id])
            #expect(bundle.items.filter { $0.id.rawValue == row.id }.count == 1, "\(row.id) duplicated")
            #expect(item.kind == row.kind, "\(row.id) kind")
            #expect(item.en == row.en, "\(row.id) english")
            #expect(!row.en.contains("-"), "\(row.id) english is hyphenated")
            #expect(item.pashto == row.pashto, "\(row.id) pashto")
            #expect(item.pronunciation == row.pronunciation, "\(row.id) pronunciation")
            #expect(item.translit == row.translit, "\(row.id) translit")
            #expect(item.level == 2, "\(row.id) level")
            #expect(item.dialect == "eastern", "\(row.id) dialect")
            #expect(item.verified == true, "\(row.id) verified")
            #expect(item.verification.status == .verified, "\(row.id) status")
            #expect(item.tokens == nil, "\(row.id) tokens")
        }

        let house = try #require(items["e-kor"])
        #expect(house.pashto == "کور")
        #expect(house.pronunciation == "kor")
        #expect(house.en == "Home")
        #expect(house.level == 1)

        let room = try #require(items["e-kota"])
        #expect(room.pashto == "کوټه")
        #expect(room.pronunciation == "KO-ta")
        #expect(room.en == "Room")

        let bathroom = try #require(items["e-tash-naab"])
        #expect(bathroom.pashto == "تشناب")
        #expect(bathroom.pronunciation == "tash-NAAB")
        #expect(bathroom.en == "Toilet, bathroom")

        let shopWord = try #require(items["e-doo-kaan"])
        #expect(shopWord.pashto == "دوکان")
        #expect(shopWord.pronunciation == "doo-KAAN")
        #expect(shopWord.en == "Shop")

        let market = try #require(items["e-baa-zaar"])
        #expect(market.pashto == "بازار")
        #expect(market.pronunciation == "baa-ZAAR")
        #expect(market.en == "Market")

        let money = try #require(items["e-pay-se"])
        #expect(money.pashto == "پیسې")
        #expect(money.pronunciation == "pay-SE")
        #expect(money.en == "Money")

        let expensive = try #require(items["e-graan"])
        #expect(expensive.pashto == "قیمتي")
        #expect(expensive.pronunciation == "qee-ma-TEE")
        #expect(expensive.translit == "qīmatī́")
        #expect(expensive.en == "Expensive")
        let priceWord = try #require(items["e-qee-mat"])
        #expect(priceWord.pashto == "قیمت")
        #expect(expensive.pashto != priceWord.pashto)

        let cheap = try #require(items["e-ar-zaan"])
        #expect(cheap.pashto == "ارزان")
        #expect(cheap.pronunciation == "ar-ZAAN")
        #expect(cheap.en == "Cheap")

        let price = try #require(items["e-daa-pa-tso-day"])
        #expect(price.pashto == "دا په څو دی؟")
        #expect(price.pronunciation == "daa pa tso day?")
        #expect(price.en == "How much is this?")
        #expect(price.level == 1)

        let tooMuch = try #require(items["e-der-graan-day"])
        #expect(tooMuch.pashto == "ډېر قیمتي دی")
        #expect(tooMuch.pronunciation == "der qee-ma-TEE day")
        #expect(tooMuch.translit == "ḍer qīmatī́ day")
        #expect(tooMuch.en == "It's too expensive")

        let whereMarket = try #require(items["e-baa-zaar-cher-ta-day"])
        #expect(whereMarket.pashto == "بازار چېرته دی؟")
        #expect(whereMarket.pronunciation == "baa-ZAAR CHER-ta day?")
        #expect(whereMarket.en == "Where is the market?")

        let audio = audioDirectory()
        for id in home + shop {
            let url = audio.appendingPathComponent(id).appendingPathExtension("m4a")
            #expect(FileManager.default.fileExists(atPath: url.path), "\(id) audio")
        }
        let names = try FileManager.default.contentsOfDirectory(at: audio, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "m4a" }
            .map { $0.deletingPathExtension().lastPathComponent }
        #expect(Set(names).count == names.count)
        #expect(names.count == 566)
    }

    @Test func homeAndShoppingLessonsFollowTheCategoryPattern() throws {
        let bundle = try loadCourse()
        let conversation = try #require(bundle.units.first { $0.id.rawValue == "u-conversation" })
        expectLesson(
            "l-c12-learn-1", "Home & Household words", .learn, ["e-kor", "e-a-paart-maan", "e-kota", "e-da-khob-ko-ta", "e-tash-naab", "e-pakh-lan-dzay", "e-da-naas-tey-ko-ta"], .present, category: 12, in: conversation
        )
        expectLesson(
            "l-c12-learn-2", "Home & Household words", .learn, ["e-dar-waa-za", "e-kar-kay", "e-farsh", "e-de-waal", "e-chat", "e-kat", "e-kawch"], .present, category: 12, in: conversation
        )
        expectLesson(
            "l-c12-learn-3", "Home & Household words", .learn, ["e-mez", "e-chaw-kay", "e-yakh-chaal", "e-gaaz", "e-da-kaa-lo-meen-dza-lo-maa-sheen", "e-tsa-raagh", "e-kee-lee"], .present, category: 12, in: conversation
        )
        expectLesson(
            "l-c12-phrases-1", "Home & Household phrases", .phrases, ["e-za-pa-kor-ke-yam", "e-ta-pa-kor-ke-ye", "e-da-na-na-raa-sha", "e-dar-waa-za-ban-da-ka-ra", "e-kar-kay-khlaa-sa-ka-ra", "e-tsa-raagh-mar-ka-ra", "e-zmaa-kee-lee-cher-ta-dee"], .present, category: 12, in: conversation
        )
        expectLesson(
            "l-c12-phrases-2", "Home & Household phrases", .phrases, ["e-khpa-la-ko-ta-paa-ka-ka-ra", "e-kor-yakh-day", "e-za-pa-pakh-lan-dzee-ke-yam", "e-da-maa-khaam-do-day-pa-yakh-chaal-ke-da", "e-pa-paa-ka-wa-lo-ke-la-maa-sa-ra-mras-ta-ko-laay-shey", "e-za-por-ta-dzam", "e-pa-tash-naab-ke-tsok-shta"], .present, category: 12, in: conversation
        )
        expectLesson(
            "l-c12-quiz-1", "Home & Household quiz", .practice, ["e-a-paart-maan", "e-kota", "e-da-khob-ko-ta", "e-pakh-lan-dzay", "e-da-naas-tey-ko-ta", "e-dar-waa-za", "e-kar-kay"], .introduce, category: 12, in: conversation
        )
        expectLesson(
            "l-c12-quiz-2", "Home & Household quiz", .practice, ["e-farsh", "e-de-waal", "e-chat", "e-kat", "e-kawch", "e-mez", "e-chaw-kay"], .introduce, category: 12, in: conversation
        )
        expectLesson(
            "l-c12-quiz-3", "Home & Household quiz", .practice, ["e-yakh-chaal", "e-gaaz", "e-da-kaa-lo-meen-dza-lo-maa-sheen", "e-tsa-raagh", "e-kee-lee", "e-za-pa-kor-ke-yam", "e-ta-pa-kor-ke-ye"], .introduce, category: 12, in: conversation
        )
        expectLesson(
            "l-c12-quiz-4", "Home & Household quiz", .practice, ["e-da-na-na-raa-sha", "e-dar-waa-za-ban-da-ka-ra", "e-kar-kay-khlaa-sa-ka-ra", "e-tsa-raagh-mar-ka-ra", "e-zmaa-kee-lee-cher-ta-dee", "e-khpa-la-ko-ta-paa-ka-ka-ra"], .introduce, category: 12, in: conversation
        )
        expectLesson(
            "l-c12-quiz-5", "Home & Household quiz", .practice, ["e-kor-yakh-day", "e-za-pa-pakh-lan-dzee-ke-yam", "e-da-maa-khaam-do-day-pa-yakh-chaal-ke-da", "e-pa-paa-ka-wa-lo-ke-la-maa-sa-ra-mras-ta-ko-laay-shey", "e-za-por-ta-dzam", "e-pa-tash-naab-ke-tsok-shta"], .introduce, category: 12, in: conversation
        )
        expectLesson(
            "l-c13-learn-1", "Shopping & Money words", .learn, ["e-doo-kaan", "e-baa-zaar", "e-ma-ghaa-za", "e-qee-mat", "e-pay-se", "e-nagh-de-pay-se"], .present, category: 13, in: conversation
        )
        expectLesson(
            "l-c13-learn-2", "Shopping & Money words", .learn, ["e-kaart", "e-graan", "e-ar-zaan", "e-takh-feef", "e-ar-zaan-plor", "e-saa-yiz"], .present, category: 13, in: conversation
        )
        expectLesson(
            "l-c13-learn-3", "Shopping & Money words", .learn, ["e-rang", "e-ra-seed", "e-paa-te-pay-se", "e-ba-twa", "e-mush-ta-ree", "e-plo-run-kay"], .present, category: 13, in: conversation
        )
        expectLesson(
            "l-c13-phrases-1", "Shopping & Money phrases", .phrases, ["e-daa-pa-tso-day", "e-der-graan-day", "e-lag-ye-ar-zaan-ka-ra", "e-bal-saa-yiz-la-ray", "e-za-yaw-aa-ze-go-ram", "e-za-daa-a-khis-tal-ghwaa-ram", "e-pa-kaart-pay-se-war-ko-laay-sham", "e-nagh-de-pay-se-akh-lay"], .present, category: 13, in: conversation
        )
        expectLesson(
            "l-c13-phrases-2", "Shopping & Money phrases", .phrases, ["e-baa-zaar-cher-ta-day", "e-daa-pa-tor-rang-la-ray", "e-daa-a-ghos-ta-laay-sham", "e-daa-akh-lam", "e-ra-seed-raa-ko-laay-shay", "e-za-dom-ra-pay-se-na-la-ram", "e-aa-khir-ye-pa-tso-war-ko-wey"], .present, category: 13, in: conversation
        )
        expectLesson(
            "l-c13-quiz-1", "Shopping & Money quiz", .practice, ["e-ma-ghaa-za", "e-qee-mat", "e-nagh-de-pay-se", "e-kaart", "e-takh-feef", "e-ar-zaan-plor", "e-saa-yiz"], .introduce, category: 13, in: conversation
        )
        expectLesson(
            "l-c13-quiz-2", "Shopping & Money quiz", .practice, ["e-rang", "e-ra-seed", "e-paa-te-pay-se", "e-ba-twa", "e-mush-ta-ree", "e-plo-run-kay"], .introduce, category: 13, in: conversation
        )
        expectLesson(
            "l-c13-quiz-3", "Shopping & Money quiz", .practice, ["e-lag-ye-ar-zaan-ka-ra", "e-bal-saa-yiz-la-ray", "e-za-yaw-aa-ze-go-ram", "e-za-daa-a-khis-tal-ghwaa-ram", "e-pa-kaart-pay-se-war-ko-laay-sham", "e-nagh-de-pay-se-akh-lay"], .introduce, category: 13, in: conversation
        )
        expectLesson(
            "l-c13-quiz-4", "Shopping & Money quiz", .practice, ["e-daa-pa-tor-rang-la-ray", "e-daa-a-ghos-ta-laay-sham", "e-daa-akh-lam", "e-ra-seed-raa-ko-laay-shay", "e-za-dom-ra-pay-se-na-la-ram", "e-aa-khir-ye-pa-tso-war-ko-wey"], .introduce, category: 13, in: conversation
        )
    }

    @Test func weekdayPronunciationsUseShamBa() throws {
        let bundle = try loadCourse()
        let items = Dictionary(uniqueKeysWithValues: bundle.items.map { ($0.id.rawValue, $0) })
        let forms = [
            "e-shan-ba": "sham-BA",
            "e-yak-shan-ba": "yak-sham-BA",
            "e-do-shan-ba": "do-sham-BA",
            "e-se-shan-ba": "se-sham-BA",
            "e-cha-haar-shan-ba": "cha-haar-sham-BA",
            "e-panj-shan-ba": "panj-sham-BA",
            "e-sa-baa-shan-ba-da": "sa-BAA sham-BA da",
        ]
        for (id, pronunciation) in forms {
            #expect(items[id]?.pronunciation == pronunciation, "\(id)")
        }
        #expect(bundle.items.allSatisfy { !$0.pronunciation.contains("shan-BA") })
    }

    /// One English string per id, so every lesson and quiz that shows the id
    /// shows this casing. A sentence keeps the shared word in lowercase.
    @Test func reusedEnglishIsSentenceCaseWhereverTheItemAppears() throws {
        let bundle = try loadCourse()
        let items = Dictionary(uniqueKeysWithValues: bundle.items.map { ($0.id.rawValue, $0) })
        let words = [
            "e-doo-kaan": "Shop",
            "e-baa-zaar": "Market",
            "e-pay-se": "Money",
            "e-tash-naab": "Toilet, bathroom",
            "e-graan": "Expensive",
            "e-ar-zaan": "Cheap",
        ]
        for (id, english) in words {
            #expect(items[id]?.en == english, "\(id)")
            #expect(bundle.items.filter { $0.id.rawValue == id }.count == 1, "\(id)")
        }
        #expect(items["e-der-graan-day"]?.en == "It's too expensive")
        #expect(items["e-der-graan-day"]?.en?.contains("Expensive") == false)
        #expect(items["e-baa-zaar-cher-ta-day"]?.en == "Where is the market?")
        #expect(items["e-baa-zaar-cher-ta-day"]?.en?.contains("Market") == false)
        #expect(items["e-daa-pa-tso-day"]?.en == "How much is this?")
        #expect(items["e-kor"]?.en == "Home")
        for id in homeWordIDs + homePhraseIDs + shopWordIDs + shopPhraseIDs {
            let english = try #require(items[id]?.en, "\(id) english")
            #expect(english.first?.isUppercase == true, "\(id) \(english)")
        }
        #expect(lessonTitles(containing: "e-doo-kaan", in: bundle) == [
            "Places in town",
            "Practice: Places in town",
            "Shopping & Money words",
        ])
        #expect(lessonTitles(containing: "e-baa-zaar", in: bundle) == [
            "Places in town",
            "Practice: Places in town",
            "Shopping & Money words",
        ])
        #expect(lessonTitles(containing: "e-pay-se", in: bundle) == [
            "Getting around and money",
            "Practice: Buying and help",
            "Shopping & Money words",
        ])
        #expect(lessonTitles(containing: "e-graan", in: bundle) == [
            "Getting around and money",
            "Practice: Buying and help",
            "Shopping & Money words",
        ])
        #expect(lessonTitles(containing: "e-ar-zaan", in: bundle) == [
            "Getting around and money",
            "Practice: Buying and help",
            "Shopping & Money words",
        ])
        #expect(lessonTitles(containing: "e-tash-naab", in: bundle) == [
            "Getting around and money",
            "Practice: Getting around",
            "Home & Household words",
        ])
        #expect(lessonTitles(containing: "e-der-graan-day", in: bundle) == [
            "Where is …? Buying and help",
            "Practice: Buying and help",
            "Shopping & Money phrases",
        ])
        #expect(lessonTitles(containing: "e-baa-zaar-cher-ta-day", in: bundle) == [
            "Where is …? Buying and help",
            "Where is it? Going places",
            "Practice: Places in town",
            "Shopping & Money phrases",
        ])
        #expect(lessonTitles(containing: "e-daa-pa-tso-day", in: bundle) == [
            "Where is …? Buying and help",
            "Practice: Buying and help",
            "Common Questions phrases",
            "Shopping & Money phrases",
        ])
        #expect(lessonTitles(containing: "e-kor", in: bundle) == [
            "Introducing Yourself words",
            "Introducing Yourself quiz",
            "Home & Household words",
        ])
    }

    private func lessonTitles(containing id: String, in bundle: ContentBundle) -> [String] {
        bundle.units.flatMap(\.lessons).compactMap { lesson in
            lesson.items.contains { $0.item.rawValue == id } ? lesson.title : nil
        }
    }

    private func expectLesson(
        _ id: String,
        _ title: String,
        _ kind: LessonKind,
        _ itemIDs: [String],
        _ role: LessonItemRole,
        category: Int,
        in unit: CourseUnit
    ) {
        let lesson = unit.lessons.first { $0.id.rawValue == id }
        #expect(lesson?.title == title)
        #expect(lesson?.kind == kind)
        #expect(lesson?.categoryNumber == category)
        #expect(lesson?.items.map(\.item.rawValue) == itemIDs)
        #expect(lesson?.items.allSatisfy { $0.role == role } == true)
    }

    private func loadCourse() throws -> ContentBundle {
        let data = try Data(contentsOf: repositoryRoot().appendingPathComponent("content/content.json"))
        return try JSONDecoder().decode(ContentBundle.self, from: data)
    }

    private func audioDirectory() -> URL {
        repositoryRoot().appendingPathComponent("PashtoApp/Audio")
    }

    private func repositoryRoot() -> URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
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
        Row(id: "e-a-paart-maan", kind: .word, en: "Apartment", pashto: "اپارتمان", pronunciation: "a-paart-MAAN", translit: "a-pārt-mā́n"),
        Row(id: "e-kota", kind: .word, en: "Room", pashto: "کوټه", pronunciation: "KO-ta", translit: "kó-ta"),
        Row(id: "e-da-khob-ko-ta", kind: .word, en: "Bedroom", pashto: "د خوب کوټه", pronunciation: "da khob KO-ta", translit: "da khob kó-ta"),
        Row(id: "e-pakh-lan-dzay", kind: .word, en: "Kitchen", pashto: "پخلنځی", pronunciation: "pakh-lan-DZAY", translit: "pakh-lan-dzáy"),
        Row(id: "e-da-naas-tey-ko-ta", kind: .word, en: "Living room", pashto: "د ناستې کوټه", pronunciation: "da naas-TEY KO-ta", translit: "da nās-téy kó-ta"),
        Row(id: "e-dar-waa-za", kind: .word, en: "Door", pashto: "دروازه", pronunciation: "dar-waa-ZA", translit: "dar-wā-zá"),
        Row(id: "e-kar-kay", kind: .word, en: "Window", pashto: "کړکۍ", pronunciation: "kar-KAY", translit: "kar-káy"),
        Row(id: "e-farsh", kind: .word, en: "Floor", pashto: "فرش", pronunciation: "farsh", translit: "farsh"),
        Row(id: "e-de-waal", kind: .word, en: "Wall", pashto: "دېوال", pronunciation: "de-WAAL", translit: "de-wā́l"),
        Row(id: "e-chat", kind: .word, en: "Ceiling", pashto: "چت", pronunciation: "chat", translit: "chat"),
        Row(id: "e-kat", kind: .word, en: "Bed", pashto: "کټ", pronunciation: "kat", translit: "kat"),
        Row(id: "e-kawch", kind: .word, en: "Sofa", pashto: "کوچ", pronunciation: "kawch", translit: "kawch"),
        Row(id: "e-mez", kind: .word, en: "Table", pashto: "مېز", pronunciation: "mez", translit: "mez"),
        Row(id: "e-chaw-kay", kind: .word, en: "Chair", pashto: "چوکۍ", pronunciation: "chaw-KAY", translit: "chaw-káy"),
        Row(id: "e-yakh-chaal", kind: .word, en: "Refrigerator", pashto: "یخچال", pronunciation: "yakh-CHAAL", translit: "yakh-chā́l"),
        Row(id: "e-gaaz", kind: .word, en: "Stove", pashto: "ګاز", pronunciation: "gaaz", translit: "gāz"),
        Row(id: "e-da-kaa-lo-meen-dza-lo-maa-sheen", kind: .word, en: "Washing machine", pashto: "د کالو مینځلو ماشین", pronunciation: "da kaa-LO meen-dza-LO maa-SHEEN", translit: "da kā-ló mīn-dza-ló mā-shī́n"),
        Row(id: "e-tsa-raagh", kind: .word, en: "Light", pashto: "څراغ", pronunciation: "tsa-RAAGH", translit: "tsa-rā́gh"),
        Row(id: "e-kee-lee", kind: .word, en: "Key", pashto: "کیلي", pronunciation: "kee-LEE", translit: "kī-lī́"),
        Row(id: "e-za-pa-kor-ke-yam", kind: .phrase, en: "I'm at home.", pashto: "زه په کور کې یم", pronunciation: "za pa kor ke yam", translit: "za pa kor ke yam"),
        Row(id: "e-ta-pa-kor-ke-ye", kind: .phrase, en: "Are you home?", pashto: "ته په کور کې یې؟", pronunciation: "ta pa kor ke ye?", translit: "ta pa kor ke ye"),
        Row(id: "e-da-na-na-raa-sha", kind: .phrase, en: "Come inside.", pashto: "دننه راشه", pronunciation: "da-NA-na RAA-sha", translit: "da-ná-na rā́-sha"),
        Row(id: "e-dar-waa-za-ban-da-ka-ra", kind: .phrase, en: "Close the door.", pashto: "دروازه بنده کړه", pronunciation: "dar-waa-ZA BAN-da ka-RA", translit: "dar-wā-zá bán-da ka-rá"),
        Row(id: "e-kar-kay-khlaa-sa-ka-ra", kind: .phrase, en: "Open the window.", pashto: "کړکۍ خلاصه کړه", pronunciation: "kar-KAY khlaa-SA ka-RA", translit: "kar-káy khlā-sá ka-rá"),
        Row(id: "e-tsa-raagh-mar-ka-ra", kind: .phrase, en: "Turn off the light.", pashto: "څراغ مړ کړه", pronunciation: "tsa-RAAGH mar ka-RA", translit: "tsa-rā́gh mar ka-rá"),
        Row(id: "e-zmaa-kee-lee-cher-ta-dee", kind: .phrase, en: "Where are my keys?", pashto: "زما کیلي چېرته دي؟", pronunciation: "zmaa kee-LEE CHER-ta dee?", translit: "zmā kī-lī́ chér-ta dī"),
        Row(id: "e-khpa-la-ko-ta-paa-ka-ka-ra", kind: .phrase, en: "Clean your room.", pashto: "خپله کوټه پاکه کړه", pronunciation: "khpa-LA KO-ta PAA-ka ka-RA", translit: "khpa-lá kó-ta pā́-ka ka-rá"),
        Row(id: "e-kor-yakh-day", kind: .phrase, en: "The house is cold.", pashto: "کور یخ دی", pronunciation: "kor yakh day", translit: "kor yakh day"),
        Row(id: "e-za-pa-pakh-lan-dzee-ke-yam", kind: .phrase, en: "I'm in the kitchen.", pashto: "زه په پخلنځي کې یم", pronunciation: "za pa pakh-lan-DZEE ke yam", translit: "za pa pakh-lan-dzī́ ke yam"),
        Row(id: "e-da-maa-khaam-do-day-pa-yakh-chaal-ke-da", kind: .phrase, en: "Dinner is in the fridge.", pashto: "د ماښام ډوډۍ په یخچال کې ده", pronunciation: "da maa-KHAAM do-DAY pa yakh-CHAAL ke da", translit: "da mā-khā́m do-dáy pa yakh-chā́l ke da"),
        Row(id: "e-pa-paa-ka-wa-lo-ke-la-maa-sa-ra-mras-ta-ko-laay-shey", kind: .phrase, en: "Can you help me clean?", pashto: "په پاکولو کې له ما سره مرسته کولای شې؟", pronunciation: "pa paa-ka-wa-LO ke la maa sa-RA MRAS-ta ko-LAAY shey?", translit: "pa pā-ka-wa-ló ke la mā sa-rá mrás-ta ko-lā́y shey"),
        Row(id: "e-za-por-ta-dzam", kind: .phrase, en: "I'm going upstairs.", pashto: "زه پورته ځم", pronunciation: "za POR-ta dzam", translit: "za pór-ta dzam"),
        Row(id: "e-pa-tash-naab-ke-tsok-shta", kind: .phrase, en: "The bathroom is occupied.", pashto: "په تشناب کې څوک شته", pronunciation: "pa tash-NAAB ke tsok shta", translit: "pa tash-nā́b ke tsok shta"),
        Row(id: "e-ma-ghaa-za", kind: .word, en: "Store", pashto: "مغازه", pronunciation: "ma-ghaa-ZA", translit: "ma-ghā-zá"),
        Row(id: "e-qee-mat", kind: .word, en: "Price", pashto: "قیمت", pronunciation: "qee-MAT", translit: "qī-mát"),
        Row(id: "e-nagh-de-pay-se", kind: .word, en: "Cash", pashto: "نغدې پیسې", pronunciation: "nagh-DE pay-SE", translit: "nagh-dé pay-sé"),
        Row(id: "e-kaart", kind: .word, en: "Card", pashto: "کارت", pronunciation: "kaart", translit: "kārt"),
        Row(id: "e-takh-feef", kind: .word, en: "Discount", pashto: "تخفیف", pronunciation: "takh-FEEF", translit: "takh-fī́f"),
        Row(id: "e-ar-zaan-plor", kind: .word, en: "Sale", pashto: "ارزان پلور", pronunciation: "ar-ZAAN plor", translit: "ar-zā́n plor"),
        Row(id: "e-saa-yiz", kind: .word, en: "Size", pashto: "سایز", pronunciation: "saa-YIZ", translit: "sā-yíz"),
        Row(id: "e-rang", kind: .word, en: "Color", pashto: "رنګ", pronunciation: "rang", translit: "rang"),
        Row(id: "e-ra-seed", kind: .word, en: "Receipt", pashto: "رسید", pronunciation: "ra-SEED", translit: "ra-sī́d"),
        Row(id: "e-paa-te-pay-se", kind: .word, en: "Change", pashto: "پاتې پیسې", pronunciation: "paa-TE pay-SE", translit: "pā-té pay-sé"),
        Row(id: "e-ba-twa", kind: .word, en: "Wallet", pashto: "بټوه", pronunciation: "ba-TWA", translit: "ba-twá"),
        Row(id: "e-mush-ta-ree", kind: .word, en: "Customer", pashto: "مشتري", pronunciation: "mush-ta-REE", translit: "mush-ta-rī́"),
        Row(id: "e-plo-run-kay", kind: .word, en: "Seller", pashto: "پلورونکی", pronunciation: "plo-RUN-kay", translit: "plo-rún-kay"),
        Row(id: "e-lag-ye-ar-zaan-ka-ra", kind: .phrase, en: "Can you lower the price?", pashto: "لږ یې ارزان کړه", pronunciation: "lag ye ar-ZAAN ka-RA", translit: "lag ye ar-zā́n ka-rá"),
        Row(id: "e-bal-saa-yiz-la-ray", kind: .phrase, en: "Do you have another size?", pashto: "بل سایز لرئ؟", pronunciation: "bal saa-YIZ la-RAY?", translit: "bal sā-yíz la-ráy"),
        Row(id: "e-za-yaw-aa-ze-go-ram", kind: .phrase, en: "I'm just looking.", pashto: "زه یوازې ګورم", pronunciation: "za yaw-AA-ze GO-ram", translit: "za yaw-ā́-ze gó-ram"),
        Row(id: "e-za-daa-a-khis-tal-ghwaa-ram", kind: .phrase, en: "I want to buy this.", pashto: "زه دا اخیستل غواړم", pronunciation: "za daa a-khis-TAL ghwaa-RAM", translit: "za dā a-khis-tál ghwā-rám"),
        Row(id: "e-pa-kaart-pay-se-war-ko-laay-sham", kind: .phrase, en: "Can I pay by card?", pashto: "په کارت پیسې ورکولای شم؟", pronunciation: "pa kaart pay-SE war-ko-LAAY sham?", translit: "pa kārt pay-sé war-ko-lā́y sham"),
        Row(id: "e-nagh-de-pay-se-akh-lay", kind: .phrase, en: "Do you accept cash?", pashto: "نغدې پیسې اخلئ؟", pronunciation: "nagh-DE pay-SE akh-LAY?", translit: "nagh-dé pay-sé akh-láy"),
        Row(id: "e-daa-pa-tor-rang-la-ray", kind: .phrase, en: "Do you have this in black?", pashto: "دا په تور رنګ لرئ؟", pronunciation: "daa pa tor rang la-RAY?", translit: "dā pa tor rang la-ráy"),
        Row(id: "e-daa-a-ghos-ta-laay-sham", kind: .phrase, en: "Can I try it on?", pashto: "دا اغوستلای شم؟", pronunciation: "daa a-ghos-ta-LAAY sham?", translit: "dā a-ghos-ta-lā́y sham"),
        Row(id: "e-daa-akh-lam", kind: .phrase, en: "I'll take it.", pashto: "دا اخلم", pronunciation: "daa AKH-lam", translit: "dā ákh-lam"),
        Row(id: "e-ra-seed-raa-ko-laay-shay", kind: .phrase, en: "Can I get a receipt?", pashto: "رسید راکولای شئ؟", pronunciation: "ra-SEED raa-ko-LAAY shay?", translit: "ra-sī́d rā-ko-lā́y shay"),
        Row(id: "e-za-dom-ra-pay-se-na-la-ram", kind: .phrase, en: "I don't have enough money.", pashto: "زه دومره پیسې نه لرم", pronunciation: "za dom-RA pay-SE na la-RAM", translit: "za dom-rá pay-sé na la-rám"),
        Row(id: "e-aa-khir-ye-pa-tso-war-ko-wey", kind: .phrase, en: "What's your best price?", pashto: "آخر یې په څو ورکوې؟", pronunciation: "aa-KHIR ye pa tso war-ko-WEY?", translit: "ā-khír ye pa tso war-ko-wéy"),
    ]
}

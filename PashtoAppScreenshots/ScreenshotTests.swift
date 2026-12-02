import XCTest

/// Opens the home, the lower Home rows, a Numbers learn list and its cards,
/// the Greetings, Travel, and Daily Routine learn lists, the Family screens, a quiz, the
/// celebration, and the word of the day. Light also opens the Greetings list
/// with Bold Text. XL is five tests, so each stays under the runner's limit.
/// Audio buttons are one more test, on SE and Pro Max only.
/// The Time days list is part of XL lists. The shell is tabs, Speak, Profile, and reset.
/// The pronunciation note is its own XL test, plus one note with no letter.
@MainActor
final class ScreenshotTests: XCTestCase {
    override func setUp() {
        super.setUp()
        continueAfterFailure = false
        // The workflow default is 180 seconds, and the allowance is fixed
        // before the test body runs. Dark now walks the phrases card as well,
        // so every screenshot test requests the workflow maximum.
        executionTimeAllowance = 400
    }

    func testLight() {
        capture(variant: "light")
    }

    func testDark() {
        capture(variant: "dark")
    }

    /// Home, Numbers, Greetings, Travel, and the Time days list.
    func testXLLists() {
        executionTimeAllowance = 400
        let app = XCUIApplication()
        let basics = showHome(app, variant: "xl", failure: "home did not load. buttons: \(buttonDump(app))")
        captureHomeAndNumbers(app, variant: "xl")
        app.terminate()
        showHome(app, variant: "xl", failure: "home did not return. buttons: \(buttonDump(app))")
        captureGreetingsAndTravel(app, variant: "xl", basics: basics)
        captureTimeDays(app, basics: basics)
    }

    /// Family, the learn card, the quiz, the celebration, and the word of the day.
    func testXLQuiz() {
        executionTimeAllowance = 400
        let app = XCUIApplication()
        showHome(app, variant: "xl", failure: "home did not load. buttons: \(buttonDump(app))")
        captureFamilyLearnAndQuiz(app, variant: "xl")
        captureCelebration(app, variant: "xl")
        captureDailyWord(app, variant: "xl")
    }

    /// The Food phrase note at the largest type. The card opens on that item
    /// and stays at the top. The first image is taken before any scroll and
    /// shows the title, Skip to practice, and the phrase. The first tip may
    /// still be below the fold. The test then scrolls until that tip is visible
    /// and waits before asserting. The next scroll stops while the last tip
    /// still hangs below the fold. One more scroll brings that tip on screen.
    /// Each tip is fully on screen in at least one of the last two shots.
    func testXLNotes() {
        executionTimeAllowance = 400
        let app = XCUIApplication()
        app.launchArguments = launchArguments(for: "xl") + [
            "-uiTestOpenItem", "e-tsa-ghwaa-rey", "-uiTestNoteStaysAtTop",
        ]
        app.launch()
        let skip = app.buttons["Skip to practice"]
        XCTAssertTrue(
            skip.waitForExistence(timeout: 20),
            "Food phrase card did not open. buttons: \(buttonDump(app))"
        )
        XCTAssertFalse(
            app.descendants(matching: .any)["study-item-missing"].exists,
            "Food phrase item did not resolve"
        )
        let scroll = app.scrollViews["study-card"]
        XCTAssertTrue(scroll.waitForExistence(timeout: 5), "card list is missing")
        let tips = noteTips(in: app)
        for (index, tip) in tips.enumerated() {
            XCTAssertTrue(
                tip.waitForExistence(timeout: 8),
                "tip \(index) did not appear. buttons: \(buttonDump(app))"
            )
        }
        let marks = ["غ:", "ړ:"]
        for (tip, mark) in zip(tips, marks) {
            XCTAssertTrue(tip.label.hasPrefix(mark), "tip label \(tip.label)")
            XCTAssertFalse(
                tip.label.contains("\u{2066}") || tip.label.contains("\u{2069}") || tip.label.contains("\u{200E}"),
                "VoiceOver reads the direction marks: \(tip.label)"
            )
        }
        let title = labeled("Asking for food and drink", in: app)
        let phrase = storedPronunciation("chi-shay ghwaa-REY?", in: app)
        let pashto = labeled("څه شی غواړې؟", in: app)
        XCTAssertTrue(title.waitForExistence(timeout: 5), "note title is missing")
        XCTAssertTrue(phrase.waitForExistence(timeout: 5), "phrase pronunciation is missing")
        XCTAssertTrue(pashto.waitForExistence(timeout: 5), "phrase Pashto is missing")
        XCTAssertTrue(
            waitUntil(timeout: 4) {
                showsOnScreen(title.frame, in: app.frame)
                    && showsOnScreen(skip.frame, in: app.frame)
                    && showsOnScreen(phrase.frame, in: scroll.frame)
                    && title.frame.minY >= scroll.frame.minY - 4
                    && title.frame.minY < scroll.frame.minY + 80
                    && title.frame.minY < skip.frame.minY
                    && skip.frame.minY < phrase.frame.minY
            },
            "top of the notes screen is missing the title, Skip to practice, or the phrase. \(tipDump(tips, scroll: scroll)) title \(title.frame) skip \(skip.frame) phrase \(phrase.frame) pashto \(pashto.frame)"
        )
        settle(0.4)
        shot("notes-learn-xl-top")

        scrollNoteDown(scroll, probe: tips[0]) {
            showsOnScreen(tips[0].frame, in: scroll.frame)
        }
        XCTAssertTrue(
            waitUntil(timeout: 4) {
                showsOnScreen(tips[0].frame, in: scroll.frame)
            },
            "first tip did not scroll into view. \(tipDump(tips, scroll: scroll)) title \(title.frame) skip \(skip.frame) phrase \(phrase.frame)"
        )

        scrollNoteDown(scroll, probe: tips[0], portionCap: 0.1) {
            let window = scroll.frame
            return fullyInside(tips[0].frame, window)
                && tips[0].frame.minY <= window.minY + 220
                && tips[1].frame.maxY > window.maxY + 8
        }
        if fullyInside(tips[1].frame, scroll.frame) {
            for _ in 0..<8 {
                let window = scroll.frame
                if fullyInside(tips[0].frame, window), tips[1].frame.maxY > window.maxY + 8 {
                    break
                }
                nudgeScroll(scroll, revealingLower: false, portion: 0.08)
                settle(0.22)
            }
        }
        XCTAssertTrue(
            fullyInside(tips[0].frame, scroll.frame) && tips[1].frame.maxY > scroll.frame.maxY + 8,
            "middle notes shot has no room left to scroll. \(tipDump(tips, scroll: scroll))"
        )
        settle(0.4)
        let before = tips.map(\.frame)
        let windowBefore = scroll.frame
        shot("notes-learn-xl")

        let lowerStart = tips[1].frame.minY
        scrollNoteDown(scroll, probe: tips[1], movement: tips[0]) {
            fullyInside(tips[1].frame, scroll.frame)
        }
        settle(0.4)
        let after = tips.map(\.frame)
        let windowAfter = scroll.frame
        shot("notes-learn-xl-2")
        XCTAssertLessThan(
            after[1].minY,
            lowerStart - 24,
            "the list did not scroll. \(tipDump(tips, scroll: scroll))"
        )
        XCTAssertTrue(
            fullyInside(after[1], windowAfter),
            "lower tip is not fully on screen. \(tipDump(tips, scroll: scroll))"
        )

        for index in tips.indices {
            let onFirst = fullyInside(before[index], windowBefore)
            let onSecond = fullyInside(after[index], windowAfter)
            XCTAssertTrue(
                onFirst || onSecond,
                "tip \(marks[index]) is not fully inside the window. before \(before[index]) window \(windowBefore) after \(after[index]) window \(windowAfter)"
            )
        }
    }

    /// A note with no letter tip, at the largest type. It is ordinary text.
    func testXLPlainNote() {
        executionTimeAllowance = 400
        let app = XCUIApplication()
        app.launchArguments = launchArguments(for: "xl") + ["-uiTestOpenItem", "e-ta"]
        app.launch()
        XCTAssertTrue(
            app.buttons["Skip to practice"].waitForExistence(timeout: 20),
            "plain note card did not open. buttons: \(buttonDump(app))"
        )
        XCTAssertFalse(
            app.descendants(matching: .any)["study-item-missing"].exists,
            "plain note item did not resolve"
        )
        let tip = app.descendants(matching: .any)["pronunciation-tip-0"]
        XCTAssertTrue(tip.waitForExistence(timeout: 8), "plain note did not appear. buttons: \(buttonDump(app))")
        XCTAssertTrue(
            tip.label.hasPrefix("The t is soft and dental:"),
            "plain note label \(tip.label)"
        )
        XCTAssertFalse(
            tip.label.contains("\u{2066}") || tip.label.contains("\u{2069}") || tip.label.contains("\u{200E}"),
            "VoiceOver reads the direction marks: \(tip.label)"
        )
        XCTAssertFalse(app.descendants(matching: .any)["pronunciation-tip-1"].exists)
        settle(1.2)
        shot("notes-plain-xl")
    }

    /// The Food phrase note at the usual text size, so the columns are visible
    /// under the blue header.
    func testLightNotes() {
        let app = XCUIApplication()
        app.launchArguments = launchArguments(for: "light") + ["-uiTestOpenItem", "e-tsa-ghwaa-rey"]
        app.launch()
        XCTAssertTrue(
            app.buttons["Skip to practice"].waitForExistence(timeout: 20),
            "Food phrase card did not open. buttons: \(buttonDump(app))"
        )
        let tips = noteTips(in: app)
        let marks = ["غ:", "ړ:"]
        for (tip, mark) in zip(tips, marks) {
            XCTAssertTrue(tip.waitForExistence(timeout: 8), "tip \(mark) did not appear")
            XCTAssertTrue(tip.label.hasPrefix(mark), "tip label \(tip.label)")
        }
        XCTAssertTrue(
            storedPronunciation("chi-shay ghwaa-REY?", in: app).waitForExistence(timeout: 5),
            "chi-shay card has no pronunciation"
        )
        XCTAssertTrue(labeled("څه شی غواړې؟", in: app).waitForExistence(timeout: 5))
        settle(1.0)
        shot("chi-shay-light")
        shot("notes-learn-light")
    }

    func testLightShell() {
        captureShell(variant: "light")
    }

    func testDarkShell() {
        captureShell(variant: "dark")
    }

    /// Tabs, Speak, Profile, and the reset dialog at the largest text size.
    func testXLShell() {
        executionTimeAllowance = 400
        captureShell(variant: "xl")
    }

    /// Home category cards on the device named in the screenshot job.
    /// Light, dark, and the largest accessibility text. Fresh progress is `0/n`.
    func testHomeCardsB() {
        executionTimeAllowance = 400
        let token = homeCardsDeviceToken()
        let app = XCUIApplication()
        for variant in ["light", "dark", "xl"] {
            if app.state == .runningForeground {
                app.terminate()
            }
            XCUIDevice.shared.appearance = variant == "dark" ? .dark : .light
            showHome(app, variant: variant, failure: "home cards did not load. buttons: \(buttonDump(app))")
            captureHomeContinue(app, variant: variant, slug: screenshotDeviceSlug())
            let greetings = app.descendants(matching: .any)["u-cat-1"]
            XCTAssertEqual(
                greetings.label,
                "Greetings & Goodbyes, 0 of 5 quizzes completed"
            )
            let numbers = app.descendants(matching: .any)["u-cat-6"]
            XCTAssertTrue(numbers.waitForExistence(timeout: 5), "Numbers card is missing")
            XCTAssertEqual(numbers.label, "Numbers & Counting, 0 of 6 quizzes completed")
            if variant == "xl" {
                scrollHomeCardTowardTop(greetings, in: app)
            }
            settle(0.6)
            shot("home-cards-b-\(token)-\(variant)")
            if variant == "xl", token == "se" {
                let transport = app.descendants(matching: .any)["u-cat-14"]
                if scrollHomeCardIntoView(transport, in: app) {
                    XCTAssertTrue(transport.label.hasPrefix("Transportation & Directions, "))
                    settle(0.3)
                    shot("home-cards-b-se-xl-transport")
                } else {
                    XCTFail(
                        "Transportation & Directions never became visible on SE XL. The required shot home-cards-b-se-xl-transport was not taken. frame \(transport.frame) app \(app.frame)."
                    )
                }
            }
            if variant == "light" {
                revealDailyRoutineOnHome(in: app)
            }
        }
    }

    /// Home & Household and Shopping & Money, plus each words list.
    /// Runs on iPhone SE and iPhone Pro Max. The device is in the filename.
    func testLevel2Categories() {
        executionTimeAllowance = 520
        let slug = requiredScreenshotDevice()
        let app = XCUIApplication()
        for variant in ["light", "dark", "xl"] {
            if app.state == .runningForeground {
                app.terminate()
            }
            let basics = showHome(
                app,
                variant: variant,
                failure: "level 2 home did not load. buttons: \(buttonDump(app))"
            )
            captureLevel2Home(app, variant: variant, slug: slug)
            captureCategoryLearnList(
                app,
                category: "u-cat-12",
                lesson: "l-c12-learn-1",
                title: "Home & Household words",
                pronunciation: "a-paart-MAAN",
                count: "0 of 7 words",
                shotName: "learn-list-home-household-\(slug)-\(variant)"
            )
            popToHome(app, basics: basics)
            captureCategoryLearnList(
                app,
                category: "u-cat-13",
                lesson: "l-c13-learn-1",
                title: "Shopping & Money words",
                pronunciation: "doo-KAAN",
                count: "0 of 6 words",
                shotName: "learn-list-shopping-money-\(slug)-\(variant)"
            )
            popToHome(app, basics: basics)
            if slug == "iphone-se", variant == "light" {
                captureLongestCategoryTitle(app)
                popToHome(app, basics: basics)
            }
        }
    }

    /// Basic Responses & Expressions is the longest category title on a learn list.
    /// On iPhone SE the title has to sit under the back button, still at full size.
    private func captureLongestCategoryTitle(_ app: XCUIApplication) {
        let title = "Basic Responses & Expressions words"
        openInList("u-cat-2", in: app)
        openInList("l-c2-learn-1", in: app)
        XCTAssertTrue(
            app.buttons["Practice lesson"].waitForExistence(timeout: 15),
            "longest category title did not open. buttons: \(buttonDump(app))"
        )
        XCTAssertTrue(app.staticTexts[title].waitForExistence(timeout: 5), "missing \(title)")
        XCTAssertTrue(app.staticTexts["0 of 8 words"].waitForExistence(timeout: 5))
        assertTitleClearsBackButton(title, in: app, stacksOnSE: true)
        settle(0.3)
        shot("learn-list-longest-title-iphone-se-light")
        XCTAssertTrue(app.buttons["Pashto"].waitForExistence(timeout: 5))
        app.buttons["Pashto"].tap()
    }

    /// `iphone-se` and `iphone-pro-max` become the short names in the file.
    private func homeCardsDeviceToken() -> String {
        switch screenshotDeviceSlug() {
        case "iphone-se": return "se"
        case "iphone-pro-max": return "promax"
        default: return screenshotDeviceSlug()
        }
    }

    /// Moves a home card up until its top sits under the status bar.
    /// Accessibility size lets the Pashto header scroll away.
    /// A drag that overshoots stays put. Reversing it on iPhone SE bounced the
    /// card for minutes and pushed the test past its time allowance.
    private func scrollHomeCardTowardTop(_ row: XCUIElement, in app: XCUIApplication) {
        let scroll = app.scrollViews.firstMatch
        XCTAssertTrue(scroll.waitForExistence(timeout: 5), "home list is missing")
        let floor: CGFloat = 64
        let ceiling = max(floor + 80, app.frame.height * 0.38)
        for _ in 0..<6 {
            let frame = row.frame
            if frame.height > 1, frame.minY >= floor, frame.minY <= ceiling {
                return
            }
            if frame.height > 1, frame.minY < floor {
                return
            }
            let gap = frame == .zero ? app.frame.height * 0.45 : max(40, frame.minY - 96)
            let portion = min(CGFloat(0.28), max(CGFloat(0.10), gap / max(app.frame.height, 1)))
            nudgeScroll(scroll, revealingLower: true, portion: portion)
        }
    }

    /// Scrolls downward until a lower home card sits on screen.
    /// Stops after a few long drags. The old 40 short drags walked
    /// Transportation to the top of an iPhone SE and ran past the test allowance.
    private func scrollHomeCardIntoView(_ row: XCUIElement, in app: XCUIApplication) -> Bool {
        guard row.waitForExistence(timeout: 5) else { return false }
        let scroll = app.scrollViews.firstMatch
        guard scroll.waitForExistence(timeout: 5) else { return false }
        let top = app.frame.height * 0.18
        let bottom = app.frame.height * 0.72
        for _ in 0..<8 {
            let frame = row.frame
            if frame.height > 1, frame.minY < bottom, frame.maxY > top, frame.minX >= -1, frame.maxX <= app.frame.width + 1 {
                return true
            }
            nudgeScroll(scroll, revealingLower: true, portion: 0.34)
        }
        return false
    }

    /// Category overview in light, dark, and accessibility large text.
    /// The device slug is written by the screenshot job.
    func testCategoryOverview() {
        executionTimeAllowance = 400
        let slug = screenshotDeviceSlug()
        let app = XCUIApplication()
        for variant in ["light", "dark", "xl"] {
            if app.state == .runningForeground {
                app.terminate()
            }
            app.launchArguments = launchArguments(for: variant) + ["-PashtoScreenshotCategoryOverview"]
            XCUIDevice.shared.appearance = variant == "dark" ? .dark : .light
            app.launch()
            let introducing = app.descendants(matching: .any)["l-basics-learn-1"]
            XCTAssertTrue(
                introducing.waitForExistence(timeout: 20),
                "Category overview did not show Introducing Yourself"
            )
            XCTAssertTrue(introducing.label.contains("Introducing Yourself"))
            XCTAssertTrue(introducing.label.contains("8 expressions"))
            XCTAssertTrue(introducing.label.contains("In progress"))
            XCTAssertTrue(app.staticTexts["Not started"].exists)
            XCTAssertTrue(app.staticTexts["Completed"].exists)
            XCTAssertTrue(app.staticTexts["Needs review"].exists)
            XCTAssertTrue(app.staticTexts["1 of 3 quizzes completed"].exists)
            XCTAssertTrue(app.staticTexts["Start speaking Pashto"].exists)
            XCTAssertTrue(app.staticTexts["The Basics"].exists)
            XCTAssertTrue(app.descendants(matching: .any)["category-back"].exists)
            if variant == "xl" {
                let scroll = app.scrollViews.firstMatch
                XCTAssertTrue(scroll.waitForExistence(timeout: 5), "category list is missing")
                for _ in 0..<16 {
                    if fullyInside(introducing.frame, scroll.frame) { break }
                    let frame = introducing.frame
                    nudgeScroll(
                        scroll,
                        revealingLower: frame == .zero || frame.maxY > scroll.frame.maxY - 8,
                        portion: 0.16
                    )
                }
                XCTAssertTrue(
                    fullyInside(introducing.frame, scroll.frame),
                    "category row is not fully on screen, including its status. row \(introducing.frame) scroll \(scroll.frame)"
                )
            }
            shot("category-overview-\(variant)-\(slug)")
        }
    }

    /// Saved row and the empty Saved screen. The device name is in the file.
    func testSavedRowAndEmpty() {
        executionTimeAllowance = 400
        let slug = requiredScreenshotDevice()
        captureSavedShot(
            flag: "-PashtoScreenshotSavedRow",
            slug: slug,
            name: "learn-saved-row",
            probe: "saved-row"
        ) { app, _ in
            let row = app.descendants(matching: .any)["saved-row"]
            let first = app.descendants(matching: .any)["u-cat-1"]
            XCTAssertTrue(row.label.contains("Saved"), "saved row label \(row.label)")
            XCTAssertTrue(row.label.contains("5 saved"), "saved row count \(row.label)")
            XCTAssertTrue(
                first.waitForExistence(timeout: 8),
                "Learn is missing its categories. buttons: \(buttonDump(app))"
            )
            XCTAssertTrue(
                app.descendants(matching: .any)["u-cat-2"].exists,
                "Learn has no second category"
            )
            let scroll = app.scrollViews.firstMatch
            for _ in 0..<6 {
                if showsOnScreen(first.frame, in: app.frame) { break }
                guard fullyInside(row.frame, app.frame), scroll.exists else { break }
                nudgeScroll(scroll, revealingLower: true, portion: 0.1)
            }
            XCTAssertTrue(
                fullyInside(row.frame, app.frame),
                "saved row is off screen. row \(row.frame) app \(app.frame)"
            )
            XCTAssertTrue(
                showsOnScreen(first.frame, in: app.frame),
                "first category is off screen. category \(first.frame) row \(row.frame)"
            )
            XCTAssertGreaterThan(
                first.frame.minY,
                row.frame.minY,
                "category is not below the Saved row. category \(first.frame) row \(row.frame)"
            )
        }
        captureSavedShot(
            flag: "-PashtoScreenshotSavedEmpty",
            slug: slug,
            name: "saved-empty",
            probe: "saved-empty"
        ) { app, _ in
            XCTAssertTrue(shows("Nothing saved yet", in: app))
            XCTAssertTrue(shows("Save words to practice later", in: app))
            XCTAssertTrue(app.buttons["Browse lessons"].exists)
            XCTAssertTrue(app.buttons["Learn"].exists)
        }
        assertSavedHasOneBackButton()
    }

    /// The real Learn stack. Saved keeps its own back control and hides the system one.
    private func assertSavedHasOneBackButton() {
        let app = XCUIApplication()
        if app.state == .runningForeground {
            app.terminate()
        }
        app.launchArguments = launchArguments(for: "light") + ["-PashtoScreenshotSavedRow"]
        XCUIDevice.shared.appearance = .light
        app.launch()
        let row = app.descendants(matching: .any)["saved-row"]
        XCTAssertTrue(row.waitForExistence(timeout: 20), "Saved row did not appear. buttons: \(buttonDump(app))")
        XCTAssertTrue(row.isHittable, "Saved row is not on screen")
        row.tap()
        let title = app.staticTexts["Saved"]
        XCTAssertTrue(title.waitForExistence(timeout: 8), "Saved list did not open. buttons: \(buttonDump(app))")
        let back = app.buttons["saved-back"]
        XCTAssertTrue(back.waitForExistence(timeout: 5), "Saved is missing ‹ Learn")
        let aboveTitle = app.buttons.allElementsBoundByIndex.filter { button in
            button.frame.width > 1 && button.frame.minY >= 0 && button.frame.maxY <= title.frame.minY + 1
        }
        XCTAssertEqual(
            aboveTitle.count,
            1,
            "Saved should have one back button, found \(aboveTitle.map { $0.identifier.isEmpty ? $0.label : $0.identifier })"
        )
        XCTAssertEqual(aboveTitle.first?.identifier, "saved-back")
    }

    /// Saved list across categories, and one row open on Saved.
    func testSavedListAndExpanded() {
        executionTimeAllowance = 400
        let slug = requiredScreenshotDevice()
        captureSavedShot(
            flag: "-PashtoScreenshotSavedList",
            slug: slug,
            name: "saved-list",
            probe: "saved-list"
        ) { app, _ in
            XCTAssertTrue(shows("Greetings & Goodbyes", in: app))
            XCTAssertTrue(shows("Family Members", in: app))
            XCTAssertTrue(shows("Hello", in: app))
            XCTAssertTrue(shows("Mother", in: app))
            assertSavedFilters(onScreenIn: app)
            XCTAssertTrue(shows("5 saved", in: app))
        }
        captureSavedShot(
            flag: "-PashtoScreenshotSavedExpanded",
            slug: slug,
            name: "saved-row-expanded",
            probe: "saved-toggle"
        ) { app, _ in
            let toggle = app.buttons["saved-toggle"]
            revealInside(toggle, in: app)
            XCTAssertTrue(
                fullyInside(toggle.frame, app.frame),
                "Saved button is off screen. button \(toggle.frame) app \(app.frame)"
            )
            XCTAssertTrue(
                toggle.label == "Saved" || toggle.label.hasPrefix("Saved"),
                "expanded row should read Saved, label \(toggle.label)"
            )
            XCTAssertFalse(toggle.label == "Save", "expanded row still reads Save")
            XCTAssertGreaterThanOrEqual(
                toggle.frame.height,
                44 - 0.01,
                "Save button is under 44 pt (\(toggle.frame.height))"
            )
            pinNearTop(app.descendants(matching: .any)["e-salam"], in: app)
        }
    }

    /// Puts the open row's word line at the top of the list before the shot.
    /// Measuring the Save button can scroll past Hello at the largest type.
    private func pinNearTop(_ element: XCUIElement, in app: XCUIApplication) {
        let scroll = app.scrollViews.firstMatch
        XCTAssertTrue(element.waitForExistence(timeout: 5), "row did not appear")
        for _ in 0..<36 {
            let frame = element.frame
            let top = scroll.exists ? scroll.frame.minY : 0
            if frame.height > 1, frame.minY >= top - 2, frame.minY <= top + 36 {
                return
            }
            let revealingLower = frame.height > 1 && frame.minY > top + 36
            if scroll.exists {
                nudgeScroll(scroll, revealingLower: revealingLower, portion: 0.16)
            }
        }
        XCTFail("row top stayed off the list top. frame \(element.frame) scroll \(scroll.frame)")
    }

    /// One open Learn row with both sections, a pronunciation-only row, a Save-only
    /// row, and an expanded Saved row. SE and Pro Max, light, dark, and XL.
    func testWordRowDetails() {
        executionTimeAllowance = 760
        let slug = requiredScreenshotDevice()
        captureDetailShot(
            flag: "-PashtoScreenshotWordDetailsBoth",
            slug: slug,
            name: "word-row-both",
            probe: "word-detail"
        ) { app in
            XCTAssertTrue(shows("Pronunciation guide", in: app))
            XCTAssertTrue(shows("Usage", in: app))
            XCTAssertTrue(shows("Informal, to one person", in: app))
            XCTAssertTrue(shows("The t is soft and dental: the tongue touches the back of the upper front teeth. It is not the English th. Short, weak vowel, like the a in about.", in: app))
            let row = app.descendants(matching: .any)["e-ta"]
            XCTAssertEqual(row.value as? String, "Expanded")
            bringOnScreen(labeled("Pronunciation guide", in: app), in: app)
            assertSaveButton("Save", in: app, reveal: false)
            assertFutureSectionsStayHidden(in: app)
            XCTAssertEqual(app.buttons.matching(identifier: "saved-toggle").count, 1)
        }
        captureDetailShot(
            flag: "-PashtoScreenshotWordDetailsPronunciation",
            slug: slug,
            name: "word-row-pronunciation",
            probe: "word-detail"
        ) { app in
            XCTAssertTrue(shows("Pronunciation guide", in: app))
            XCTAssertTrue(shows("غ: gh, a voiced kh, close to French r.", in: app))
            XCTAssertFalse(shows("Usage", in: app))
            let row = app.descendants(matching: .any)["e-hagha"]
            XCTAssertEqual(row.value as? String, "Expanded")
            bringOnScreen(labeled("Pronunciation guide", in: app), in: app)
            assertSaveButton("Save", in: app, reveal: false)
            assertFutureSectionsStayHidden(in: app)
            XCTAssertEqual(app.buttons.matching(identifier: "saved-toggle").count, 1)
        }
        captureDetailShot(
            flag: "-PashtoScreenshotWordDetailsSave",
            slug: slug,
            name: "word-row-save",
            probe: "word-detail"
        ) { app in
            XCTAssertFalse(shows("Pronunciation guide", in: app))
            XCTAssertFalse(shows("Usage", in: app))
            let row = app.descendants(matching: .any)["e-num"]
            XCTAssertEqual(row.value as? String, "Expanded")
            assertSaveButton("Save", in: app, reveal: true)
            assertFutureSectionsStayHidden(in: app)
            XCTAssertEqual(app.buttons.matching(identifier: "saved-toggle").count, 1)
        }
        captureDetailShot(
            flag: "-PashtoScreenshotWordDetailsSaved",
            slug: slug,
            name: "word-row-saved",
            probe: "word-detail"
        ) { app in
            XCTAssertTrue(shows("Pronunciation guide", in: app))
            XCTAssertTrue(shows("Usage", in: app))
            XCTAssertTrue(shows("Formal greeting", in: app))
            let row = app.descendants(matching: .any)["e-assalamu-alaykum"]
            XCTAssertEqual(row.value as? String, "Expanded")
            assertSaveButton("Saved", in: app, reveal: false)
            assertFutureSectionsStayHidden(in: app)
            XCTAssertEqual(app.buttons.matching(identifier: "saved-toggle").count, 1)
            // Measuring Saved scrolls to the button. This row is taller than
            // the phone, so that leaves Usage, or a cut pronunciation, at the
            // top. Put the word line back at the top of the list.
            pinNearTop(row, in: app)
        }
    }

    /// Scrolls until the element overlaps the window, then stops.
    private func bringOnScreen(_ element: XCUIElement, in app: XCUIApplication) {
        XCTAssertTrue(element.waitForExistence(timeout: 5), "missing \(element)")
        let scroll = app.scrollViews.firstMatch
        for _ in 0..<20 {
            if showsOnScreen(element.frame, in: app.frame) { return }
            let lower = element.frame == .zero || element.frame.minY >= app.frame.midY
            if scroll.exists {
                nudgeScroll(scroll, revealingLower: lower, portion: 0.2)
            } else if lower {
                app.swipeUp(velocity: .slow)
            } else {
                app.swipeDown(velocity: .slow)
            }
        }
    }

    private func assertSaveButton(_ label: String, in app: XCUIApplication, reveal: Bool) {
        let toggle = app.buttons["saved-toggle"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 5), "Save button is missing")
        if reveal {
            revealInside(toggle, in: app)
        }
        XCTAssertTrue(
            toggle.label == label || toggle.label.hasPrefix(label),
            "Save button reads \(toggle.label)"
        )
        XCTAssertGreaterThanOrEqual(
            toggle.frame.height,
            44 - 0.01,
            "Save button is under 44 pt (\(toggle.frame.height))"
        )
    }

    private func assertFutureSectionsStayHidden(in app: XCUIApplication) {
        XCTAssertFalse(shows("Example", in: app))
        XCTAssertFalse(shows("Formal / informal", in: app))
        XCTAssertFalse(shows("Dialect note", in: app))
    }

    private func captureDetailShot(
        flag: String,
        slug: String,
        name: String,
        probe: String,
        check: (XCUIApplication) -> Void
    ) {
        let app = XCUIApplication()
        for variant in ["light", "dark", "xl"] {
            if app.state == .runningForeground {
                app.terminate()
            }
            let filename = "\(name)-\(slug)-\(variant)"
            app.launchArguments = launchArguments(for: variant) + [flag]
            XCUIDevice.shared.appearance = variant == "dark" ? .dark : .light
            app.launch()
            let marker = app.descendants(matching: .any)[probe]
            guard marker.waitForExistence(timeout: 20) else {
                XCTFail("Missing shot \(filename). \(probe) did not appear. buttons: \(buttonDump(app))")
                continue
            }
            if app.descendants(matching: .any)["word-details-missing"].exists || app.descendants(matching: .any)["saved-missing"].exists {
                XCTFail("Missing shot \(filename). The course did not load.")
                continue
            }
            settle(0.3)
            check(app)
            settle(0.4)
            shot(filename)
        }
    }

    private func shows(_ label: String, in app: XCUIApplication) -> Bool {
        // The subscript treats the string as an identifier and rejects anything
        // longer than 128 characters. A long label is matched as a label.
        if label.count <= 120 {
            return app.descendants(matching: .any)[label].exists
        }
        let exact = NSPredicate(format: "label == %@", label)
        return app.descendants(matching: .any).matching(exact).firstMatch.exists
    }

    /// All, Words, and Phrases stay whole and on the Saved list.
    private func assertSavedFilters(onScreenIn app: XCUIApplication) {
        for title in ["All", "Words", "Phrases"] {
            let chip = app.buttons[title]
            XCTAssertTrue(chip.exists, "missing filter \(title). buttons: \(buttonDump(app))")
            XCTAssertEqual(chip.label, title, "filter text changed \(chip.label)")
            XCTAssertGreaterThanOrEqual(chip.frame.height, 44, "\(title) is under 44 pt")
            XCTAssertTrue(
                fullyInside(chip.frame, app.frame),
                "\(title) is off screen. chip \(chip.frame) app \(app.frame)"
            )
        }
    }

    /// Scrolls until the control is fully inside the window.
    private func revealInside(_ element: XCUIElement, in app: XCUIApplication) {
        let scroll = app.scrollViews.firstMatch
        for _ in 0..<24 {
            if fullyInside(element.frame, app.frame) { return }
            let frame = element.frame
            let lower = frame == .zero || frame.maxY > app.frame.maxY - 12
            if scroll.exists {
                nudgeScroll(scroll, revealingLower: lower, portion: 0.18)
            } else if lower {
                app.swipeUp(velocity: .slow)
            } else {
                app.swipeDown(velocity: .slow)
            }
        }
    }

    private func requiredScreenshotDevice() -> String {
        let slug = screenshotDeviceSlug()
        if slug == "iphone-se" || slug == "iphone-pro-max" {
            return slug
        }
        XCTFail("Missing screenshot device. Expected iphone-se or iphone-pro-max, got \(slug)")
        return slug
    }

    private func captureSavedShot(
        flag: String,
        slug: String,
        name: String,
        probe: String,
        check: (XCUIApplication, String) -> Void
    ) {
        let app = XCUIApplication()
        for variant in ["light", "dark", "xl"] {
            if app.state == .runningForeground {
                app.terminate()
            }
            let filename = "\(name)-\(slug)-\(variant)"
            app.launchArguments = launchArguments(for: variant) + [flag]
            XCUIDevice.shared.appearance = variant == "dark" ? .dark : .light
            app.launch()
            let marker = app.descendants(matching: .any)[probe]
            guard marker.waitForExistence(timeout: 20) else {
                XCTFail("Missing shot \(filename). \(probe) did not appear. buttons: \(buttonDump(app))")
                continue
            }
            if app.descendants(matching: .any)["saved-missing"].exists {
                XCTFail("Missing shot \(filename). The course did not load.")
                continue
            }
            settle(0.3)
            check(app, variant)
            settle(0.4)
            shot(filename)
        }
    }

    /// Continue card. SE XL must keep Goodbyes whole.
    private func captureHomeContinue(_ app: XCUIApplication, variant: String, slug: String) {
        let filename = "home-continue-\(slug)-\(variant)"
        let card = app.buttons["continue-lesson"]
        guard card.waitForExistence(timeout: 8) else {
            XCTFail("Missing shot \(filename). Continue card did not appear. buttons: \(buttonDump(app))")
            return
        }
        scrollHomeCardTowardTop(card, in: app)
        settle(0.3)
        shot(filename)
        XCTAssertTrue(card.label.contains("Goodbyes"), "Continue label \(card.label)")
        XCTAssertEqual(
            card.label.components(separatedBy: "Greetings & Goodbyes").count,
            2,
            "Continue repeats the category. label \(card.label)"
        )
        XCTAssertFalse(card.label.contains("\u{00AD}"), "Continue hyphenated a word. label \(card.label)")
        if variant == "xl", slug == "iphone-se" {
            XCTAssertGreaterThan(card.frame.height, 44, "Continue card has no height")
            XCTAssertTrue(
                card.frame.minY >= 0 && card.frame.minY < app.frame.height * 0.55,
                "SE XL Continue card is off screen, so Goodbyes cannot be checked. frame \(card.frame) app \(app.frame)"
            )
            XCTAssertFalse(card.label.contains("Good-"), "Goodbyes is broken. label \(card.label)")
        }
    }

    private func screenshotDeviceSlug() -> String {
        let file = (try? String(contentsOf: URL(fileURLWithPath: "/tmp/pashto-screenshot-device.txt"), encoding: .utf8)) ?? ""
        let trimmed = file.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty { return trimmed }
        if let env = ProcessInfo.processInfo.environment["PASHT_SCREENSHOT_DEVICE"], !env.isEmpty {
            return env
        }
        return "iphone"
    }

    private func capture(variant: String) {
        let app = XCUIApplication()
        let basics = showHome(app, variant: variant, failure: "home did not load. buttons: \(buttonDump(app))")
        captureHomeAndNumbers(app, variant: variant)
        app.terminate()
        showHome(app, variant: variant, failure: "home did not return. buttons: \(buttonDump(app))")
        captureGreetingsAndTravel(app, variant: variant, basics: basics)
        if variant == "light" {
            captureFoodDrinksLearn(app, basics: basics)
        }
        captureFamilyLearnAndQuiz(app, variant: variant)
        captureCelebration(app, variant: variant)
        captureDailyWord(app, variant: variant)
        captureBoldText(app, variant: variant, basics: basics)
    }

    /// `failure` is built only if home does not appear. The call sites include
    /// `buttonDump(app)`, which crashes if it runs before `launch`.
    @discardableResult
    private func showHome(
        _ app: XCUIApplication,
        variant: String,
        failure: @autoclosure () -> String
    ) -> XCUIElement {
        app.launchArguments = launchArguments(for: variant)
        app.launch()
        let basics = app.descendants(matching: .any)["u-cat-1"]
        if !basics.waitForExistence(timeout: 20), app.buttons["Start review"].exists {
            app.buttons["Start review"].tap()
        }
        XCTAssertTrue(basics.waitForExistence(timeout: 30), failure())
        return basics
    }

    private func captureHomeAndNumbers(_ app: XCUIApplication, variant: String) {
        settle()
        shot("home-\(variant)")

        revealNewCategories(in: app)
        settle()
        shot("home-new-categories-\(variant)")
        if variant == "xl" {
            revealDailyRoutineOnHome(in: app)
            settle()
            shot("home-new-categories-xl-daily-routine")
            // A window swipe misses this list while the XL header is tall.
            scrollHomeUpTo("u-cat-6", in: app)
        }
        tap("u-cat-6", in: app)
        tap("l-numbers-learn-one-to-five", in: app)
        XCTAssertTrue(
            app.buttons["Practice lesson"].waitForExistence(timeout: 15),
            "Numbers learn list did not open. buttons: \(buttonDump(app))"
        )
        XCTAssertTrue(app.staticTexts["yaw"].waitForExistence(timeout: 5), "Numbers list has no pronunciation")
        XCTAssertTrue(app.staticTexts["0 of 5 words"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Play"].waitForExistence(timeout: 5), "Numbers list has no Play button")
        settle(1.0)
        shot("learn-list-numbers-\(variant)")
        let numbersCards = app.buttons["Flashcards"]
        XCTAssertTrue(numbersCards.waitForExistence(timeout: 5), "Numbers list has no flashcards")
        reveal(numbersCards, in: app)
        numbersCards.tap()
        XCTAssertTrue(
            app.buttons["Skip to practice"].waitForExistence(timeout: 15),
            "Numbers learn card did not open. buttons: \(buttonDump(app))"
        )
        XCTAssertTrue(app.staticTexts["yaw"].waitForExistence(timeout: 5), "Numbers card has no pronunciation")
        settle(1.0)
        shot("numbers-learn-\(variant)")
    }

    private func captureGreetingsAndTravel(_ app: XCUIApplication, variant: String, basics: XCUIElement) {
        tap("u-cat-2", in: app)
        tap("l-basics-learn-polite", in: app)
        XCTAssertTrue(
            app.buttons["Practice lesson"].waitForExistence(timeout: 15),
            "Polite words learn list did not open. buttons: \(buttonDump(app))"
        )
        XCTAssertTrue(app.staticTexts["Yes, no and polite words"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Play"].waitForExistence(timeout: 5), "Polite words list has no Play button")
        XCTAssertTrue(app.staticTexts["kha"].waitForExistence(timeout: 5), "Polite words list has no pronunciation")
        XCTAssertTrue(
            storedPronunciation("ma-NA-na", in: app).waitForExistence(timeout: 5),
            "Polite words list has no stressed pronunciation"
        )
        XCTAssertTrue(app.staticTexts["0 of 6 words"].waitForExistence(timeout: 5))
        revealLabel("ma-NA-na", in: app)
        settle(1.0)
        shot("learn-list-\(variant)")
        XCTAssertTrue(app.buttons["Pashto"].waitForExistence(timeout: 5))
        app.buttons["Pashto"].tap()
        popToHome(app, basics: basics)

        openCategory("u-cat-1", showing: "l-greetings-phrases-hello", in: app)
        tap("l-greetings-phrases-hello", in: app)
        XCTAssertTrue(
            app.buttons["Skip to practice"].waitForExistence(timeout: 15),
            "Phrases card did not open. buttons: \(buttonDump(app))"
        )
        settle(1.0)
        shot("phrases-tab-\(variant)")
        XCTAssertTrue(app.buttons["Pashto"].waitForExistence(timeout: 5))
        app.buttons["Pashto"].tap()
        popToHome(app, basics: basics)

        tap("u-cat-14", in: app)
        tap("l-travel-learn-around", in: app)
        XCTAssertTrue(
            app.buttons["Practice lesson"].waitForExistence(timeout: 15),
            "Travel learn list did not open. buttons: \(buttonDump(app))"
        )
        XCTAssertTrue(
            storedPronunciation("ho-TAL", in: app).waitForExistence(timeout: 5),
            "Travel list has no stressed pronunciation"
        )
        revealLabel("ho-TAL", in: app)
        settle(1.0)
        shot("learn-list-travel-\(variant)")
        XCTAssertTrue(app.buttons["Pashto"].waitForExistence(timeout: 5))
        app.buttons["Pashto"].tap()
        popToHome(app, basics: basics)

        captureDailyRoutineLearn(app, variant: variant, basics: basics)
    }

    /// The Daily Routine word list, the same kind of shot as the Travel list.
    private func captureDailyRoutineLearn(_ app: XCUIApplication, variant: String, basics: XCUIElement) {
        // The XL home list ignores a window swipe, so scroll the list itself.
        openInList("u-cat-11", in: app)
        openInList("l-c11-learn-1", in: app)
        XCTAssertTrue(
            app.buttons["Practice lesson"].waitForExistence(timeout: 15),
            "Daily Routine learn list did not open. buttons: \(buttonDump(app))"
        )
        XCTAssertTrue(app.staticTexts["Daily Routine words"].waitForExistence(timeout: 5))
        XCTAssertTrue(
            storedPronunciation("paa-tse-DAL", in: app).waitForExistence(timeout: 5),
            "Daily Routine list has no stressed pronunciation"
        )
        revealLabel("paa-tse-DAL", in: app)
        settle(1.0)
        shot("learn-list-daily-routine-\(variant)")
        XCTAssertTrue(app.buttons["Pashto"].waitForExistence(timeout: 5))
        app.buttons["Pashto"].tap()
        popToHome(app, basics: basics)
    }

    /// Scrolls until Home & Household and Shopping & Money are both on the home list.
    private func captureLevel2Home(_ app: XCUIApplication, variant: String, slug: String) {
        let home = app.descendants(matching: .any)["u-cat-12"]
        let shopping = app.descendants(matching: .any)["u-cat-13"]
        XCTAssertTrue(home.waitForExistence(timeout: 15), "Home & Household card is missing. buttons: \(buttonDump(app))")
        XCTAssertTrue(shopping.waitForExistence(timeout: 5), "Shopping & Money card is missing. buttons: \(buttonDump(app))")
        let scroll = app.scrollViews.firstMatch
        XCTAssertTrue(scroll.waitForExistence(timeout: 5), "home list is missing. buttons: \(buttonDump(app))")
        for _ in 0..<8 {
            if level2PairIsVisible(home, shopping, in: app) { break }
            let shop = shopping.frame
            let homeFrame = home.frame
            let height = app.frame.height
            let shoppingBelow = shop.height < 2 || shop.maxY > height * 0.94 || shop.minY > height * 0.8
            let homeTooHigh = homeFrame.height > 1 && homeFrame.minY < height * 0.06
            if shoppingBelow {
                nudgeScroll(scroll, revealingLower: true, portion: 0.24)
            } else if homeTooHigh {
                nudgeScroll(scroll, revealingLower: false, portion: 0.12)
            } else {
                break
            }
        }
        XCTAssertTrue(
            level2PairIsVisible(home, shopping, in: app),
            "Home & Household and Shopping & Money are not both on screen. home \(home.frame) shopping \(shopping.frame) app \(app.frame)"
        )
        XCTAssertTrue(home.label.contains("Home & Household"), "home label \(home.label)")
        XCTAssertTrue(shopping.label.contains("Shopping & Money"), "shopping label \(shopping.label)")
        XCTAssertFalse(home.label.contains("\u{00AD}"), "Home & Household is hyphenated. \(home.label)")
        XCTAssertFalse(shopping.label.contains("\u{00AD}"), "Shopping & Money is hyphenated. \(shopping.label)")
        settle(0.4)
        shot("home-level2-cat12-13-\(slug)-\(variant)")
    }

    /// Both titles are on screen, with Home & Household above Shopping & Money.
    private func level2PairIsVisible(_ home: XCUIElement, _ shopping: XCUIElement, in app: XCUIApplication) -> Bool {
        let homeFrame = home.frame
        let shopFrame = shopping.frame
        guard homeFrame.width > 1, homeFrame.height > 1, shopFrame.width > 1, shopFrame.height > 1 else {
            return false
        }
        let height = app.frame.height
        let top = height * 0.05
        let homeOn = homeFrame.minY >= top && homeFrame.minY < height * 0.72 && homeFrame.maxY > top
        let shopOn = shopFrame.minY > homeFrame.minY + 4 && shopFrame.minY < height * 0.92
        return homeOn && shopOn && homeFrame.maxX <= app.frame.width + 2
    }

    /// A category words list, the same kind of shot as Daily Routine.
    private func captureCategoryLearnList(
        _ app: XCUIApplication,
        category: String,
        lesson: String,
        title: String,
        pronunciation: String,
        count: String,
        shotName: String
    ) {
        openInList(category, in: app)
        openInList(lesson, in: app)
        XCTAssertTrue(
            app.buttons["Practice lesson"].waitForExistence(timeout: 15),
            "\(title) did not open. buttons: \(buttonDump(app))"
        )
        XCTAssertTrue(app.staticTexts[title].waitForExistence(timeout: 5), "missing title \(title)")
        XCTAssertTrue(app.staticTexts[count].waitForExistence(timeout: 5), "missing \(count)")
        XCTAssertTrue(app.buttons["Play"].waitForExistence(timeout: 5), "\(title) has no Play button")
        let spoken = storedPronunciation(pronunciation, in: app)
        XCTAssertTrue(spoken.waitForExistence(timeout: 5), "\(title) has no \(pronunciation)")
        revealLabel(pronunciation, in: app)
        assertTitleClearsBackButton(title, in: app, stacksOnSE: true)
        settle(0.4)
        shot(shotName)
        XCTAssertTrue(app.buttons["Pashto"].waitForExistence(timeout: 5))
        app.buttons["Pashto"].tap()
    }

    /// The Food & Drinks learn list: juice is the first word.
    private func captureFoodDrinksLearn(_ app: XCUIApplication, basics: XCUIElement) {
        tap("u-cat-9", in: app)
        XCTAssertTrue(
            app.staticTexts["Food & Drinks"].waitForExistence(timeout: 10),
            "Food & Drinks category did not open. buttons: \(buttonDump(app))"
        )
        tap("l-c9-learn-1", in: app)
        XCTAssertTrue(
            app.buttons["Practice lesson"].waitForExistence(timeout: 15),
            "Food & Drinks learn list did not open. buttons: \(buttonDump(app))"
        )
        XCTAssertTrue(app.staticTexts["Food & Drinks words"].waitForExistence(timeout: 5))
        XCTAssertTrue(
            storedPronunciation("joos", in: app).waitForExistence(timeout: 5),
            "Food list has no juice pronunciation"
        )
        settle(1.0)
        shot("food-drinks-learn-light")
        XCTAssertTrue(app.buttons["Pashto"].waitForExistence(timeout: 5))
        app.buttons["Pashto"].tap()
        popToHome(app, basics: basics)
    }

    private func captureFamilyLearnAndQuiz(_ app: XCUIApplication, variant: String) {
        tap("u-cat-5", in: app)
        let mother = app.descendants(matching: .any)["e-mor"]
        XCTAssertTrue(mother.waitForExistence(timeout: 15), "Family word list did not load. buttons: \(buttonDump(app))")
        reveal(mother, in: app)
        settle()
        shot("family-\(variant)")

        tap("l-family-learn-members", in: app)
        XCTAssertTrue(
            app.buttons["Practice lesson"].waitForExistence(timeout: 15),
            "Family learn list did not open. buttons: \(buttonDump(app))"
        )
        XCTAssertTrue(app.staticTexts["0 of 10 words"].waitForExistence(timeout: 5))
        if variant == "light" || variant == "xl" {
            settle(1.0)
            shot("learn-list-family-\(variant)")
        }
        let cards = app.buttons["Flashcards"]
        XCTAssertTrue(cards.waitForExistence(timeout: 5))
        reveal(cards, in: app)
        cards.tap()
        XCTAssertTrue(
            app.buttons["Skip to practice"].waitForExistence(timeout: 15),
            "Learn card did not open. buttons: \(buttonDump(app))"
        )
        XCTAssertTrue(
            storedPronunciation("mor", in: app).waitForExistence(timeout: 5),
            "Learn card has no pronunciation"
        )
        settle(1.0)
        shot("learn-\(variant)")

        XCTAssertTrue(app.buttons["Pashto"].waitForExistence(timeout: 5))
        app.buttons["Pashto"].tap()
        XCTAssertTrue(
            app.buttons["Practice lesson"].waitForExistence(timeout: 10),
            "Family learn list did not return. buttons: \(buttonDump(app))"
        )
        app.buttons["Pashto"].tap()

        let practice = app.descendants(matching: .any)["l-family-1"]
        XCTAssertTrue(practice.waitForExistence(timeout: 15), "Family page did not return. buttons: \(buttonDump(app))")
        reveal(practice, in: app)
        practice.tap()
        XCTAssertTrue(waitForQuiz(app), "quiz did not appear. buttons: \(buttonDump(app))")
        settle(1.2)
        shot("quiz-\(variant)")
    }

    private func captureCelebration(_ app: XCUIApplication, variant: String) {
        app.terminate()
        app.launchArguments = launchArguments(for: variant) + ["-PashtoScreenshotCelebration"]
        app.launch()
        let praise = storedPronunciation("DE-ra kha", in: app)
        XCTAssertTrue(
            praise.waitForExistence(timeout: 20),
            "celebration did not appear. buttons: \(buttonDump(app))"
        )
        XCTAssertTrue(app.buttons["Continue"].waitForExistence(timeout: 5))
        settle(0.6)
        shot("celebration-\(variant)")
    }

    private func captureDailyWord(_ app: XCUIApplication, variant: String) {
        app.terminate()
        app.launchArguments = launchArguments(for: variant) + ["-PashtoScreenshotDailyWord"]
        app.launch()
        XCTAssertTrue(
            app.staticTexts["Word of the day"].waitForExistence(timeout: 20),
            "word of the day did not appear. buttons: \(buttonDump(app))"
        )
        let dailyPronunciation = app.descendants(matching: .any).matching(
            NSPredicate(format: "label CONTAINS %@", "ma-NA-na")
        ).firstMatch
        XCTAssertTrue(dailyPronunciation.waitForExistence(timeout: 5), "word of the day has no pronunciation")
        settle(0.6)
        shot("word-of-the-day-\(variant)")
    }

    private func noteTips(in app: XCUIApplication) -> [XCUIElement] {
        (0..<2).map { index in
            app.descendants(matching: .any)["pronunciation-tip-\(index)"]
        }
    }

    /// Moves the note list until `condition` is true.
    ///
    /// A long press with a slow velocity did not move this list, so the drag
    /// is the short one the home list uses. When that stays put, a second
    /// drag starts further up the same list. Scrolling back corrects an overshoot.
    private func scrollNoteDown(
        _ scroll: XCUIElement,
        probe: XCUIElement,
        movement: XCUIElement? = nil,
        portionCap: CGFloat = 0.2,
        until condition: () -> Bool
    ) {
        let tracker = movement ?? probe
        var stuck = 0
        for _ in 0..<18 {
            if condition() { return }
            let window = scroll.frame
            let frame = probe.frame
            if frame.height > 1, frame.minY < window.minY - 4 {
                nudgeScroll(scroll, revealingLower: false, portion: 0.08)
                settle(0.22)
                if condition() { return }
                continue
            }
            let before = tracker.frame.minY
            let overflow = frame.height > 1 ? frame.maxY - window.maxY : window.height * 0.3
            let topGap = frame.height > 1 ? frame.minY - window.minY : window.height * 0.3
            let needed = max(topGap - 28, overflow)
            let portion = min(portionCap, max(CGFloat(0.08), needed / max(window.height, 1)))
            nudgeScroll(scroll, revealingLower: true, portion: portion)
            settle(0.22)
            if tracker.frame.minY < before - 6 {
                stuck = 0
                continue
            }
            let start = scroll.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.66))
            let end = scroll.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: max(0.2, 0.66 - portion)))
            start.press(forDuration: 0.01, thenDragTo: end)
            settle(0.28)
            if tracker.frame.minY < before - 6 {
                stuck = 0
                continue
            }
            if scroll.isHittable {
                scroll.swipeUp(velocity: .slow)
                settle(0.35)
                if condition() { return }
                if tracker.frame.minY < before - 6 {
                    stuck = 0
                    continue
                }
            }
            stuck += 1
            if stuck >= 2 { return }
        }
    }

    private func showsOnScreen(_ frame: CGRect, in window: CGRect) -> Bool {
        let overlap = window.intersection(frame)
        return overlap.width > 8 && overlap.height >= 20
    }

    private func labeled(_ label: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(
            NSPredicate(format: "label == %@", label)
        ).firstMatch
    }

    private func fullyInside(_ frame: CGRect, _ window: CGRect) -> Bool {
        guard frame.width > 1, frame.height > 1, window.width > 1, window.height > 1 else { return false }
        return window.insetBy(dx: -2, dy: -2).contains(frame)
    }

    private func waitUntil(timeout: TimeInterval, _ condition: () -> Bool) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if condition() { return true }
            RunLoop.current.run(until: Date().addingTimeInterval(0.15))
        }
        return condition()
    }

    private func tipDump(_ tips: [XCUIElement], scroll: XCUIElement) -> String {
        let frames = tips.map { "\($0.identifier) \($0.frame)" }.joined(separator: " | ")
        return "scroll \(scroll.frame) tips \(frames)"
    }

    /// Scrolls inside the list, then taps. A drag on the window misses the
    /// list when the header is tall, which is the XL home and the XL unit page.
    private func openInList(_ identifier: String, in app: XCUIApplication) {
        let element = app.descendants(matching: .any)[identifier]
        XCTAssertTrue(element.waitForExistence(timeout: 15), "missing \(identifier). buttons: \(buttonDump(app))")
        let scroll = app.scrollViews.firstMatch
        XCTAssertTrue(scroll.waitForExistence(timeout: 5), "list is missing. buttons: \(buttonDump(app))")
        for _ in 0..<28 {
            if element.isHittable { break }
            let frame = element.frame
            nudgeScroll(scroll, revealingLower: frame == .zero || frame.midY >= scroll.frame.midY)
        }
        XCTAssertTrue(
            element.isHittable,
            "\(identifier) is off screen. frame \(element.frame) scroll \(scroll.frame). buttons: \(buttonDump(app))"
        )
        element.tap()
    }

    private func captureTimeDays(_ app: XCUIApplication, basics: XCUIElement) {
        app.terminate()
        app.launchArguments = launchArguments(for: "xl")
        app.launch()
        if !basics.waitForExistence(timeout: 20), app.buttons["Start review"].exists {
            app.buttons["Start review"].tap()
        }
        XCTAssertTrue(
            basics.waitForExistence(timeout: 30),
            "home did not load for the Time list. buttons: \(buttonDump(app))"
        )
        tap("u-cat-7", in: app)
        tap("l-time-learn-days", in: app)
        XCTAssertTrue(
            app.buttons["Practice lesson"].waitForExistence(timeout: 15),
            "Time days list did not open. buttons: \(buttonDump(app))"
        )
        let longWord = storedPronunciation("cha-haar-sham-BA", in: app)
        XCTAssertTrue(
            longWord.waitForExistence(timeout: 5),
            "Time days list has no long pronunciation"
        )
        let shortWord = storedPronunciation("sham-BA", in: app)
        XCTAssertTrue(shortWord.waitForExistence(timeout: 5), "Time days list has no short pronunciation")
        revealLabel("sham-BA", in: app)
        let shortHeight = shortWord.frame.height
        revealLabel("cha-haar-sham-BA", in: app)
        let longFrame = longWord.frame
        XCTAssertGreaterThan(shortHeight, 1, "sham-BA was not measured")
        XCTAssertGreaterThan(longFrame.width, 1)
        XCTAssertGreaterThan(longFrame.height, 1)
        XCTAssertGreaterThanOrEqual(
            longFrame.height,
            shortHeight * 1.75,
            "cha-haar-sham-BA stayed on one line. frame \(longFrame) short \(shortHeight)"
        )
        XCTAssertGreaterThanOrEqual(longFrame.minX, app.frame.minX - 1)
        XCTAssertLessThanOrEqual(
            longFrame.maxX,
            app.frame.maxX + 1,
            "cha-haar-sham-BA is clipped on the right. frame \(longFrame) screen \(app.frame)"
        )
        XCTAssertGreaterThanOrEqual(longFrame.minY, -1)
        settle(1.0)
        shot("learn-list-time-xl")
    }

    /// Home with the tab bar, Speak's empty state, Profile, and the reset dialog.
    private func captureShell(variant: String) {
        let app = XCUIApplication()
        _ = showHome(app, variant: variant, failure: "home did not load. buttons: \(buttonDump(app))")
        settle()
        shot("tabs-\(variant)")

        let speak = tabButton("Speak", in: app)
        XCTAssertTrue(speak.waitForExistence(timeout: 5), "Speak tab is missing. buttons: \(buttonDump(app))")
        speak.tap()
        XCTAssertTrue(
            app.staticTexts["Coming soon"].waitForExistence(timeout: 8),
            "Speak empty state did not appear. buttons: \(buttonDump(app))"
        )
        XCTAssertFalse(app.buttons["Coming soon"].exists, "Speak empty state has a button")
        XCTAssertEqual(app.textFields.count, 0, "Speak shows a text field")
        settle(0.6)
        shot("speak-\(variant)")

        let profile = tabButton("Profile", in: app)
        XCTAssertTrue(profile.waitForExistence(timeout: 5), "Profile tab is missing")
        profile.tap()
        XCTAssertTrue(app.staticTexts["Kabul"].waitForExistence(timeout: 8), "Profile did not show Kabul")
        XCTAssertTrue(app.staticTexts["More dialects coming later"].exists)
        XCTAssertTrue(app.staticTexts["Asks before anything is deleted."].exists)
        XCTAssertTrue(app.staticTexts["Only applies where audio exists."].exists)
        XCTAssertFalse(app.buttons["Kabul"].exists, "Dialect is a picker")
        settle(0.6)
        shot("profile-\(variant)")

        let reset = app.buttons["Reset progress"]
        XCTAssertTrue(reset.waitForExistence(timeout: 5), "Reset progress is missing")
        reveal(reset, in: app)
        reset.tap()
        let cancel = app.buttons["Cancel"]
        let confirm = app.buttons["Start over"]
        XCTAssertTrue(cancel.waitForExistence(timeout: 5), "Reset dialog has no Cancel. buttons: \(buttonDump(app))")
        XCTAssertTrue(confirm.waitForExistence(timeout: 5), "Reset dialog has no Start over")
        settle(0.4)
        shot("reset-\(variant)")
        cancel.tap()
        settle(0.8)
        XCTAssertTrue(reset.waitForExistence(timeout: 5), "Cancel left Profile")
        XCTAssertFalse(confirm.exists, "Cancel left the dialog open")
    }

    /// The tab control. A large text size can draw it outside `tabBars`.
    private func tabButton(_ name: String, in app: XCUIApplication) -> XCUIElement {
        let inBar = app.tabBars.buttons[name]
        if inBar.waitForExistence(timeout: 3) { return inBar }
        return app.buttons[name]
    }

    private func captureBoldText(_ app: XCUIApplication, variant: String, basics: XCUIElement) {
        guard variant == "light" else { return }
        app.terminate()
        app.launchArguments = launchArguments(for: variant) + ["-PashtoScreenshotBoldText"]
        app.launch()
        if !basics.waitForExistence(timeout: 20), app.buttons["Start review"].exists {
            app.buttons["Start review"].tap()
        }
        XCTAssertTrue(
            basics.waitForExistence(timeout: 30),
            "home did not load for Bold Text. buttons: \(buttonDump(app))"
        )
        tap("u-cat-2", in: app)
        tap("l-basics-learn-polite", in: app)
        XCTAssertTrue(
            app.buttons["Practice lesson"].waitForExistence(timeout: 15),
            "Bold Text learn list did not open. buttons: \(buttonDump(app))"
        )
        XCTAssertTrue(
            storedPronunciation("ma-NA-na", in: app).waitForExistence(timeout: 5),
            "Bold Text list has no stressed pronunciation"
        )
        revealLabel("ma-NA-na", in: app)
        settle(1.0)
        shot("learn-list-bold-light")
    }

    private func launchArguments(for variant: String) -> [String] {
        var arguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        switch variant {
        case "dark":
            arguments.append("-PashtoScreenshotDark")
        case "xl":
            arguments.append("-PashtoScreenshotLight")
            arguments.append("-PashtoScreenshotXL")
        default:
            arguments.append("-PashtoScreenshotLight")
        }
        return arguments
    }

    /// Scrolls the XL home until the Daily Routine title sits in the list,
    /// below the large header and above the tab bar.
    private func revealDailyRoutineOnHome(in app: XCUIApplication) {
        let row = app.descendants(matching: .any)["u-cat-11"]
        XCTAssertTrue(row.waitForExistence(timeout: 15), "Daily Routine row is missing. buttons: \(buttonDump(app))")
        XCTAssertTrue(row.label.contains("Daily Routine"), "Daily Routine label \(row.label)")
        let scroll = app.scrollViews.firstMatch
        XCTAssertTrue(scroll.waitForExistence(timeout: 5), "home list is missing. buttons: \(buttonDump(app))")
        for _ in 0..<36 {
            if dailyRoutineTitleIsVisible(row, in: app) { return }
            nudgeScroll(scroll, revealingLower: true, portion: 0.18)
        }
        XCTAssertTrue(
            dailyRoutineTitleIsVisible(row, in: app),
            "Daily Routine stayed below the fold. row \(row.frame) scroll \(scroll.frame). buttons: \(buttonDump(app))"
        )
    }

    /// Scrolls the home list upward until a row that was above Daily Routine
    /// can be tapped. The list, not the window, has to move.
    private func scrollHomeUpTo(_ identifier: String, in app: XCUIApplication) {
        let row = app.descendants(matching: .any)[identifier]
        XCTAssertTrue(row.waitForExistence(timeout: 15), "missing \(identifier). buttons: \(buttonDump(app))")
        let scroll = app.scrollViews.firstMatch
        XCTAssertTrue(scroll.waitForExistence(timeout: 5), "home list is missing. buttons: \(buttonDump(app))")
        for _ in 0..<40 {
            if row.isHittable { return }
            nudgeScroll(scroll, revealingLower: false, portion: 0.18)
        }
        XCTAssertTrue(
            row.isHittable,
            "\(identifier) stayed off the home list. frame \(row.frame) scroll \(scroll.frame). buttons: \(buttonDump(app))"
        )
    }

    private func dailyRoutineTitleIsVisible(_ row: XCUIElement, in app: XCUIApplication) -> Bool {
        guard row.exists else { return false }
        let frame = row.frame
        guard frame.width > 1, frame.height > 1 else { return false }
        let titleTop = frame.minY + 12
        return titleTop > app.frame.height * 0.22 && titleTop < app.frame.height * 0.72 && frame.intersects(app.frame)
    }

    /// Scrolls until Numbers, Food, Shopping, and Transportation are on screen together.
    /// Work stays off Home until it has a quiz.
    /// The first Home shot stays at the top, before this scroll. At the largest
    /// text size the cards do not fit, so the scroll stops with Numbers
    /// still tappable and as many of the next rows as the list can show.
    private func revealNewCategories(in app: XCUIApplication) {
        XCTAssertFalse(app.descendants(matching: .any)["u-cat-18"].exists)
        let rows = ["u-cat-6", "u-cat-9", "u-cat-13", "u-cat-14"].map {
            app.descendants(matching: .any)[$0]
        }
        for row in rows {
            XCTAssertTrue(row.waitForExistence(timeout: 15), "new category row is missing. buttons: \(buttonDump(app))")
        }
        let scroll = app.scrollViews.firstMatch
        XCTAssertTrue(scroll.waitForExistence(timeout: 5), "home list is missing. buttons: \(buttonDump(app))")
        for _ in 0..<28 {
            if newCategoriesAreVisible(rows, in: app) { return }
            let numbersWasHittable = rows[0].isHittable
            nudgeScroll(scroll, revealingLower: true)
            if numbersWasHittable && !rows[0].isHittable {
                nudgeScroll(scroll, revealingLower: false)
                XCTAssertTrue(
                    rows[0].exists,
                    "Numbers row is missing after scrolling back. buttons: \(buttonDump(app))"
                )
                XCTAssertTrue(
                    rows[0].isHittable,
                    "Numbers is not on screen after scrolling back. frame \(rows[0].frame) scroll \(scroll.frame). buttons: \(buttonDump(app))"
                )
                return
            }
        }
        XCTAssertTrue(
            rows[0].isHittable,
            "Numbers did not scroll into view. frame \(rows[0].frame) scroll \(scroll.frame) app \(app.frame). buttons: \(buttonDump(app))"
        )
    }

    /// A short drag inside the home list. The header is outside that list, so a
    /// drag on the whole window misses the list when the header is tall.
    /// `portion` is how far the drag travels. The note uses a shorter one so
    /// its top cannot jump from the bottom of the card to above it.
    private func nudgeScroll(_ scroll: XCUIElement, revealingLower: Bool, portion: CGFloat = 0.24) {
        let travel = min(max(portion, 0.08), 0.4)
        let startY: CGFloat = revealingLower ? 0.82 : 0.38
        let endY = revealingLower ? startY - travel : startY + travel
        let start = scroll.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: startY))
        let end = scroll.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: endY))
        start.press(forDuration: 0.05, thenDragTo: end)
    }

    private func newCategoriesAreVisible(_ rows: [XCUIElement], in app: XCUIApplication) -> Bool {
        let frames = rows.map(\.frame)
        guard frames.allSatisfy({ $0.width > 1 && $0.height > 1 && app.frame.contains($0) }) else {
            return false
        }
        guard zip(frames, frames.dropFirst()).allSatisfy({ $0.minY < $1.minY }) else {
            return false
        }
        return rows.allSatisfy(\.isHittable)
    }

    /// Leaves a category page for the home. The back control is Learn.
    private func popToHome(_ app: XCUIApplication, basics: XCUIElement) {
        let back = app.descendants(matching: .any)["category-back"]
        if back.waitForExistence(timeout: 2) {
            back.tap()
        } else {
            let bar = app.navigationBars.buttons.firstMatch
            if bar.waitForExistence(timeout: 2) {
                bar.tap()
            }
        }
        if basics.waitForExistence(timeout: 8) { return }
        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.01, dy: 0.5))
        let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0.5))
        start.press(forDuration: 0.05, thenDragTo: end)
        XCTAssertTrue(
            basics.waitForExistence(timeout: 15),
            "home did not return from the category. buttons: \(buttonDump(app))"
        )
    }

    /// The title stays whole. On iPhone SE a long category title sits under Pashto
    /// instead of covering it. Nothing is shrunk or cut off.
    private func assertTitleClearsBackButton(_ title: String, in app: XCUIApplication, stacksOnSE: Bool) {
        let back = app.buttons["Pashto"]
        let heading = app.staticTexts[title]
        XCTAssertTrue(back.waitForExistence(timeout: 5), "Pashto back button is missing")
        XCTAssertEqual(heading.label, title, "title was truncated: \(heading.label)")
        let backFrame = back.frame
        let titleFrame = heading.frame
        let overlap = backFrame.intersection(titleFrame)
        XCTAssertTrue(
            overlap.isNull || overlap.width < 1 || overlap.height < 1,
            "\(title) covers Pashto. back \(backFrame) title \(titleFrame)"
        )
        XCTAssertGreaterThanOrEqual(titleFrame.minX, -1)
        XCTAssertLessThanOrEqual(titleFrame.maxX, app.frame.maxX + 1)
        if stacksOnSE, requiredScreenshotDevice() == "iphone-se" {
            XCTAssertGreaterThanOrEqual(
                titleFrame.minY,
                backFrame.maxY - 2,
                "\(title) should sit below Pashto. back \(backFrame) title \(titleFrame)"
            )
        }
    }

    /// The stored pronunciation. Syllables are drawn separately in lowercase,
    /// so they are not one static text. VoiceOver's label is the stored field,
    /// on whatever element type SwiftUI gives that line.
    private func storedPronunciation(_ stored: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(
            NSPredicate(format: "label == %@", stored)
        ).firstMatch
    }

    /// A large home row can report itself as tappable while the tap misses.
    /// Try the category again until the lesson is in the hierarchy.
    private func openCategory(_ category: String, showing lesson: String, in app: XCUIApplication) {
        let row = app.descendants(matching: .any)[lesson]
        for _ in 0..<3 {
            tap(category, in: app)
            if row.waitForExistence(timeout: 6) { return }
        }
        XCTAssertTrue(
            row.waitForExistence(timeout: 2),
            "\(lesson) did not open. buttons: \(buttonDump(app))"
        )
    }

    private func tap(_ identifier: String, in app: XCUIApplication) {
        let element = app.descendants(matching: .any)[identifier]
        reveal(element, in: app)
        element.tap()
    }

    /// Scrolls a pronunciation label into the window. The label is the stored
    /// field, including capitals, because that is what VoiceOver reads.
    private func revealLabel(_ label: String, in app: XCUIApplication) {
        let element = storedPronunciation(label, in: app)
        XCTAssertTrue(element.waitForExistence(timeout: 5), "missing \(label)")
        let scroll = app.scrollViews.firstMatch
        for _ in 0..<8 {
            let frame = element.frame
            if frame.width > 1, frame.minY > 64, frame.maxY < app.frame.maxY - 16 {
                return
            }
            if scroll.exists {
                nudgeScroll(scroll, revealingLower: frame == .zero || frame.midY >= app.frame.midY)
            } else if frame == .zero || frame.midY >= app.frame.midY {
                app.swipeUp(velocity: .slow)
            } else {
                app.swipeDown(velocity: .slow)
            }
        }
    }

    private func reveal(_ element: XCUIElement, in app: XCUIApplication) {
        XCTAssertTrue(element.waitForExistence(timeout: 15), "missing control. buttons: \(buttonDump(app))")
        for _ in 0..<16 {
            if element.isHittable { return }
            let frame = element.frame
            if frame == .zero || frame.midY >= app.frame.midY {
                app.swipeUp(velocity: .slow)
            } else {
                app.swipeDown(velocity: .slow)
            }
        }
        XCTAssertTrue(element.isHittable, "control is off screen. buttons: \(buttonDump(app))")
    }

    /// A quiz question is on screen when the practice row is gone and a quiz
    /// title or the Continue button is showing.
    private func waitForQuiz(_ app: XCUIApplication) -> Bool {
        let practice = app.descendants(matching: .any)["l-family-1"]
        let titles = ["Choose the meaning", "Put the words in order", "Match the pairs"]
        let deadline = Date().addingTimeInterval(30)
        while Date() < deadline {
            let titled = titles.contains { app.staticTexts[$0].exists }
            if titled || (app.buttons["Continue"].exists && !practice.exists) {
                return true
            }
            RunLoop.current.run(until: Date().addingTimeInterval(0.25))
        }
        return false
    }

    private func settle(_ seconds: TimeInterval = 0.8) {
        let settled = expectation(description: "settle")
        settled.isInverted = true
        wait(for: [settled], timeout: seconds)
    }

    private func shot(_ name: String) {
        let screenshot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)

        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("pashto-screenshots", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try? screenshot.pngRepresentation.write(to: folder.appendingPathComponent("\(name).png"))
    }

    private func buttonDump(_ app: XCUIApplication) -> String {
        app.buttons.allElementsBoundByIndex.prefix(25).map { button in
            button.identifier.isEmpty ? button.label : "\(button.identifier) (\(button.label))"
        }.joined(separator: ", ")
    }

    private func audioWarn(_ message: String) {
        print("warning: audio screenshot: \(message)")
    }

    /// One immediate lookup. A miss does not fail the audio screenshot test.
    private func audioSeen(_ element: XCUIElement, name: String) -> Bool {
        if element.exists {
            return true
        }
        audioWarn("\(name) was not found")
        return false
    }

    /// Taps when the control is on screen. Otherwise logs a warning.
    private func audioTap(_ element: XCUIElement, name: String) {
        guard audioSeen(element, name: name) else { return }
        if element.isHittable {
            element.tap()
            return
        }
        audioWarn("\(name) was not hittable")
    }

    /// Opens a list row. One short swipe, then a warning if it still cannot be tapped.
    private func audioOpen(_ identifier: String, in app: XCUIApplication) {
        let button = app.buttons[identifier].firstMatch
        guard audioSeen(button, name: identifier) else { return }
        if button.isHittable {
            button.tap()
            return
        }
        app.swipeUp()
        if button.exists, button.isHittable {
            button.tap()
            return
        }
        audioWarn("\(identifier) was not hittable")
    }

    /// Learn, Saved, and the Word of the day. One launch draws all three.
    /// A missing control is a warning. The shot is still taken.
    /// SE and Pro Max only. The playing row is drawn, and no clip is started.
    func testAudioButtons() {
        // The category step's default of 180 kills this test and restarts the device run.
        executionTimeAllowance = 520
        let slug = requiredScreenshotDevice()
        let app = XCUIApplication()
        for variant in ["light", "dark", "xl"] {
            if app.state == .runningForeground {
                app.terminate()
            }
            app.launchArguments = launchArguments(for: variant) + [
                "-PashtoScreenshotAudioButtons",
                "-PashtoScreenshotPlayingItem", "e-ho",
            ]
            XCUIDevice.shared.appearance = variant == "dark" ? .dark : .light
            app.launch()
            let basics = app.buttons["u-cat-1"].firstMatch
            if basics.waitForExistence(timeout: 5) == false {
                let start = app.buttons["Start review"].firstMatch
                if start.exists, start.isHittable {
                    start.tap()
                }
                if basics.exists == false {
                    audioWarn("home did not show a category")
                }
            }
            if app.staticTexts["Word of the day"].firstMatch.exists == false {
                audioWarn("home has no Word of the day")
            }
            let homePlay = app.buttons["Play"].firstMatch
            if audioSeen(homePlay, name: "Word of the day Play"), homePlay.frame.height < 44 {
                audioWarn("Word of the day Play is under 44 pt")
            }
            if app.buttons["Show meaning"].firstMatch.exists == false {
                audioWarn("Show meaning was not found")
            }
            let pronunciation = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "ma-NA-na")).firstMatch
            if pronunciation.exists == false {
                audioWarn("Word of the day has no pronunciation")
            }
            shot("audio-daily-word-\(slug)-\(variant)")

            audioOpen("u-cat-2", in: app)
            audioOpen("l-basics-learn-polite", in: app)
            if app.buttons["Practice lesson"].firstMatch.exists == false {
                audioWarn("Polite words list did not open")
            }
            if app.staticTexts["e-ho"].firstMatch.exists == false, app.buttons["e-ho"].firstMatch.exists == false {
                audioWarn("playing row was not found")
            }
            if app.buttons["Play"].firstMatch.exists == false {
                audioWarn("Learn list has no Play button")
            }
            shot("audio-learn-playing-\(slug)-\(variant)")

            audioTap(app.buttons["Pashto"].firstMatch, name: "back")
            let learnTab = app.tabBars.buttons["Learn"].firstMatch
            if learnTab.exists {
                audioTap(learnTab, name: "Learn tab")
            } else {
                audioTap(app.buttons["Learn"].firstMatch, name: "Learn tab")
            }
            audioTap(app.buttons["saved-row"].firstMatch, name: "Saved row")
            if app.staticTexts["Hello"].firstMatch.exists == false {
                audioWarn("Saved list has no word with audio")
            }
            if app.staticTexts["Taxi"].firstMatch.exists == false {
                audioWarn("Saved list has no word without audio")
            }
            let savedPlay = app.buttons["Play"].firstMatch
            if audioSeen(savedPlay, name: "Saved Play"), savedPlay.frame.height < 44 {
                audioWarn("Saved Play is under 44 pt")
            }
            shot("audio-saved-list-\(slug)-\(variant)")
        }
    }
}

import PashtoCore
import SwiftUI
import UIKit

/// Root once progress has loaded.
///
/// `reviewStarted` is true after Welcome back's Start review. A lesson quiz
/// is shown when the caller has already built one. The session carries the
/// pronunciation setting it started with. Units that are not in
/// `release-units.json` are not part of that session. The home lists those
/// units in course order. A row opens the unit, and a lesson there starts
/// one. The last answer saves the lesson. The celebration is shown only the
/// first time a category's last Practice lesson is finished. Continue closes
/// it. Leaving early returns here without it.
/// An empty release list keeps the placeholder.
struct ContentView: View {
    var reviewStarted: Bool = false
    var quiz: LessonSession?
    var quizItems: [ContentItem] = []
    /// Lessons from the release list. Empty keeps the placeholder below.
    var lessons: [ReleasedLesson] = []
    /// Released units in course order, with practice progress. Empty follows `lessons`.
    var menu: MainMenu = MainMenu(categories: [], continueTarget: nil)
    /// Installed course. Saved ids that are not in it stay stored and are not shown.
    var content: ContentBundle? = nil
    var streakCount: Int = 0
    var goalDone: Int = 0
    var goalTotal: Int = 10
    var finishedLessonIDs: Set<LessonID> = []
    var pendingHomeMotion: PendingHomeMotion?
    var consumeHomeMotion: () -> Void = {}
    /// Rescue and freeze events not yet claimed. Empty after they play, and empty on a relaunch.
    var pendingStreakEvents: [StreakEventID] = []
    var claimStreakEvents: (StreakEventID.Kind) -> [StreakEventID] = { _ in [] }
    var startLesson: (LessonID) -> Void = { _ in }
    var endSession: () -> Void = {}
    var answerSession: (LessonSession) -> Void = { _ in }
    var finishSession: (LessonSession) -> Void = { _ in }
    /// Learned word for the local date. Nil omits the card. There is no empty-state line.
    var dailyWord: DailyWord? = nil
    /// Learn or phrases cards. Nil keeps the quiz, the learn list, or the home. Closing it does not end a quiz.
    var study: StudyDeck? = nil
    /// Learn words. Nil keeps the cards, the quiz, or the home. Opening it does not finish the lesson.
    var learnList: LearnList? = nil
    var openFlashcards: () -> Void = {}
    var closeFlashcards: () -> Void = {}
    var closeLearnList: () -> Void = {}
    var startListedPractice: () -> Void = {}
    var studyNext: () -> StudyStep = { .ignored }
    var studyShowMeaning: () -> StudyStep = { .ignored }
    /// Last learn card. Opens the next lesson. The label stays Next.
    var studyOpenNextLesson: () -> Void = {}
    var studyStartPractice: () -> Void = {}
    var studySkip: () -> Void = {}
    var closeStudy: () -> Void = {}
    /// Nil unless this finish is the first completion of the category's last Practice lesson.
    var celebrationOffer: (LessonID) -> CategoryCelebrationOffer? = { _ in nil }
    /// Clears learner progress. Profile choices stay in @AppStorage.
    var resetProgress: () async -> Void = {}

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.colorScheme) private var colorScheme
    @State private var celebration: CategoryCelebrationOffer?
    /// From-values first, then the live counts. Consuming the cue does not change these.
    @State private var playback = HomeMotionPlayback()
    @State private var streakPulse = 0
    @State private var goalHaptic = 0
    /// The freeze star card. Cleared when it finishes, when it is skipped, and when the home goes away.
    @State private var freezeCelebration = false
    /// Which tab is showing. Each tab keeps its own category path.
    /// The Saved-row screenshot opens Learn so the shot is this tab, not a stub.
    @State private var tab = ContentView.screenshotTab

    private static var screenshotTab: AppTab {
        ProcessInfo.processInfo.arguments.contains("-PashtoScreenshotSavedRow") ? .learn : .home
    }
    /// Saved list on the Learn tab. Home does not present it.
    @State private var showingSaved = false
    @ScaledMetric(relativeTo: .body) private var continueTitleSize: CGFloat = 17
    /// The open category on Home. A lesson does not clear it.
    @State private var homePath: [UnitID] = []
    /// The open category on Learn. Independent of Home.
    @State private var learnPath: [UnitID] = []

    private var showingLesson: Bool {
        if celebration != nil || study != nil || learnList != nil { return true }
        if let quiz, !quiz.tasks.isEmpty { return true }
        return false
    }

    var body: some View {
        Group {
            if lessons.isEmpty && !showingLesson {
                Text("Pashto")
                    .padding()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Lapis.background.ignoresSafeArea())
            } else {
                tabs
            }
        }
        .accessibilityIdentifier(reviewStarted ? "short-review" : "ready")
    }

    private var tabs: some View {
        TabView(selection: $tab) {
            tabRoot(.home) {
                courseNavigation(path: $homePath, showsDashboard: true, rowsAreIdentifiable: tab == .home)
            }
            .tabItem { tabLabel(TabCopy.home, symbol: "house") }
            .tag(AppTab.home)

            tabRoot(.learn) {
                courseNavigation(path: $learnPath, showsDashboard: false, rowsAreIdentifiable: tab == .learn)
            }
            .tabItem { tabLabel(TabCopy.learn, symbol: "book") }
            .tag(AppTab.learn)

            tabRoot(.speak) {
                SpeakComingSoon()
            }
            .tabItem { tabLabel(TabCopy.speak, symbol: "waveform") }
            .tag(AppTab.speak)

            tabRoot(.practice) {
                practiceRoot
            }
            .tabItem { tabLabel(TabCopy.practice, symbol: "checkmark.circle") }
            .tag(AppTab.practice)

            tabRoot(.profile) {
                ProfileSettingsScreen(onReset: resetProgress)
            }
            .tabItem { tabLabel(TabCopy.profile, symbol: "person.crop.circle") }
            .tag(AppTab.profile)
        }
        .tint(Lapis.primary)
    }

    /// The lesson covers the tab that opened it. The other tabs keep their paths.
    private func tabRoot<Content: View>(_ owner: AppTab, @ViewBuilder content: () -> Content) -> some View {
        let covered = showingLesson && tab == owner
        return ZStack {
            content()
                .opacity(covered ? 0 : 1)
                .accessibilityHidden(covered)
                .allowsHitTesting(!covered)
            if covered {
                lessonOverlay
            }
        }
        .toolbar(showingLesson ? .hidden : .visible, for: .tabBar)
    }

    private func tabLabel(_ title: String, symbol: String) -> some View {
        Label {
            Text(verbatim: title)
        } icon: {
            Image(systemName: symbol)
        }
    }

    @ViewBuilder
    private var lessonOverlay: some View {
        if let celebration {
            CategoryCelebrationScreen(offer: celebration) {
                self.celebration = nil
            }
        } else if let study {
            StudyCardScreen(
                deck: study,
                onNext: studyNext,
                onShowMeaning: studyShowMeaning,
                onOpenNextLesson: studyOpenNextLesson,
                onStartPractice: studyStartPractice,
                onSkip: studySkip,
                onBack: {
                    if learnList != nil {
                        closeFlashcards()
                    } else {
                        closeStudy()
                    }
                },
                backTitle: lessonBackTitle
            )
            } else if let learnList {
            LearnListScreen(
                list: learnList,
                onPractice: startListedPractice,
                onFlashcards: openFlashcards,
                onBack: closeLearnList,
                backTitle: lessonBackTitle
            )
        } else if let quiz, !quiz.tasks.isEmpty {
            quizSession(quiz)
        }
    }

    /// The girih celebration, only for a category's first finished last Practice lesson.
    private func presentCelebration(for session: LessonSession) {
        guard celebration == nil, let offer = celebrationOffer(session.lessonID) else { return }
        celebration = offer
    }

    private func quizSession(_ quiz: LessonSession) -> some View {
        QuizScreen(
            session: quiz,
            items: quizItems,
            lessonTitle: quizDisplayTitle(quiz.lessonID),
            streakCount: streakCount,
            backTitle: lessonBackTitle,
            onClose: endSession,
            onAnswer: answerSession,
            onFinish: { session in
                presentCelebration(for: session)
                finishSession(session)
            }
        )
    }

    private func courseNavigation(
        path: Binding<[UnitID]>,
        showsDashboard: Bool,
        rowsAreIdentifiable: Bool
    ) -> some View {
        NavigationStack(path: path) {
            VStack(spacing: 0) {
                if showsDashboard {
                    if !dynamicTypeSize.isAccessibilitySize {
                        homeHeader
                    }
                } else {
                    screenTitle(TabCopy.learn)
                }
                lessonScroll(
                    path: path,
                    showsDashboard: showsDashboard,
                    rowsAreIdentifiable: rowsAreIdentifiable,
                    includesHomeHeader: showsDashboard && dynamicTypeSize.isAccessibilitySize
                )
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Lapis.background.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: UnitID.self) { unitID in
                if let category = menu.categories.first(where: { $0.id == unitID }) {
                    categoryPage(category, rowsAreIdentifiable: rowsAreIdentifiable) {
                        if !path.wrappedValue.isEmpty {
                            path.wrappedValue.removeLast()
                        }
                    }
                }
            }
            .navigationDestination(isPresented: learnSavedPresented(showsDashboard: showsDashboard)) {
                SavedScreen(
                    bundle: content,
                    onBack: { showingSaved = false },
                    onBrowseLessons: browseLessons
                )
            }
        }
        .sensoryFeedback(.success, trigger: showsDashboard ? goalHaptic : 0)
        .onDisappear { freezeCelebration = false }
        .task(id: showsDashboard ? pendingHomeMotion?.id : nil) {
            guard showsDashboard else { return }
            await playHomeMotion()
        }
    }

    private func screenTitle(_ title: String) -> some View {
        Text(verbatim: title)
            .font(.title2.weight(.bold))
            .foregroundStyle(Lapis.primary)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .accessibilityAddTraits(.isHeader)
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(QuizChrome.surface.ignoresSafeArea(edges: .top))
            .overlay(alignment: .bottom) {
                Rectangle()
                    .fill(Lapis.muted.opacity(0.45))
                    .frame(height: 1)
                    .accessibilityHidden(true)
            }
    }

    private var practiceRoot: some View {
        VStack(spacing: 0) {
            screenTitle(TabCopy.practice)
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    ForEach(menu.categories) { category in
                        let rows = category.lessons.filter { $0.kind == .practice }
                        if !rows.isEmpty {
                            Text(verbatim: menuWord(category))
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(Lapis.secondaryText)
                                .accessibilityAddTraits(.isHeader)
                            ForEach(rows) { lesson in
                                categoryLesson(lesson, identifiable: tab == .practice)
                            }
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 16)
                .padding(.bottom, 24)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Lapis.background.ignoresSafeArea())
    }

    /// Pashto, the day streak, and the daily goal. The goal sentence is spoken, not a second line.
    /// The streak and the goal share one row when that row fits, and stack with the streak on top when it does not.
    private var homeHeader: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Pashto")
                .font(.title2.weight(.bold))
                .foregroundStyle(Lapis.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .accessibilityAddTraits(.isHeader)
            HomeStatusRow(
                streakShown: streakShown,
                streakCount: streakCount,
                streakPulse: streakPulse,
                animates: animatesHomeMotion,
                pendingEvents: pendingStreakEvents,
                claimEvents: claimStreakEvents,
                onFreezeEarned: { freezeCelebration = true },
                goalShown: goalShown,
                goalTotal: goalTotal,
                goalLabel: ApprovedCopy.dailyGoal,
                goalSpeech: dailyGoalSpeech(done: goalDone)
            )
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .padding(.bottom, 16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(QuizChrome.surface.ignoresSafeArea(edges: .top))
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(Lapis.muted.opacity(0.45))
                .frame(height: 1)
                .accessibilityHidden(true)
        }
    }

    private func lessonScroll(
        path: Binding<[UnitID]>,
        showsDashboard: Bool,
        rowsAreIdentifiable: Bool,
        includesHomeHeader: Bool
    ) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if includesHomeHeader {
                    homeHeader
                }
                VStack(alignment: .leading, spacing: 12) {
                    if showsDashboard {
                        if freezeCelebration {
                            FreezeEarnedCelebration(count: streakCount, onDismiss: { freezeCelebration = false })
                        }
                        if let dailyWord {
                            DailyWordCard(word: dailyWord)
                        }
                        if let target = menu.continueTarget {
                            continueStrip(target)
                        }
                    }
                    if !showsDashboard {
                        SavedLearnRow(bundle: content) { showingSaved = true }
                    }
                    let categories = showsDashboard
                        ? menu.categories.filter(\.showsOnHome)
                        : menu.categories
                    let sections = showsDashboard
                        ? HomeCategoryGrouping.sections(in: categories)
                        : [HomeCategorySection(id: "all", heading: nil, categories: categories)]
                    ForEach(sections.filter { !$0.categories.isEmpty }) { section in
                        if let heading = section.heading {
                            Text(verbatim: heading)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(Lapis.secondaryText)
                                .padding(.top, 8)
                                .accessibilityAddTraits(.isHeader)
                                .accessibilityIdentifier(heading == "Level 2" ? "home-level-2" : "")
                        }
                        ForEach(section.categories) { category in
                            categoryRow(category, path: path, rowsAreIdentifiable: rowsAreIdentifiable)
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 24)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    /// Play, the lesson, and the arrow. One button, same two spoken lines.
    ///
    /// Regular sizes keep the row. At accessibility sizes the play square
    /// grows until the words no longer fit beside it, and `ViewThatFits`
    /// puts the square above them so both lines use the width.
    private func continueStrip(_ target: MainMenuContinue) -> some View {
        Button {
            startLesson(target.lessonID)
        } label: {
            if dynamicTypeSize.isAccessibilitySize {
                ViewThatFits(in: .horizontal) {
                    continueRow(target, oneLine: true)
                    continueStacked(target)
                }
            } else {
                continueRow(target, oneLine: false)
            }
        }
        .buttonStyle(SurfaceCardButtonStyle())
        .accessibilityIdentifier("continue-lesson")
        .accessibilityLabel(Text(verbatim: "Continue, \(continueTitle(target))"))
    }

    /// Side by side. `oneLine` stops the words wrapping, so `ViewThatFits`
    /// can see that the row is wider than the card.
    private func continueRow(_ target: MainMenuContinue, oneLine: Bool) -> some View {
        HStack(alignment: .center, spacing: 12) {
            ContinuePlayMark()
            if oneLine {
                continueWords(target)
                    .fixedSize(horizontal: true, vertical: false)
                Spacer(minLength: 12)
            } else {
                continueWords(target)
            }
            continueArrow
        }
    }

    /// Play square above the words. The arrow stays on the text row.
    private func continueStacked(_ target: MainMenuContinue) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            ContinuePlayMark()
            HStack(alignment: .center, spacing: 12) {
                continueWords(target)
                continueArrow
            }
        }
    }

    private func continueWords(_ target: MainMenuContinue) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(verbatim: String(localized: "quiz.continue.button"))
                .textCase(.uppercase)
                .font(.caption.weight(.bold))
                .foregroundStyle(Lapis.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
            FittingWords(
                text: continueTitle(target),
                size: continueTitleSize,
                weight: .semibold,
                color: Lapis.text,
                alignment: .leading,
                direction: .leftToRight,
                joinLatinWords: true,
                shrinksToFit: false
            )
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var continueArrow: some View {
        Image(systemName: "arrow.right")
            .font(.body.weight(.bold))
            .foregroundStyle(Lapis.primary)
            .accessibilityHidden(true)
    }

    private func categoryRow(
        _ category: MainMenuCategory,
        path: Binding<[UnitID]>,
        rowsAreIdentifiable: Bool
    ) -> some View {
        let title = menuWord(category)
        let accessibility = dynamicTypeSize.isAccessibilitySize
        return Button {
            path.wrappedValue.append(category.id)
        } label: {
            HomeCategoryCard(
                title: title,
                completed: category.practiceCompleted,
                total: category.practiceTotal,
                familyName: category.colorFamily,
                symbol: homeCardSymbol(category),
                accessibilitySize: accessibility
            )
        }
        .buttonStyle(HomeCategoryCardButtonStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: HomeCardFill.speech(
            title: title,
            completed: category.practiceCompleted,
            total: category.practiceTotal
        )))
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier(rowsAreIdentifiable ? category.id.rawValue : "")
    }

    /// Stroke mark for the card watermark. The category number wins over the shared family.
    private func homeCardSymbol(_ category: MainMenuCategory) -> String {
        switch category.categoryNumber {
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
            switch category.colorFamily {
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

    private func continueTitle(_ target: MainMenuContinue) -> String {
        let label: String
        if let category = menu.categories.first(where: { $0.id == target.unitID }) {
            label = menuWord(category)
        } else {
            label = target.unitLabel
        }
        let lesson = menu.categories.flatMap(\.lessons).first { $0.id == target.lessonID }
        let stored = lesson?.title ?? target.lessonTitle
        let lessonTitle: String
        if let lesson, lesson.kind == .practice {
            lessonTitle = LessonDisplayTitle.quizLabel(id: lesson.id, storedTitle: stored)
        } else {
            lessonTitle = stored
        }
        let count = menu.categories
            .first { $0.id == target.unitID }?
            .overview.sections
            .flatMap(\.rows)
            .first { $0.id == target.lessonID }?
            .countLabel ?? ""
        return ContinueTitle.line(category: label, lessonTitle: lessonTitle, countLabel: count)
    }

    /// Learn, including flashcards opened from a Learn word list, says Learn.
    /// Home and Practice stay Pashto, because those screens return there.
    private var lessonBackTitle: String {
        tab == .learn ? "Learn" : "Pashto"
    }

    private func learnSavedPresented(showsDashboard: Bool) -> Binding<Bool> {
        Binding(
            get: { !showsDashboard && showingSaved },
            set: { if !showsDashboard { showingSaved = $0 } }
        )
    }

    private func browseLessons() {
        showingSaved = false
        learnPath = []
    }

    /// Quiz header and the Practice tab. Learn titles stay stored.
    private func quizDisplayTitle(_ id: LessonID) -> String {
        guard let lesson = lessons.first(where: { $0.id == id }) else { return "" }
        return LessonDisplayTitle.quizLabel(id: lesson.id, storedTitle: lesson.title)
    }

    /// The stored category name. The row and VoiceOver use the same word.
    private func menuWord(_ category: MainMenuCategory) -> String {
        switch category.catalogKey {
        case "menu.unit.basics": String(localized: "menu.unit.basics")
        case "menu.unit.greetings": String(localized: "menu.unit.greetings")
        case "menu.unit.introduction": String(localized: "menu.unit.introduction")
        case "menu.unit.family": String(localized: "menu.unit.family")
        case "menu.unit.travel": String(localized: "menu.unit.travel")
        case "menu.unit.time": String(localized: "menu.unit.time")
        case "menu.unit.numbers": String(localized: "menu.unit.numbers")
        case "menu.unit.food": String(localized: "menu.unit.food")
        case "menu.unit.town": String(localized: "menu.unit.town")
        case "menu.unit.conversation": String(localized: "menu.unit.conversation")
        default: category.label
        }
    }


    private func categoryPage(
        _ category: MainMenuCategory,
        rowsAreIdentifiable: Bool,
        onBack: @escaping () -> Void
    ) -> some View {
        let palette = CategoryOverviewPalette.resolve(colorScheme)
        return ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                CategoryOverviewHeader(
                    title: category.overview.title,
                    subtitle: category.overview.subtitle,
                    progressLabel: category.overview.progressLabel,
                    fraction: category.overview.fraction,
                    showsProgress: category.overview.totalQuizzes > 0,
                    palette: palette,
                    onBack: onBack
                )
                ForEach(categoryKinds, id: \.self) { kind in
                    categorySection(kind, in: category, rowsAreIdentifiable: rowsAreIdentifiable)
                }
                if !category.wordList.isEmpty {
                    FamilyWordListView(rows: category.wordList)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 24)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(palette.background.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .navigationBarBackButtonHidden(true)
        .accessibilityIdentifier("category-overview")
    }

    private var categoryKinds: [LessonKind] { [.learn, .phrases, .practice] }

    @ViewBuilder
    private func categorySection(
        _ kind: LessonKind,
        in category: MainMenuCategory,
        rowsAreIdentifiable: Bool
    ) -> some View {
        let rows = category.overview.sections.first { $0.kind == kind }?.rows ?? []
        if !rows.isEmpty {
            let icon = category.colorFamily.map { Lapis.MenuCard.resolve(family: $0) }
                ?? Lapis.MenuCard.resolve(category.id)
            CategoryOverviewSectionBlock(
                kind: kind,
                rows: rows,
                palette: CategoryOverviewPalette.resolve(colorScheme),
                iconFill: icon.fill,
                iconHue: icon.hue,
                identifiable: rowsAreIdentifiable,
                onOpen: startLesson
            )
        }
    }

    private func categoryLesson(_ lesson: MainMenuLesson, identifiable: Bool) -> some View {
        let mark = lessonMark(lesson.id)
        let title = LessonDisplayTitle.quizLabel(id: lesson.id, storedTitle: lesson.title)
        return Button {
            startLesson(lesson.id)
        } label: {
            HStack(alignment: .center, spacing: 12) {
                Text(verbatim: title)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(Lapis.text)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if lesson.status == .started {
                    Text(verbatim: ModuleCopy.started)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Lapis.secondaryText)
                }
                if lesson.kind == .practice, lesson.isComplete {
                    Image(systemName: "checkmark")
                        .font(.body.weight(.bold))
                        .foregroundStyle(Lapis.menuCheck)
                        .accessibilityHidden(true)
                }
                if mark == .now {
                    Text(verbatim: ApprovedCopy.now)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(Lapis.text)
                } else if mark == .locked {
                    Text(verbatim: ApprovedCopy.locked)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(Lapis.secondaryText)
                }
                Image(systemName: "chevron.forward")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Lapis.primary)
                    .accessibilityHidden(true)
            }
        }
        .buttonStyle(SurfaceCardButtonStyle(minHeight: 72))
        .accessibilityLabel(Text(verbatim: lessonAccessibility(lesson, mark: mark)))
        .accessibilityIdentifier(identifiable ? lesson.id.rawValue : "")
    }

    private func lessonMark(_ id: LessonID) -> CoursePathCopy.Mark {
        let order = menu.categories.flatMap { $0.lessons.map(\.id) }
        let skipping = Set(menu.categories.flatMap { category in
            category.lessons.filter { $0.kind != .practice }.map(\.id)
        })
        return CoursePathCopy.mark(
            id: id,
            order: order,
            finished: finishedLessonIDs,
            locked: [],
            skipping: skipping
        )
    }

    private func lessonAccessibility(_ lesson: MainMenuLesson, mark: CoursePathCopy.Mark) -> String {
        let title = LessonDisplayTitle.quizLabel(id: lesson.id, storedTitle: lesson.title)
        var label = CoursePathCopy.accessibilityLabel(
            title: title,
            mark: mark,
            now: ApprovedCopy.now,
            locked: ApprovedCopy.locked
        )
        if lesson.status == .started {
            label += ", \(ModuleCopy.started)"
        }
        return label
    }

    private var streakShown: Int {
        playback.displayedStreak(
            live: streakCount,
            pending: pendingHomeMotion,
            reduceMotion: reduceMotion,
            voiceOver: voiceOver
        )
    }

    private var goalShown: Int {
        playback.displayedGoal(
            live: goalDone,
            pending: pendingHomeMotion,
            reduceMotion: reduceMotion,
            voiceOver: voiceOver
        )
    }

    /// Reduce Motion and VoiceOver do not animate. Everyone else does.
    ///
    /// The modifiers stay attached while the from-values are on screen, so the
    /// later change to the live counts has an animation to use. A new cue
    /// already shows its own from-values on the first frame, before this task
    /// runs. Clearing the cue does not change the values those modifiers watch.
    private var animatesHomeMotion: Bool {
        !reduceMotion && !voiceOver
    }

    /// Shows the from-values, lets that frame render, then moves to the live counts.
    ///
    /// The cue stays pending through the from-frame. It is consumed only once
    /// the live values are already what the screen shows, so that clear cannot
    /// jump the animation. A cue that has played is left alone on a later visit.
    /// Reduce Motion and VoiceOver show the live values at once.
    private func playHomeMotion() async {
        let pending = pendingHomeMotion
        var transaction = Transaction()
        transaction.disablesAnimations = true
        let opening = withTransaction(transaction) {
            playback.prepare(pending, reduceMotion: reduceMotion, voiceOver: voiceOver)
        }
        switch opening {
        case .none:
            return
        case .jumpToFinal(let motion):
            noteGoalCrossing(motion)
            consumePlayedCue(motion)
        case .holdFrom(let motion):
            await Task.yield()
            guard !Task.isCancelled, pendingHomeMotion?.id == motion.id else { return }
            let animated = !reduceMotion && !voiceOver
            let next = playback.advance(afterRenderingFrom: motion.id, animated: animated)
            guard next.consumesCue else { return }
            if animated, motion.streakFrom != streakCount { streakPulse += 1 }
            noteGoalCrossing(motion)
            consumePlayedCue(motion)
        case .animateToFinal:
            return
        }
    }

    private func noteGoalCrossing(_ motion: PendingHomeMotion) {
        let crossed = DailyGoalCrossing.reached(from: motion.goalFrom, to: goalDone, limit: goalTotal)
        if crossed { goalHaptic += 1 }
    }

    private func consumePlayedCue(_ motion: PendingHomeMotion) {
        guard pendingHomeMotion?.id == motion.id else { return }
        consumeHomeMotion()
    }

    /// New words against the stored limit. `done` is the count this label names.
    private func dailyGoalSpeech(done: Int) -> String {
        CelebrationCopy.dailyGoalSpoken(
            done: done,
            goal: goalTotal,
            title: ApprovedCopy.dailyGoal,
            one: ApprovedCopy.wordOne,
            other: ApprovedCopy.wordOther,
            toGo: ApprovedCopy.toGo,
            goalReached: ApprovedCopy.goalReached
        )
    }
}

/// Pictured words under the lesson groups. Display only: no tap, no quiz, no progress.
///
/// Light and dark use the same lapis colors as the rest of the page. At the
/// largest type size the row stacks so the Pashto wraps instead of truncating.
private struct FamilyWordListView: View {
    var rows: [FamilyWordList.Row]

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                FamilyWordRowView(row: row)
                if index < rows.count - 1 {
                    Rectangle()
                        .fill(Lapis.muted.opacity(0.45))
                        .frame(height: 1)
                        .accessibilityHidden(true)
                }
            }
        }
    }
}

/// One pictured word. VoiceOver reads the English word and the pronunciation.
///
/// The picture's own label is the English word. The row is one element, so
/// VoiceOver does not also read the Pashto. The row is not a button.
private struct FamilyWordRowView: View {
    var row: FamilyWordList.Row

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    private static let imagePointSize: CGFloat = 40
    private static let imageXLCap: CGFloat = 64
    @ScaledMetric(relativeTo: .body) private var tileSide: CGFloat = 40
    @ScaledMetric(relativeTo: .body) private var pronunciationSize: CGFloat = 24
    @ScaledMetric(relativeTo: .body) private var englishSize: CGFloat = 18
    @ScaledMetric(relativeTo: .body) private var pashtoSize: CGFloat = 16
    @ScaledMetric(relativeTo: .body) private var pashtoLineSpacing: CGFloat = 8
    @ScaledMetric(relativeTo: .body) private var pashtoPadding: CGFloat = 4

    var body: some View {
        ViewThatFits(in: .horizontal) {
            sideBySide
            stacked
        }
        .padding(.vertical, 8)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: row.accessibilityLabel))
        .accessibilityIdentifier(row.itemID.rawValue)
    }

    /// Pronunciation, English, then Pashto. The picture stays beside that stack when it fits.
    private var sideBySide: some View {
        HStack(alignment: .top, spacing: 12) {
            picture
            words
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    /// Used when the side-by-side row no longer fits. Pashto keeps the full width.
    private var stacked: some View {
        VStack(alignment: .leading, spacing: 8) {
            picture
            words
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var picture: some View {
        let side = dynamicTypeSize >= .xxxLarge ? min(tileSide, Self.imageXLCap) : Self.imagePointSize
        return Image(row.assetName)
            .resizable()
            .scaledToFit()
            .scaleEffect(FamilyPictures.contentScale(for: row.itemID))
            .frame(width: side, height: side)
            .clipped()
            .clipShape(RoundedRectangle(cornerRadius: side * 0.22, style: .continuous))
            .accessibilityLabel(Text(verbatim: row.english))
    }

    private var words: some View {
        VStack(alignment: .leading, spacing: 4) {
            if let pronunciation = row.pronunciation {
                PronunciationText(
                    stored: pronunciation,
                    points: pronunciationSize,
                    color: Lapis.primary,
                    alignment: .leading
                )
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
            }
            FittingWords(
                text: row.english,
                size: englishSize,
                weight: .regular,
                color: Lapis.text,
                alignment: .leading,
                direction: .leftToRight,
                joinLatinWords: true
            )
            pashto
        }
    }

    /// Pashto is the bottom line. Padding keeps the dots and the tail inside the row.
    private var pashto: some View {
        FittingWords(
            text: row.pashto,
            size: pashtoSize,
            weight: .regular,
            color: Lapis.wordListPashto,
            alignment: .leading,
            direction: .rightToLeft,
            lineSpacing: pashtoLineSpacing,
            verticalPadding: pashtoPadding,
            joinLatinWords: false
        )
        .accessibilityHidden(true)
    }
}

/// New items today, drawn as a ring around the lapis octagram.
///
/// The fraction is the stored count over the stored limit. Reduce Motion and
/// VoiceOver show the end at once. The check appears when the count reaches the limit.
/// The ring is not an accessibility element. The sentence under it is, and that
/// sentence names the final new-word count rather than each step.
private struct DailyGoalRing: View {
    var shown: Int
    var total: Int
    var animates: Bool

    private var fraction: Double {
        DailyGoalCrossing.fraction(shown, limit: total)
    }

    private var showsCheck: Bool { total > 0 && shown >= total }

    var body: some View {
        VStack(spacing: 4) {
            ZStack {
                Circle()
                    .stroke(Lapis.muted, lineWidth: 4)
                Circle()
                    .trim(from: 0, to: fraction)
                    .stroke(Lapis.ring, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(animates ? Motion.goalRing : nil, value: fraction)
                Octagram()
                    .fill(Lapis.badge)
                    .frame(width: 36, height: 36)
                Image(systemName: "checkmark")
                    .font(.caption.weight(.heavy))
                    .foregroundStyle(Lapis.correct)
                    .scaleEffect(showsCheck ? 1 : 0.4)
                    .opacity(showsCheck ? 1 : 0)
                    .offset(x: 22, y: 22)
                    .animation(animates ? Motion.goalCheck : nil, value: showsCheck)
                    .accessibilityHidden(true)
            }
            .frame(width: 64, height: 64)
            HStack(spacing: 0) {
                Text(shown, format: .number)
                    .contentTransition(.numericText())
                    .animation(animates ? Motion.goalRing : nil, value: shown)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                Text(verbatim: "/\(max(total, 0))")
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
            }
            .font(.headline.weight(.bold).monospacedDigit())
            .foregroundStyle(Lapis.text)
            .lineLimit(1)
            .minimumScaleFactor(0.5)
        }
        .accessibilityHidden(true)
    }
}

/// Streak and daily goal. Side by side when the row fits, otherwise the streak above the goal.
///
/// The claim lives here, once, so the two `ViewThatFits` branches do not each take the rescue.
private struct HomeStatusRow: View {
    var streakShown: Int
    var streakCount: Int
    var streakPulse: Int
    var animates: Bool
    var pendingEvents: [StreakEventID]
    var claimEvents: (StreakEventID.Kind) -> [StreakEventID]
    var onFreezeEarned: () -> Void
    var goalShown: Int
    var goalTotal: Int
    var goalLabel: String
    var goalSpeech: String

    @State private var showingSnowflake = false
    @State private var rescueToken = 0

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: 12) {
                streakMark
                Spacer(minLength: 8)
                dailyGoal
            }
            VStack(alignment: .leading, spacing: 12) {
                streakMark
                dailyGoal
            }
        }
        .onAppear(perform: claimPending)
        .onChange(of: pendingEvents) { _, _ in claimPending() }
    }

    private var streakMark: some View {
        StreakMark(
            shown: streakShown,
            count: streakCount,
            pulse: streakPulse,
            animates: animates,
            showingSnowflake: showingSnowflake,
            rescueToken: rescueToken
        )
    }

    private var dailyGoal: some View {
        HStack(spacing: 8) {
            DailyGoalRing(
                shown: goalShown,
                total: goalTotal,
                animates: animates
            )
            Text(verbatim: goalLabel)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(Lapis.text)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
                .multilineTextAlignment(.leading)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: goalSpeech))
    }

    /// Claims each stored day once. A second call, and a later visit, get nothing.
    private func claimPending() {
        let rescues = claimEvents(.rescuedDay)
        if !rescues.isEmpty {
            showingSnowflake = true
            rescueToken += 1
        }
        let earned = claimEvents(.freezeEarned)
        if !earned.isEmpty {
            onFreezeEarned()
        }
    }
}

/// The play glyph stays in the middle of its ring. Both use the body text style,
/// so a larger Dynamic Type size grows the ring with the glyph.
private struct ContinuePlayMark: View {
    @ScaledMetric(relativeTo: .body) private var side: CGFloat = 40
    @ScaledMetric(relativeTo: .body) private var corner: CGFloat = 12

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: corner, style: .continuous)
                .fill(QuizChrome.tint)
                .overlay {
                    RoundedRectangle(cornerRadius: corner, style: .continuous)
                        .strokeBorder(Lapis.primary, lineWidth: 1)
                }
            Image(systemName: "play.fill")
                .font(.body.weight(.bold))
                .foregroundStyle(Lapis.primary)
        }
        .frame(width: side, height: side)
        .accessibilityHidden(true)
    }
}

/// The streak number and one pulse of the saffron star.
///
/// Reduce Motion and VoiceOver show the final number at once and do not pulse the star.
/// A rescued day fades a snowflake inside that star once. The glyph sits on a badge
/// circle, clipped to the icon, so the count beside it stays clear. A new freeze asks
/// the home to play the larger star below this row. The star card carries the earned line.
private struct StreakMark: View {
    var shown: Int
    var count: Int
    var pulse: Int
    var animates: Bool
    var showingSnowflake: Bool
    var rescueToken: Int

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var snowflakeOpacity = 0.0

    private var iconSide: CGFloat { CGFloat(FreezeCelebrationLayout.streakIconSide) }

    var body: some View {
        HStack(spacing: 8) {
            ZStack {
                Octagram()
                    .fill(Lapis.saffron)
                    .frame(width: iconSide, height: iconSide)
                    .modifier(StreakStarPulse(token: pulse))
            }
            .frame(width: iconSide, height: iconSide)
            .overlay { snowflake }
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 0) {
                Text(shown, format: .number)
                    .font(.title2.weight(.bold).monospacedDigit())
                    .foregroundStyle(Lapis.text)
                    .contentTransition(.numericText())
                    .animation(animates ? .easeOut(duration: CelebrationMotion.streakPulse) : nil, value: shown)
                    .accessibilityHidden(true)
                Text(verbatim: ApprovedCopy.dayStreak)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Lapis.secondaryText)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: CelebrationCopy.streakSpoken(count, label: ApprovedCopy.dayStreak)))
        .task(id: rescueToken) { await playRescue() }
    }

    @ViewBuilder private var snowflake: some View {
        if showingSnowflake {
            let badge = CGFloat(FreezeCelebrationLayout.rescueBadgeSide)
            ZStack {
                Circle()
                    .fill(Lapis.badge)
                    .frame(width: badge, height: badge)
                Image(systemName: "snowflake")
                    .font(.system(size: CGFloat(FreezeCelebrationLayout.rescueGlyphSide), weight: .bold))
                    .foregroundStyle(Lapis.badgeInk)
            }
            .frame(width: iconSide, height: iconSide)
            .opacity(snowflakeOpacity)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }

    /// Opacity only. Reduce Motion uses the shorter fade and still starts from zero.
    private func playRescue() async {
        guard rescueToken > 0, showingSnowflake else { return }
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) { snowflakeOpacity = 0 }
        await Task.yield()
        guard !Task.isCancelled else { return }
        withAnimation(Motion.rescueFade(reduceMotion: reduceMotion)) { snowflakeOpacity = 1 }
    }
}

/// The new-freeze star, in its own card under the streak row.
///
/// It is larger than the lesson-finish star, with girih behind it and a lapis ring.
/// Motion unfolds, holds, then shrinks and fades upward toward the streak icon.
/// Reduce Motion only changes opacity: fade in, hold, fade out. Without VoiceOver,
/// the end of that timeline removes the card. With VoiceOver the card stays at
/// the held frame until a tap or leaving the home. Speech finishing does not
/// remove it. The count stays in the row above. VoiceOver reads one final
/// sentence for this event and does not speak the phases.
private struct FreezeEarnedCelebration: View {
    var count: Int
    var onDismiss: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(\.layoutDirection) private var layoutDirection
    @AccessibilityFocusState private var freezeFocused: Bool
    @State private var frame = FreezeStarFrame(
        opacity: 0, scale: 0.3, rotationDegrees: -45, offsetTowardIcon: 0, girihOpacity: 0
    )
    @State private var skipped = false
    @State private var didFocusFreeze = false

    private var speech: String {
        FreezeStarSpeech.label(count: count, dayStreak: ApprovedCopy.dayStreak)
    }

    var body: some View {
        let side = CGFloat(FreezeCelebrationLayout.starSide)
        VStack(spacing: 0) {
            ZStack {
                Octagram()
                    .fill(Lapis.saffron)
                    .overlay {
                        Octagram().strokeBorder(Lapis.ring, lineWidth: 1)
                    }
                    .frame(width: side, height: side)
                    .scaleEffect(frame.scale)
                    .rotationEffect(.degrees(frame.rotationDegrees))
                    .opacity(frame.opacity)
                    .offset(travel)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            Text(verbatim: ApprovedCopy.streakFreezeEarned)
                .font(.headline.weight(.semibold))
                .foregroundStyle(Lapis.badgeInk)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 16)
                .padding(.bottom, 16)
                .opacity(frame.opacity)
        }
        .frame(maxWidth: .infinity)
        .frame(height: CGFloat(FreezeCelebrationLayout.cardHeight))
        .background {
            Lapis.heroGradient
            GirihPattern()
                .opacity(frame.girihOpacity)
        }
        .clipShape(RoundedRectangle(cornerRadius: CGFloat(FreezeCelebrationLayout.cornerRadius), style: .continuous))
        .contentShape(Rectangle())
        .onTapGesture(perform: skip)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: speech))
        .accessibilityFocused($freezeFocused)
        .transition(.identity)
        .task { await play() }
        .task {
            guard !didFocusFreeze else { return }
            didFocusFreeze = true
            freezeFocused = true
        }
    }

    /// Up, and toward the trailing streak icon. The card is clipped, so this cannot cover the count.
    private var travel: CGSize {
        let amount = CGFloat(frame.offsetTowardIcon)
        let towardTrailing: CGFloat = layoutDirection == .rightToLeft ? -1 : 1
        return CGSize(width: amount * 0.65 * towardTrailing, height: -amount)
    }

    private func play() async {
        let plan = FreezeStarPlan.make(reduceMotion: reduceMotion, voiceOver: voiceOver, skipped: false)
        guard let first = plan.phases.first else {
            onDismiss()
            return
        }
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) { frame = first.starts }
        await Task.yield()
        for phase in plan.phases {
            if Task.isCancelled || skipped { return }
            if let animation = Motion.freezePhase(phase) {
                withAnimation(animation) { frame = phase.ends }
            } else {
                frame = phase.ends
            }
            if phase.duration > 0 {
                try? await Task.sleep(for: .seconds(phase.duration))
            }
            if Task.isCancelled || skipped { return }
        }
        if Task.isCancelled || skipped { return }
        guard plan.removesOverlay else { return }
        onDismiss()
    }

    private func skip() {
        skipped = true
        onDismiss()
    }
}

/// Scale 0.6, through 1.25, back to 1. One play, about 0.45 s.
private struct StreakStarPulse: ViewModifier {
    var token: Int

    func body(content: Content) -> some View {
        content.keyframeAnimator(initialValue: 1.0, trigger: token) { view, scale in
            view.scaleEffect(token == 0 ? 1 : scale)
        } keyframes: { _ in
            KeyframeTrack {
                LinearKeyframe(0.6, duration: 0.01)
                CubicKeyframe(1.25, duration: CelebrationMotion.streakPulse * 0.59)
                CubicKeyframe(1.0, duration: CelebrationMotion.streakPulse * 0.40)
            }
        }
    }
}

/// Today's learned word. Pronunciation is the large line. Pashto is the
/// smaller line under it, the same secondary size as a learn-list row.
/// The back is the English meaning.
///
/// The border is the same 1 pt lapis outline as the lesson bar, on the Today surface.
/// Pronunciation uses the body text colour. Reduce Motion crossfades. A turn
/// counter-rotates the meaning so it is not mirrored. Only the face that is
/// showing is accessible. The back is the meaning itself: no second label
/// was approved for turning back to the word. VoiceOver reads the stored
/// Pashto and the stored pronunciation.
private struct DailyWordCard: View {
    var word: DailyWord

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var face: DailyWordFace = .front
    /// Plays only from the speaker. Showing the meaning does not start or stop it.
    @State private var clipPlayer = GreetingsClipPlayer()
    @AppStorage(ProfileSettingsStore.audioSpeedKey) private var audioSpeedRaw = AudioSpeed.normal.rawValue
    @ScaledMetric(relativeTo: .largeTitle) private var pronunciationSize: CGFloat = CGFloat(DailyWordLayout.pronunciationPointSize)
    @ScaledMetric(relativeTo: .body) private var pashtoSize: CGFloat = CGFloat(DailyWordLayout.pashtoPointSize)

    private var greetingsRate: Float { GreetingsPlaybackRate.rate(for: audioSpeedRaw) }

    private var presentation: DailyWordPresentation {
        DailyWordPresentation(face: face, reduceMotion: reduceMotion)
    }

    /// A blank pronunciation leaves Pashto as the only line, at the large size.
    private var pronunciationLeads: Bool {
        guard DailyWordLayout.pronunciationLeads else { return false }
        guard let pronunciation = word.pronunciation else { return false }
        return !pronunciation.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(verbatim: ApprovedCopy.wordOfTheDay)
                .font(.headline.weight(.semibold))
                .foregroundStyle(Lapis.text)
                .frame(maxWidth: .infinity, alignment: .leading)
            ZStack {
                frontFace
                backFace
            }
            .frame(maxWidth: .infinity)
            if presentation.showsFront {
                Button(action: showMeaning) {
                    Text(verbatim: ApprovedCopy.showMeaning)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(Lapis.text)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Lapis.background)
        .clipShape(RoundedRectangle(cornerRadius: CGFloat(DailyWordLayout.cornerRadius), style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: CGFloat(DailyWordLayout.cornerRadius), style: .continuous)
                .strokeBorder(Lapis.primary, lineWidth: CGFloat(DailyWordLayout.borderWidth))
        }
        .onDisappear {
            clipPlayer.stop()
        }
    }

    private var frontFace: some View {
        frontWords
            .padding(.vertical, 8)
            .modifier(DailyWordSpin(
                angle: presentation.frontAngle,
                shown: presentation.showsFront,
                spins: presentation.flip.rotates
            ))
            .allowsHitTesting(presentation.showsFront)
    }

    /// Pronunciation, with Play beside it when this word has a clip.
    /// The button does not turn the card.
    @ViewBuilder
    private var frontWords: some View {
        if let url = clipURL {
            HStack(alignment: .center, spacing: 8) {
                spokenWord
                    .frame(maxWidth: .infinity)
                PronunciationPlayButton(
                    isPlaying: clipPlayer.playingURL == url,
                    tint: Lapis.text
                ) {
                    clipPlayer.play(url, rate: greetingsRate)
                }
                .accessibilityHidden(!presentation.showsFront)
            }
        } else {
            spokenWord
        }
    }

    private var spokenWord: some View {
        pashtoLine
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: DailyWordSpeech.active(word: word, face: .front)))
            .accessibilityHidden(!presentation.showsFront)
    }

    private var clipURL: URL? {
        guard let directory = Bundle.main.resourceURL else { return nil }
        return GreetingsAudio.url(for: word.itemID, in: directory)
    }

    private var backFace: some View {
        Button(action: showWord) {
            Text(verbatim: word.meaning)
                .font(.title2.weight(.semibold))
                .foregroundStyle(Lapis.text)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .environment(\.layoutDirection, .leftToRight)
        }
        .buttonStyle(.plain)
        .modifier(DailyWordSpin(
            angle: presentation.backAngle,
            shown: presentation.showsBack,
            spins: presentation.flip.rotates
        ))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: DailyWordSpeech.active(word: word, face: .back)))
        .accessibilityAddTraits(.isButton)
        .accessibilityHidden(!presentation.showsBack)
        .allowsHitTesting(presentation.showsBack)
    }

    private var pashtoLine: some View {
        PashtoLine(
            text: word.pashto,
            pronunciation: word.pronunciation,
            arabic: QuizPresentation.containsArabicScript(word.pashto),
            pronunciationColor: Lapis.text,
            scriptColor: pronunciationLeads ? Lapis.wordListPashto : nil,
            scriptFont: pronunciationLeads ? .system(size: pashtoSize, weight: .regular) : nil,
            fitsWidth: true,
            centers: true,
            pronunciationSize: pronunciationLeads ? pronunciationSize : nil,
            pronunciationLeads: pronunciationLeads
        )
        .font(pronunciationLeads ? .body : .largeTitle.weight(.medium))
        .foregroundStyle(Lapis.text)
        .fixedSize(horizontal: false, vertical: true)
    }

    private func showMeaning() {
        flip(to: .back)
    }

    /// Returns to the word. The control's name is the meaning. No extra label.
    private func showWord() {
        flip(to: .front)
    }

    private func flip(to next: DailyWordFace) {
        withAnimation(Motion.dailyWordFlip(reduceMotion: reduceMotion)) {
            face = next
        }
    }
}

/// Hides a daily-word face once it has turned past the edge, so the meaning is not mirrored.
///
/// Reduce Motion leaves the angle at 0 and only changes opacity. The face does not scale or travel.
private struct DailyWordSpin: ViewModifier, Animatable {
    var angle: Double
    var shown: Bool
    var spins: Bool

    nonisolated var animatableData: Double {
        get { angle }
        set { angle = newValue }
    }

    func body(content: Content) -> some View {
        content
            .rotation3DEffect(
                .degrees(spins ? angle : 0),
                axis: (x: 0, y: 1, z: 0),
                perspective: spins ? 0.6 : 0
            )
            .opacity(visible ? 1 : 0)
            .accessibilityHidden(!visible)
    }

    private var visible: Bool {
        guard spins else { return shown }
        return DailyWordFlipVisibility.showsFace(angle: angle)
    }
}

/// Catalog strings for the celebration. The English matches `CelebrationCopy`.
enum ApprovedCopy {
    static var lessonComplete: String { String(localized: "celebration.lessonComplete") }
    static var correct: String { String(localized: "celebration.correct") }
    static var dayStreak: String { String(localized: "celebration.dayStreak") }
    static var streakFreezeEarned: String { String(localized: "celebration.streakFreezeEarned") }
    static var wordOfTheDay: String { String(localized: "today.wordOfTheDay") }
    static var showMeaning: String { String(localized: "today.showMeaning") }
    static var dailyGoal: String { String(localized: "celebration.dailyGoal") }
    static var toGo: String { String(localized: "celebration.toGo") }
    static var goalReached: String { String(localized: "celebration.goalReached") }
    static var wordOne: String { String(localized: "celebration.word.one") }
    static var wordOther: String { String(localized: "celebration.word.other") }
    static var now: String { String(localized: "path.now") }
    static var locked: String { String(localized: "path.locked") }
    static var learn: String { String(localized: "module.section.learn") }
    static var phrases: String { String(localized: "module.section.phrases") }
    static var practice: String { String(localized: "module.section.practice") }
    static var quiz: String { String(localized: "module.section.quiz") }
}

/// Screenshot harness only. The home shows this card once a word has been learned.
struct DailyWordScreenshotScreen: View {
    private var word: DailyWord {
        DailyWord(
            itemID: ItemID(rawValue: "e-manana") ?? ItemID(rawValue: "e-xa")!,
            pashto: "مننه",
            pronunciation: "ma-NA-na",
            meaning: "Thank you"
        )
    }

    var body: some View {
        DailyWordCard(word: word)
            .padding(16)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(Lapis.background.ignoresSafeArea())
            .accessibilityIdentifier("word-of-the-day")
    }
}

/// Lesson-complete celebration.
///
/// The unit ring fills, then unfolds into a 16-point girih star. The praise
/// and Continue stay. Reduce Motion, and a settled screenshot, open on that
/// last frame and do not animate. The pronunciation clip plays only from Play.
struct CategoryCelebrationScreen: View {
    var offer: CategoryCelebrationOffer
    /// Opens on the settled frame. Screenshot capture uses this.
    var startsSettled: Bool = false
    var onContinue: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @AccessibilityFocusState private var praiseFocused: Bool
    @State private var phase: CategoryCelebrationPhase = .ring
    @State private var morph: CGFloat = 0
    @State private var starSide: CGFloat = CGFloat(CategoryCelebrationStar.ringSide)
    @State private var ringShown: Double
    /// Plays only from the speaker button. Nothing starts when the screen appears.
    @State private var clipPlayer = GreetingsClipPlayer()
    @AppStorage(ProfileSettingsStore.audioSpeedKey) private var audioSpeedRaw = AudioSpeed.normal.rawValue

    @ScaledMetric(relativeTo: .title3) private var cardLabelSize: CGFloat = 20
    @ScaledMetric(relativeTo: .body) private var unitLabelSize: CGFloat = 18
    @ScaledMetric(relativeTo: .largeTitle) private var praiseSize: CGFloat = 48
    @ScaledMetric(relativeTo: .title2) private var pashtoSize: CGFloat = 30

    init(
        offer: CategoryCelebrationOffer,
        startsSettled: Bool = false,
        onContinue: @escaping () -> Void
    ) {
        self.offer = offer
        self.startsSettled = startsSettled
        self.onContinue = onContinue
        _ringShown = State(initialValue: startsSettled ? offer.ringTo : offer.ringFrom)
        if startsSettled {
            _phase = State(initialValue: .praise)
            _morph = State(initialValue: 1)
            _starSide = State(initialValue: CGFloat(CategoryCelebrationStar.praiseSide))
        }
    }

    private var palette: Lapis.MenuCard {
        if let family = offer.colorFamily { return Lapis.MenuCard.resolve(family: family) }
        return Lapis.MenuCard.resolve(offer.unitID)
    }

    private var shownPhase: CategoryCelebrationPhase {
        if startsSettled { return .praise }
        if CategoryCelebrationPlayback.opening(reduceMotion: reduceMotion) == .praise {
            return .praise
        }
        return phase
    }

    private var shownMorph: CGFloat {
        if startsSettled || reduceMotion { return 1 }
        return morph
    }

    private var shownStarSide: CGFloat {
        if startsSettled || reduceMotion {
            return CGFloat(CategoryCelebrationStar.praiseSide)
        }
        return starSide
    }

    var body: some View {
        ZStack {
            backdrop
            if shownPhase == .ring {
                ringStage
            } else {
                praiseStage
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Lapis.background.ignoresSafeArea())
        .transaction { transaction in
            if reduceMotion || startsSettled {
                transaction.disablesAnimations = true
            }
        }
        .task { await play() }
        .onDisappear { clipPlayer.stop() }
        .accessibilityIdentifier("celebration")
    }

    private var backdrop: some View {
        ZStack {
            Lapis.background
            if shownPhase != .ring {
                GeometryReader { proxy in
                    RadialGradient(
                        stops: [
                            .init(color: palette.fill, location: 0),
                            .init(
                                color: Lapis.background,
                                location: colorScheme == .dark ? 0.62 : 0.60
                            ),
                        ],
                        center: UnitPoint(x: 0.5, y: 0.42),
                        startRadius: 0,
                        endRadius: max(proxy.size.width, proxy.size.height)
                    )
                }
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }

    /// The unit card. The ring fills from the progress already stored.
    private var ringStage: some View {
        VStack {
            Spacer()
            HStack(alignment: .center, spacing: 12) {
                Text(verbatim: offer.unitName)
                    .font(.system(size: cardLabelSize, weight: .heavy))
                    .tracking(cardLabelSize * 0.06)
                    .foregroundStyle(palette.hue)
                    .multilineTextAlignment(.leading)
                    .lineLimit(2)
                    .minimumScaleFactor(0.7)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                progressRing
            }
            .padding(.horizontal, 22)
            .frame(maxWidth: .infinity, minHeight: 88)
            .background {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(palette.hue)
                    .offset(y: 5)
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(palette.fill)
            }
            .padding(.bottom, 5)
            Spacer()
            Spacer()
        }
        .padding(.horizontal, 20)
    }

    private var progressRing: some View {
        ZStack {
            Circle()
                .stroke(palette.hue.opacity(0.25), lineWidth: 6)
            Circle()
                .trim(from: 0, to: max(0, min(1, ringShown)))
                .stroke(palette.hue, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
        .padding(5)
        .frame(width: 44, height: 44)
        .accessibilityHidden(true)
    }

    private var praiseStage: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(spacing: 0) {
                    Spacer(minLength: 0)
                    VStack(spacing: 18) {
                        GirihStarStack(morph: shownMorph, hue: palette.hue, fill: palette.fill)
                            .frame(width: shownStarSide, height: shownStarSide)
                            .accessibilityHidden(true)
                        if shownPhase == .praise {
                            praiseCopy
                        }
                    }
                    .padding(.horizontal, 24)
                    .padding(.vertical, 12)
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity, minHeight: proxy.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }

    private var praiseCopy: some View {
        VStack(spacing: 18) {
            Text(verbatim: offer.unitName)
                .font(.system(size: unitLabelSize, weight: .heavy))
                .tracking(unitLabelSize * 0.08)
                .foregroundStyle(palette.hue)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.6)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity)
            PronunciationText(
                stored: CategoryCelebration.praise.pronunciation,
                points: praiseSize,
                color: CelebrationPalette.pronunciation,
                alignment: .center
            )
            .multilineTextAlignment(.center)
            .lineLimit(2)
            .minimumScaleFactor(0.5)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity)
            .accessibilityFocused($praiseFocused)
            Text(verbatim: CategoryCelebration.praise.pashto)
                .font(.system(size: pashtoSize, weight: .semibold))
                .foregroundStyle(palette.hue)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.5)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity)
                .environment(\.layoutDirection, .rightToLeft)
            if let url = clipURL {
                playButton(url)
            }
            Button(action: onContinue) {
                Text("quiz.continue.button")
                    .fixedSize(horizontal: false, vertical: true)
            }
            .buttonStyle(CelebrationContinueStyle())
            .frame(maxWidth: 320)
            .padding(.top, 12)
        }
    }

    /// The bundled clip for this phrase, when the file is in the app.
    private var clipURL: URL? {
        guard let directory = Bundle.main.resourceURL else { return nil }
        return GreetingsAudio.url(for: CategoryCelebration.praiseItemID, in: directory)
    }

    /// Outline speaker. The label is spoken. The icon has no other text.
    private func playButton(_ url: URL) -> some View {
        Button {
            clipPlayer.play(url, rate: GreetingsPlaybackRate.rate(for: audioSpeedRaw))
        } label: {
            Image(systemName: "speaker.wave.2")
                .font(.body.weight(.semibold))
                .foregroundStyle(palette.hue)
                .padding(.vertical, 12)
                .padding(.horizontal, 20)
                .background {
                    Capsule(style: .continuous)
                        .stroke(palette.hue, lineWidth: 2)
                }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "Play"))
        .accessibilityAddTraits(.isButton)
    }

    private func play() async {
        if startsSettled || reduceMotion {
            praiseFocused = true
            return
        }
        phase = .ring
        morph = 0
        starSide = CGFloat(CategoryCelebrationStar.ringSide)
        ringShown = offer.ringFrom
        withAnimation(.easeOut(duration: CategoryCelebrationPlayback.ringFill)) {
            ringShown = offer.ringTo
        }
        try? await Task.sleep(for: .seconds(CategoryCelebrationPlayback.ringFill))
        guard !Task.isCancelled else { return }
        withAnimation(.easeOut(duration: CategoryCelebrationPlayback.unfold)) {
            phase = .unfold
            morph = 1
            starSide = CGFloat(CategoryCelebrationStar.unfoldSide)
        }
        try? await Task.sleep(for: .seconds(CategoryCelebrationPlayback.unfold))
        guard !Task.isCancelled else { return }
        withAnimation(.easeOut(duration: 0.2)) {
            phase = .praise
            starSide = CGFloat(CategoryCelebrationStar.praiseSide)
        }
        praiseFocused = true
    }
}

/// Outer, middle, and saffron center. `morph` 0 is a circle and 1 is the star.
private struct GirihStarStack: View {
    var morph: CGFloat
    var hue: Color
    var fill: Color

    var body: some View {
        let layers = CategoryCelebrationStar.layers
        ZStack {
            GirihStarShape(outer: layers[0].outer, inner: layers[0].inner, morph: morph)
                .fill(hue)
            GirihStarShape(outer: layers[1].outer, inner: layers[1].inner, morph: morph)
                .fill(fill)
            GirihStarShape(outer: layers[2].outer, inner: layers[2].inner, morph: morph)
                .fill(Lapis.saffron)
        }
    }
}

private struct GirihStarShape: Shape {
    var outer: Double
    var inner: Double
    var morph: CGFloat

    var animatableData: CGFloat {
        get { morph }
        set { morph = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let points = CategoryCelebrationStar.points(
            outer: outer,
            inner: inner,
            morph: Double(morph)
        )
        guard let first = points.first else { return Path() }
        let scale = min(rect.width, rect.height) / CategoryCelebrationStar.viewBox
        func place(_ vertex: CategoryCelebrationStar.Vertex) -> CGPoint {
            CGPoint(
                x: rect.midX + vertex.x * scale,
                y: rect.midY + vertex.y * scale
            )
        }
        var path = Path()
        path.move(to: place(first))
        for vertex in points.dropFirst() {
            path.addLine(to: place(vertex))
        }
        path.closeSubpath()
        return path
    }
}

/// Navy Continue. Dark mode uses the light blue face from the sketch.
private struct CelebrationContinueStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.title3.weight(.heavy))
            .foregroundStyle(CelebrationPalette.buttonInk)
            .multilineTextAlignment(.center)
            .lineLimit(2)
            .minimumScaleFactor(0.5)
            .frame(maxWidth: .infinity, minHeight: 60)
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .background {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(CelebrationPalette.buttonLip)
                    .offset(y: 5)
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(CelebrationPalette.buttonFill)
                    .offset(y: configuration.isPressed ? 2 : 0)
            }
            .padding(.bottom, 5)
            .opacity(configuration.isPressed ? 0.92 : 1)
    }
}

private enum CelebrationPalette {
    static let pronunciation = dynamic(light: 0x1E293B, dark: 0xF8FAFC)
    static let buttonFill = dynamic(light: 0x1E3A8A, dark: 0x93B4F5)
    static let buttonInk = dynamic(light: 0xFFFFFF, dark: 0x0F172A)
    static let buttonLip = dynamic(light: 0x0F1F4D, dark: 0x4A6BD6)

    private static func dynamic(light: UInt32, dark: UInt32) -> Color {
        Color(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark ? ui(dark) : ui(light)
        })
    }

    private static func ui(_ hex: UInt32) -> UIColor {
        UIColor(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: 1
        )
    }
}

// category-overview-views

enum CategoryOverviewMotion {
    /// Pressed row, 120–180 ms. No scale.
    static let press = 0.15
    /// Quiz bar, 200–350 ms.
    static let progress = 0.28
}

struct CategoryOverviewPalette: Equatable {
    var background: Color
    var elevated: Color
    var press: Color
    var text: Color
    var secondary: Color
    var accent: Color
    var divider: Color
    var success: Color
    var warning: Color

    static func resolve(_ scheme: ColorScheme) -> CategoryOverviewPalette {
        scheme == .dark ? dark : light
    }

    // 0x101625 0x1C2638 0x253757 0xF4F6FC 0x9CAAC2 0x8EADF5 0x303B50 0x61B99A 0xE7B96B
    static let dark = CategoryOverviewPalette(
        background: rgb(0x101625),
        elevated: rgb(0x1C2638),
        press: rgb(0x253757),
        text: rgb(0xF4F6FC),
        secondary: rgb(0x9CAAC2),
        accent: rgb(0x8EADF5),
        divider: rgb(0x303B50),
        success: rgb(0x61B99A),
        warning: rgb(0xE7B96B)
    )

    // 0xFAF8F3 0xFFFFFF 0xF1F2F5 0x17211D 0x636F82 0x3159B7 0xE6E8ED 0x1F7A57 0x8A5A12
    static let light = CategoryOverviewPalette(
        background: rgb(0xFAF8F3),
        elevated: rgb(0xFFFFFF),
        press: rgb(0xF1F2F5),
        text: rgb(0x17211D),
        secondary: rgb(0x636F82),
        accent: rgb(0x3159B7),
        divider: rgb(0xE6E8ED),
        success: rgb(0x1F7A57),
        warning: rgb(0x8A5A12)
    )

    private static func rgb(_ hex: UInt32) -> Color {
        Color(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}

/// Screenshot capture of the category page, with every status on one screen.
struct CategoryOverviewScreenshotScreen: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let overview = CategoryOverview.previewEveryStatus
        let palette = CategoryOverviewPalette.resolve(colorScheme)
        let icon = Lapis.MenuCard.resolve(family: "lapis")
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                CategoryOverviewHeader(
                    title: overview.title,
                    subtitle: overview.subtitle,
                    progressLabel: overview.progressLabel,
                    fraction: overview.fraction,
                    showsProgress: overview.totalQuizzes > 0,
                    palette: palette,
                    onBack: {}
                )
                ForEach(overview.sections) { section in
                    CategoryOverviewSectionBlock(
                        kind: section.kind,
                        rows: section.rows,
                        palette: palette,
                        iconFill: icon.fill,
                        iconHue: icon.hue,
                        identifiable: true,
                        onOpen: { _ in }
                    )
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 24)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(palette.background.ignoresSafeArea())
        .accessibilityIdentifier("category-overview")
    }
}

private struct CategoryOverviewHeader: View {
    var title: String
    var subtitle: String
    var progressLabel: String
    var fraction: Double
    var showsProgress: Bool
    var palette: CategoryOverviewPalette
    var onBack: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown: Double = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Button(action: onBack) {
                HStack(spacing: 4) {
                    Image(systemName: "chevron.backward")
                        .font(.body.weight(.semibold))
                        .accessibilityHidden(true)
                    Text(verbatim: "Learn")
                        .font(.body.weight(.semibold))
                }
                .foregroundStyle(palette.accent)
                .frame(minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(verbatim: "Learn"))
            .accessibilityIdentifier("category-back")
            Text(verbatim: title)
                .font(.title.weight(.semibold))
                .foregroundStyle(palette.text)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if !subtitle.isEmpty {
                Text(verbatim: subtitle)
                    .font(.subheadline)
                    .foregroundStyle(palette.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 2)
            }
            if showsProgress {
                Text(verbatim: progressLabel)
                    .font(.subheadline)
                    .foregroundStyle(palette.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 12)
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(palette.divider)
                        Capsule()
                            .fill(palette.accent)
                            .frame(width: max(0, geo.size.width * shown))
                    }
                }
                .frame(height: 4)
                .padding(.top, 7)
                .accessibilityHidden(true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onAppear {
            if reduceMotion {
                shown = fraction
            } else {
                withAnimation(.easeInOut(duration: CategoryOverviewMotion.progress)) {
                    shown = fraction
                }
            }
        }
        .onChange(of: fraction) { _, next in
            if reduceMotion {
                shown = next
            } else {
                withAnimation(.easeInOut(duration: CategoryOverviewMotion.progress)) {
                    shown = next
                }
            }
        }
    }
}

private struct CategoryOverviewSectionBlock: View {
    var kind: LessonKind
    var rows: [CategoryOverview.Row]
    var palette: CategoryOverviewPalette
    var iconFill: Color
    var iconHue: Color
    var identifiable: Bool
    var onOpen: (LessonID) -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(verbatim: shownHeading)
                .font(.caption.weight(.semibold))
                .tracking(0.6)
                .foregroundStyle(palette.secondary)
                .accessibilityLabel(Text(verbatim: heading))
                .accessibilityAddTraits(.isHeader)
            VStack(spacing: 0) {
                ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                    if index > 0 {
                        Rectangle()
                            .fill(palette.divider)
                            .frame(height: 0.5)
                            .padding(.leading, dynamicTypeSize.isAccessibilitySize ? 14 : 60)
                            .accessibilityHidden(true)
                    }
                    CategoryOverviewLessonRow(
                        row: row,
                        palette: palette,
                        iconFill: iconFill,
                        iconHue: iconHue,
                        identifiable: identifiable,
                        onOpen: { onOpen(row.id) }
                    )
                }
            }
            .background(palette.elevated)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
    }

    private var heading: String {
        switch kind {
        case .learn: "Learn"
        case .phrases: "Phrases"
        case .practice: "Practice"
        }
    }

    /// Drawn in capitals. VoiceOver reads `heading`, not this line.
    private var shownHeading: String {
        switch kind {
        case .learn: "LEARN"
        case .phrases: "PHRASES"
        case .practice: "PRACTICE"
        }
    }
}

private struct CategoryOverviewLessonRow: View {
    var row: CategoryOverview.Row
    var palette: CategoryOverviewPalette
    var iconFill: Color
    var iconHue: Color
    var identifiable: Bool
    var onOpen: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .body) private var iconSide: CGFloat = 32
    @ScaledMetric(relativeTo: .body) private var glyph: CGFloat = 17

    var body: some View {
        Button(action: onOpen) {
            Group {
                if dynamicTypeSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: 8) {
                        iconMark(side: 36, glyph: 18)
                        rowMain
                    }
                } else {
                    HStack(alignment: .center, spacing: 10) {
                        iconMark(side: iconSide, glyph: glyph)
                        rowMain
                    }
                }
            }
            .padding(.horizontal, dynamicTypeSize.isAccessibilitySize ? 10 : 14)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(CategoryOverviewPressStyle(palette: palette))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "\(row.title), \(row.countLabel), \(row.status.title)"))
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier(identifiable ? row.id.rawValue : "")
    }

    /// Status stays beside the title when that column still has room for its
    /// longest word. It drops under the count only when the line is too narrow.
    private var rowMain: some View {
        ViewThatFits(in: .horizontal) {
            CategoryOverviewBesideRow(row: row, palette: palette)
            CategoryOverviewStackedRow(row: row, palette: palette)
        }
    }

    private func iconMark(side: CGFloat, glyph: CGFloat) -> some View {
        Image(systemName: symbol)
            .font(.system(size: glyph, weight: .semibold))
            .foregroundStyle(iconHue)
            .frame(width: side, height: side)
            .background(iconFill)
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .accessibilityHidden(true)
    }

    private var symbol: String {
        switch row.icon {
        case .person: "person"
        case .check: "checkmark"
        case .chat: "bubble.left"
        case .target: "target"
        case .bowl: "fork.knife"
        case .cup: "cup.and.saucer"
        }
    }
}

/// Title, count, status, and chevron. Status sits immediately before the chevron.
private struct CategoryOverviewBesideRow: View {
    var row: CategoryOverview.Row
    var palette: CategoryOverviewPalette

    var body: some View {
        CategoryOverviewBesideLayout {
            titleWords
            countWords
            CategoryOverviewStatus(status: row.status, palette: palette)
            chevron
        }
    }

    private var titleWords: some View {
        CategoryOverviewWords(
            text: row.title,
            font: .body.weight(.medium),
            color: palette.text,
            role: .title
        )
    }

    private var countWords: some View {
        CategoryOverviewWords(
            text: row.countLabel,
            font: .subheadline,
            color: palette.secondary,
            role: .count
        )
    }

    private var chevron: some View {
        Image(systemName: "chevron.forward")
            .font(.footnote.weight(.semibold))
            .foregroundStyle(palette.secondary)
            .accessibilityHidden(true)
    }
}

/// Same pieces, with the status under the count when the line cannot hold it.
private struct CategoryOverviewStackedRow: View {
    var row: CategoryOverview.Row
    var palette: CategoryOverviewPalette

    var body: some View {
        CategoryOverviewStackedLayout {
            CategoryOverviewWords(
                text: row.title,
                font: .body.weight(.medium),
                color: palette.text,
                role: .title
            )
            CategoryOverviewWords(
                text: row.countLabel,
                font: .subheadline,
                color: palette.secondary,
                role: .count
            )
            CategoryOverviewStatus(status: row.status, palette: palette)
            Image(systemName: "chevron.forward")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(palette.secondary)
                .accessibilityHidden(true)
        }
    }
}

/// One word per text, so a line breaks only at a space.
private struct CategoryOverviewWords: View {
    enum Role {
        case title
        case count
    }

    var text: String
    var font: Font
    var color: Color
    var role: Role

    @ScaledMetric(relativeTo: .body) private var titleSpace: CGFloat = 4.2
    @ScaledMetric(relativeTo: .subheadline) private var countSpace: CGFloat = 3.4
    @ScaledMetric(relativeTo: .body) private var titleLine: CGFloat = 2
    @ScaledMetric(relativeTo: .subheadline) private var countLine: CGFloat = 1

    private var words: [String] {
        text.split(separator: " ", omittingEmptySubsequences: true).map(String.init)
    }

    var body: some View {
        CategoryOverviewWordFlow(
            spacing: role == .title ? titleSpace : countSpace,
            lineSpacing: role == .title ? titleLine : countLine
        ) {
            ForEach(Array(words.enumerated()), id: \.offset) { _, word in
                Text(verbatim: word)
                    .font(font)
                    .foregroundStyle(color)
                    .fixedSize(horizontal: true, vertical: true)
                    .accessibilityHidden(true)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: text))
    }
}

private struct CategoryOverviewWordFlow: Layout {
    var spacing: CGFloat
    var lineSpacing: CGFloat

    nonisolated func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) -> CGSize {
        let lines = wrap(limit: proposal.width ?? .infinity, subviews: subviews)
        let gaps = CGFloat(max(lines.count - 1, 0)) * lineSpacing
        let height = lines.reduce(CGFloat(0)) { $0 + $1.height } + gaps
        let content = lines.map(\.width).max() ?? 0
        if let width = proposal.width, width.isFinite, width > 0, content <= width {
            return CGSize(width: width, height: max(height, 1))
        }
        return CGSize(width: content, height: max(height, 1))
    }

    nonisolated func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) {
        let lines = wrap(limit: bounds.width, subviews: subviews)
        var y = bounds.minY
        for (lineIndex, line) in lines.enumerated() {
            var x = bounds.minX
            for (offset, index) in line.indexes.enumerated() {
                if offset > 0 { x += spacing }
                let size = line.sizes[offset]
                subviews[index].place(
                    at: CGPoint(x: x, y: y),
                    anchor: .topLeading,
                    proposal: ProposedViewSize(width: size.width, height: size.height)
                )
                x += size.width
            }
            y += line.height
            if lineIndex < lines.count - 1 { y += lineSpacing }
        }
    }

    private nonisolated func wrap(limit: CGFloat, subviews: Subviews) -> [CategoryOverviewWordLine] {
        var lines: [CategoryOverviewWordLine] = []
        var current = CategoryOverviewWordLine()
        for index in subviews.indices {
            let size = subviews[index].sizeThatFits(.unspecified)
            let gap: CGFloat = current.indexes.isEmpty ? 0 : spacing
            let next = current.width + gap + size.width
            if !current.indexes.isEmpty, next > limit {
                lines.append(current)
                current = CategoryOverviewWordLine(indexes: [index], sizes: [size], width: size.width, height: size.height)
            } else {
                current.indexes.append(index)
                current.sizes.append(size)
                current.width = current.indexes.count == 1 ? size.width : next
                current.height = max(current.height, size.height)
            }
        }
        if !current.indexes.isEmpty || lines.isEmpty {
            lines.append(current)
        }
        return lines
    }
}

private struct CategoryOverviewWordLine {
    var indexes: [Int] = []
    var sizes: [CGSize] = []
    var width: CGFloat = 0
    var height: CGFloat = 0
}

/// Reports a width wider than the offer when the longest word and the status cannot share the line.
private struct CategoryOverviewBesideLayout: Layout {
    private let textSpacing: CGFloat = 2
    private let statusGap: CGFloat = 12
    private let chevronGap: CGFloat = 10

    nonisolated func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) -> CGSize {
        let pieces = measure(subviews)
        let minWidth = pieces.longest + statusGap + pieces.trailing
        if let width = proposal.width, width.isFinite, minWidth > width + 0.5 {
            return CGSize(width: minWidth, height: pieces.textHeight(textWidth: pieces.longest, subviews: subviews, textSpacing: textSpacing))
        }
        let width = proposal.width ?? minWidth
        let textWidth = max(pieces.longest, width - statusGap - pieces.trailing)
        let height = max(
            pieces.textHeight(textWidth: textWidth, subviews: subviews, textSpacing: textSpacing),
            max(pieces.status.height, pieces.chevron.height)
        )
        return CGSize(width: proposal.width ?? (textWidth + statusGap + pieces.trailing), height: height)
    }

    nonisolated func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) {
        let pieces = measure(subviews)
        let textWidth = max(0, bounds.width - statusGap - pieces.trailing)
        let title = subviews[0].sizeThatFits(ProposedViewSize(width: textWidth, height: nil))
        let count = subviews[1].sizeThatFits(ProposedViewSize(width: textWidth, height: nil))
        let textHeight = title.height + textSpacing + count.height
        let block = max(textHeight, max(pieces.status.height, pieces.chevron.height))
        let textY = bounds.minY + (block - textHeight) / 2
        subviews[0].place(at: CGPoint(x: bounds.minX, y: textY), anchor: .topLeading, proposal: ProposedViewSize(width: textWidth, height: title.height))
        subviews[1].place(at: CGPoint(x: bounds.minX, y: textY + title.height + textSpacing), anchor: .topLeading, proposal: ProposedViewSize(width: textWidth, height: count.height))
        let statusX = bounds.maxX - pieces.chevron.width - chevronGap - pieces.status.width
        let statusY = bounds.minY + (block - pieces.status.height) / 2
        let chevronY = bounds.minY + (block - pieces.chevron.height) / 2
        subviews[2].place(at: CGPoint(x: statusX, y: statusY), anchor: .topLeading, proposal: ProposedViewSize(width: pieces.status.width, height: pieces.status.height))
        subviews[3].place(at: CGPoint(x: bounds.maxX - pieces.chevron.width, y: chevronY), anchor: .topLeading, proposal: ProposedViewSize(width: pieces.chevron.width, height: pieces.chevron.height))
    }

    private nonisolated func measure(_ subviews: Subviews) -> CategoryOverviewRowMeasure {
        let status = subviews[2].sizeThatFits(.unspecified)
        let chevron = subviews[3].sizeThatFits(.unspecified)
        let longest = max(
            subviews[0].sizeThatFits(ProposedViewSize(width: 0, height: nil)).width,
            subviews[1].sizeThatFits(ProposedViewSize(width: 0, height: nil)).width
        )
        return CategoryOverviewRowMeasure(longest: longest, status: status, chevron: chevron, chevronGap: chevronGap)
    }
}

/// Title and count use the full width. The chevron sits on the status line, so a long title cannot run under it.
private struct CategoryOverviewStackedLayout: Layout {
    private let textSpacing: CGFloat = 2
    private let statusGap: CGFloat = 4
    private let chevronGap: CGFloat = 10

    nonisolated func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) -> CGSize {
        let width = proposal.width ?? 10_000
        let title = subviews[0].sizeThatFits(ProposedViewSize(width: width, height: nil))
        let count = subviews[1].sizeThatFits(ProposedViewSize(width: width, height: nil))
        let status = subviews[2].sizeThatFits(.unspecified)
        let chevron = subviews[3].sizeThatFits(.unspecified)
        let height = title.height + textSpacing + count.height + statusGap + max(status.height, chevron.height)
        return CGSize(width: proposal.width ?? max(title.width, count.width, status.width + chevronGap + chevron.width), height: height)
    }

    nonisolated func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) {
        let title = subviews[0].sizeThatFits(ProposedViewSize(width: bounds.width, height: nil))
        let count = subviews[1].sizeThatFits(ProposedViewSize(width: bounds.width, height: nil))
        let status = subviews[2].sizeThatFits(.unspecified)
        let chevron = subviews[3].sizeThatFits(.unspecified)
        subviews[0].place(at: CGPoint(x: bounds.minX, y: bounds.minY), anchor: .topLeading, proposal: ProposedViewSize(width: bounds.width, height: title.height))
        let countY = bounds.minY + title.height + textSpacing
        subviews[1].place(at: CGPoint(x: bounds.minX, y: countY), anchor: .topLeading, proposal: ProposedViewSize(width: bounds.width, height: count.height))
        let statusY = countY + count.height + statusGap
        let rowHeight = max(status.height, chevron.height)
        subviews[2].place(
            at: CGPoint(x: bounds.minX, y: statusY + (rowHeight - status.height) / 2),
            anchor: .topLeading,
            proposal: ProposedViewSize(width: max(0, bounds.width - chevron.width - chevronGap), height: status.height)
        )
        subviews[3].place(
            at: CGPoint(x: bounds.maxX - chevron.width, y: statusY + (rowHeight - chevron.height) / 2),
            anchor: .topLeading,
            proposal: ProposedViewSize(width: chevron.width, height: chevron.height)
        )
    }
}

private struct CategoryOverviewRowMeasure {
    var longest: CGFloat
    var status: CGSize
    var chevron: CGSize
    var chevronGap: CGFloat

    var trailing: CGFloat { status.width + chevronGap + chevron.width }

    nonisolated func textHeight(textWidth: CGFloat, subviews: LayoutSubviews, textSpacing: CGFloat) -> CGFloat {
        let title = subviews[0].sizeThatFits(ProposedViewSize(width: textWidth, height: nil))
        let count = subviews[1].sizeThatFits(ProposedViewSize(width: textWidth, height: nil))
        return title.height + textSpacing + count.height
    }
}

private struct CategoryOverviewStatus: View {
    var status: CategoryLessonStatus
    var palette: CategoryOverviewPalette

    var body: some View {
        HStack(spacing: 4) {
            marker
            Text(verbatim: status.title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(color)
                .fixedSize(horizontal: true, vertical: true)
        }
    }

    @ViewBuilder
    private var marker: some View {
        switch status {
        case .notStarted, .needsReview:
            EmptyView()
        case .inProgress:
            ZStack {
                Circle().stroke(palette.divider, lineWidth: 1.5)
                Circle()
                    .trim(from: 0, to: 0.35)
                    .stroke(palette.accent, style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
            .frame(width: 13, height: 13)
            .accessibilityHidden(true)
        case .completed:
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 13))
                .foregroundStyle(palette.success)
                .accessibilityHidden(true)
        }
    }

    private var color: Color {
        switch status {
        case .notStarted: palette.secondary
        case .inProgress: palette.accent
        case .completed: palette.success
        case .needsReview: palette.warning
        }
    }
}

private struct CategoryOverviewPressStyle: ButtonStyle {
    var palette: CategoryOverviewPalette
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(configuration.isPressed ? palette.press : Color.clear)
            .animation(
                reduceMotion ? nil : .easeOut(duration: CategoryOverviewMotion.press),
                value: configuration.isPressed
            )
    }
}

// category-overview-views-end

// home-category-card

/// Direction B category card. White title, `n/total`, a bar under the title, and a clipped stroke icon.
private struct HomeCategoryCard: View {
    var title: String
    var completed: Int
    var total: Int
    var familyName: String?
    var symbol: String
    var accessibilitySize: Bool

    @Environment(\.colorScheme) private var colorScheme

    private var family: HomeCardFill.Family {
        HomeCardFill.family(named: familyName)
    }

    private var titleSize: CGFloat {
        CGFloat(accessibilitySize ? HomeCardFill.Metrics.titleAccessibility : HomeCardFill.Metrics.titleRegular)
    }

    private var counterSize: CGFloat {
        CGFloat(accessibilitySize ? HomeCardFill.Metrics.counterAccessibility : HomeCardFill.Metrics.counterRegular)
    }

    private var barHeight: CGFloat {
        CGFloat(accessibilitySize ? HomeCardFill.Metrics.barHeightAccessibility : HomeCardFill.Metrics.barHeightRegular)
    }

    private var barBottom: CGFloat {
        CGFloat(accessibilitySize ? HomeCardFill.Metrics.barBottomAccessibility : HomeCardFill.Metrics.barBottomRegular)
    }

    private var minHeight: CGFloat {
        CGFloat(accessibilitySize ? HomeCardFill.Metrics.minimumHit : HomeCardFill.Metrics.regularMinHeight)
    }

    var body: some View {
        let stops = colorScheme == .dark ? HomeCardFill.darkStops(family) : HomeCardFill.lightStops(family)
        let track = colorScheme == .dark
            ? HomeCardFill.Metrics.trackDarkOpacity
            : HomeCardFill.Metrics.trackLightOpacity
        HStack(alignment: .top, spacing: 12) {
            HomeCardTitle(text: title, size: titleSize)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text(verbatim: HomeCardFill.counter(completed: completed, total: total))
                .font(.system(size: counterSize, weight: .semibold).monospacedDigit())
                .foregroundStyle(Color.white)
                .fixedSize(horizontal: true, vertical: true)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, HomeCardFill.Metrics.barInset)
        .padding(.top, 16)
        .padding(.bottom, barBottom + barHeight + 12)
        .frame(
            maxWidth: .infinity,
            minHeight: max(minHeight, HomeCardFill.Metrics.minimumHit),
            alignment: .topLeading
        )
        .overlay(alignment: .bottom) {
            HomeCardProgress(
                fraction: HomeCardFill.fraction(completed: completed, total: total),
                height: barHeight,
                trackOpacity: track
            )
            .padding(.horizontal, HomeCardFill.Metrics.barInset)
            .padding(.bottom, barBottom)
        }
        .background {
            HomeCardSurface(
                top: stops.top,
                bottom: stops.bottom,
                hueD: family.hueD,
                symbol: symbol,
                showsWatermark: !accessibilitySize,
                drawsShadow: false
            )
        }
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .shadow(
            color: colorScheme == .dark
                ? homeCardRGB(family.hueD).opacity(HomeCardFill.Metrics.glowOpacity)
                : Color.clear,
            radius: colorScheme == .dark ? HomeCardFill.Metrics.glowBlur : 0,
            x: 0,
            y: colorScheme == .dark ? HomeCardFill.Metrics.glowY : 0
        )
    }
}

/// Each English word is one unbreakable run. The line breaks only at a space.
private struct HomeCardTitle: View {
    var text: String
    var size: CGFloat

    private var words: [String] {
        text.split(separator: " ", omittingEmptySubsequences: true).map(String.init)
    }

    var body: some View {
        CategoryOverviewWordFlow(spacing: size * 0.28, lineSpacing: size * 0.15) {
            ForEach(Array(words.enumerated()), id: \.offset) { _, word in
                Text(verbatim: word)
                    .font(.system(size: size, weight: .semibold))
                    .foregroundStyle(Color.white)
                    .fixedSize(horizontal: true, vertical: true)
                    .accessibilityHidden(true)
            }
        }
        .accessibilityHidden(true)
    }
}

private struct HomeCardProgress: View {
    var fraction: Double
    var height: CGFloat
    var trackOpacity: Double

    var body: some View {
        GeometryReader { geo in
            let width = max(0, min(1, fraction)) * geo.size.width
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: HomeCardFill.Metrics.barRadius, style: .continuous)
                    .fill(Color.white.opacity(trackOpacity))
                if width > 0 {
                    RoundedRectangle(cornerRadius: HomeCardFill.Metrics.barRadius, style: .continuous)
                        .fill(Color.white)
                        .frame(width: width)
                }
            }
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }
}

private struct HomeCardSurface: View {
    var top: UInt32
    var bottom: UInt32
    var hueD: UInt32
    var symbol: String
    var showsWatermark: Bool
    var drawsShadow: Bool = true

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let dark = colorScheme == .dark
        let shape = RoundedRectangle(cornerRadius: HomeCardFill.Metrics.corner, style: .continuous)
        GeometryReader { geo in
            let line = HomeCardFill.gradientLine(
                degrees: HomeCardFill.gradientDegrees,
                width: geo.size.width,
                height: geo.size.height
            )
            shape
                .fill(
                    LinearGradient(
                        colors: [homeCardRGB(top), homeCardRGB(bottom)],
                        startPoint: UnitPoint(x: line.startX, y: line.startY),
                        endPoint: UnitPoint(x: line.endX, y: line.endY)
                    )
                )
                .overlay(alignment: .topTrailing) {
                    if showsWatermark {
                        HomeCardWatermark(
                            symbol: symbol,
                            color: dark
                                ? homeCardRGB(hueD).opacity(HomeCardFill.Metrics.watermarkDarkOpacity)
                                : Color.white.opacity(HomeCardFill.Metrics.watermarkLightOpacity)
                        )
                    }
                }
                .overlay(alignment: .top) {
                    if dark {
                        Rectangle()
                            .fill(Color.white.opacity(HomeCardFill.Metrics.highlightOpacity))
                            .frame(height: 1)
                    }
                }
                .overlay {
                    if dark {
                        shape.strokeBorder(
                            homeCardRGB(hueD).opacity(HomeCardFill.Metrics.hairlineOpacity),
                            lineWidth: 1
                        )
                    }
                }
                .compositingGroup()
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                .shadow(
                    color: dark && drawsShadow ? homeCardRGB(hueD).opacity(HomeCardFill.Metrics.glowOpacity) : Color.clear,
                    radius: dark && drawsShadow ? HomeCardFill.Metrics.glowBlur : 0,
                    x: 0,
                    y: dark && drawsShadow ? HomeCardFill.Metrics.glowY : 0
                )
        }
        .accessibilityHidden(true)
    }
}

private struct HomeCardWatermark: View {
    var symbol: String
    var color: Color

    var body: some View {
        let side = HomeCardFill.Metrics.watermarkSide
        let configuration = UIImage.SymbolConfiguration(pointSize: side, weight: .thin)
        if let image = UIImage(systemName: symbol, withConfiguration: configuration) {
            Image(uiImage: image)
                .renderingMode(.template)
                .foregroundStyle(color)
                .frame(width: side, height: side, alignment: .topTrailing)
                .offset(x: -HomeCardFill.Metrics.watermarkRight, y: -HomeCardFill.Metrics.watermarkTop)
                .accessibilityHidden(true)
        }
    }
}

private struct HomeCategoryCardButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .contentShape(RoundedRectangle(cornerRadius: HomeCardFill.Metrics.corner, style: .continuous))
            .opacity(configuration.isPressed ? 0.92 : 1)
    }
}

private func homeCardRGB(_ hex: UInt32) -> Color {
    Color(
        red: Double((hex >> 16) & 0xFF) / 255,
        green: Double((hex >> 8) & 0xFF) / 255,
        blue: Double(hex & 0xFF) / 255
    )
}

// home-category-card-end

#Preview {
    ContentView()
}

enum AppTab: Hashable {
    case home
    case learn
    case speak
    case practice
    case profile
}

/// Honest empty state. One decorative icon, the title, and the line. No buttons.
struct SpeakComingSoon: View {
    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "bubble.left.and.bubble.right")
                .font(.largeTitle)
                .foregroundStyle(Lapis.secondaryText)
                .accessibilityHidden(true)
            Text(verbatim: TabCopy.speak)
                .font(.title2.weight(.bold))
                .foregroundStyle(Lapis.primary)
                .accessibilityAddTraits(.isHeader)
            Text(verbatim: SpeakCopy.comingSoon)
                .font(.title3)
                .foregroundStyle(Lapis.secondaryText)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Lapis.background.ignoresSafeArea())
        .accessibilityIdentifier("speak-coming-soon")
    }
}

/// Appearance, audio speed, text size, dialect, and reset.
///
/// Choices are `@AppStorage`. Reset asks first and does not change those choices.
struct ProfileSettingsScreen: View {
    var onReset: () async -> Void

    @AppStorage(ProfileSettingsStore.appearanceKey) private var appearanceRaw = AppearanceChoice.system.rawValue
    @AppStorage(ProfileSettingsStore.audioSpeedKey) private var audioSpeedRaw = AudioSpeed.normal.rawValue
    @AppStorage(ProfileSettingsStore.textSizeOffsetKey) private var textSizeOffset = 0
    @State private var confirmingReset = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                Text(verbatim: TabCopy.profile)
                    .font(.title2.weight(.bold))
                    .foregroundStyle(Lapis.primary)
                    .accessibilityAddTraits(.isHeader)
                choiceSection(ProfileCopy.appearance, options: [
                    (AppearanceChoice.system.rawValue, ProfileCopy.system),
                    (AppearanceChoice.light.rawValue, ProfileCopy.light),
                    (AppearanceChoice.dark.rawValue, ProfileCopy.dark),
                ], selection: $appearanceRaw)
                VStack(alignment: .leading, spacing: 8) {
                    choiceSection(ProfileCopy.audioSpeed, options: [
                        (AudioSpeed.slower.rawValue, ProfileCopy.slower),
                        (AudioSpeed.normal.rawValue, ProfileCopy.normal),
                        (AudioSpeed.faster.rawValue, ProfileCopy.faster),
                    ], selection: $audioSpeedRaw)
                    Text(verbatim: ProfileCopy.audioNote)
                        .font(.footnote)
                        .foregroundStyle(Lapis.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                VStack(alignment: .leading, spacing: 8) {
                    choiceSection(ProfileCopy.textSize, options: [
                        (TextSizeOffset.minimum, ProfileCopy.smaller),
                        (0, ProfileCopy.standard),
                        (TextSizeOffset.maximum, ProfileCopy.larger),
                    ], selection: $textSizeOffset)
                    Text(verbatim: ProfileCopy.textSizeNote)
                        .font(.footnote)
                        .foregroundStyle(Lapis.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text(verbatim: ProfileCopy.dialect)
                        .font(.headline)
                        .foregroundStyle(Lapis.text)
                        .accessibilityAddTraits(.isHeader)
                    Text(verbatim: ProfileCopy.kabul)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(Lapis.text)
                    Text(verbatim: ProfileCopy.moreDialects)
                        .font(.footnote)
                        .foregroundStyle(Lapis.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Button {
                        confirmingReset = true
                    } label: {
                        Text(verbatim: ProgressResetCopy.button)
                            .font(.body.weight(.semibold))
                            .foregroundStyle(Lapis.destructive)
                            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("reset-progress")
                    .accessibilityLabel(Text(verbatim: ProgressResetCopy.button))
                    .accessibilityHint(Text(verbatim: ProgressResetCopy.helper))
                    Text(verbatim: ProgressResetCopy.helper)
                        .font(.footnote)
                        .foregroundStyle(Lapis.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Lapis.background.ignoresSafeArea())
        .accessibilityIdentifier("profile")
        .alert(ProgressResetCopy.title, isPresented: $confirmingReset) {
            Button(ProgressResetCopy.confirm, role: .destructive) {
                Task { await onReset() }
            }
            .accessibilityLabel(Text(verbatim: ProgressResetCopy.confirm))
            Button(ProgressResetCopy.cancel, role: .cancel) {}
            .accessibilityLabel(Text(verbatim: ProgressResetCopy.cancel))
        } message: {
            Text(verbatim: ProgressResetCopy.message)
        }
    }

    private func choiceSection(_ title: String, options: [(String, String)], selection: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(verbatim: title)
                .font(.headline)
                .foregroundStyle(Lapis.text)
                .accessibilityAddTraits(.isHeader)
            ForEach(options, id: \.0) { option in
                choiceButton(option.1, selected: selection.wrappedValue == option.0) {
                    selection.wrappedValue = option.0
                }
            }
        }
        .accessibilityElement(children: .contain)
    }

    private func choiceSection(_ title: String, options: [(Int, String)], selection: Binding<Int>) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(verbatim: title)
                .font(.headline)
                .foregroundStyle(Lapis.text)
                .accessibilityAddTraits(.isHeader)
            ForEach(options, id: \.0) { option in
                choiceButton(option.1, selected: selection.wrappedValue == option.0) {
                    selection.wrappedValue = option.0
                }
            }
        }
        .accessibilityElement(children: .contain)
    }

    private func choiceButton(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Text(verbatim: title)
                    .font(.body)
                    .foregroundStyle(Lapis.text)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if selected {
                    Image(systemName: "checkmark")
                        .font(.body.weight(.bold))
                        .foregroundStyle(Lapis.primary)
                        .accessibilityHidden(true)
                }
            }
            .frame(minHeight: 44)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: title))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

import PashtoCore
import SwiftUI
import UIKit

/// Save or Saved. At least 44 points, and VoiceOver reads the name and the state.
struct SavedToggleButton: View {
    var saved: Bool
    var accent: Color
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(verbatim: saved ? SavedCopy.saved : SavedCopy.save)
                .font(.body.weight(.semibold))
                .foregroundStyle(accent)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: saved ? SavedCopy.saved : SavedCopy.save))
        .accessibilityValue(Text(verbatim: saved ? SavedCopy.saved : SavedCopy.notSaved))
        .accessibilityIdentifier("saved-toggle")
    }
}

/// The Saved row at the top of Learn. It stays on screen when the count is zero.
struct SavedLearnRow: View {
    var bundle: ContentBundle?
    var countOverride: Int? = nil
    var onOpen: () -> Void

    @AppStorage(SavedItemStore.key) private var savedRaw = "[]"
    @Environment(\.colorScheme) private var colorScheme
    @ScaledMetric(relativeTo: .body) private var titleSize: CGFloat = 17
    @ScaledMetric(relativeTo: .subheadline) private var countSize: CGFloat = 15

    private var palette: CategoryOverviewPalette {
        CategoryOverviewPalette.resolve(colorScheme)
    }

    private var count: Int {
        if let countOverride { return countOverride }
        guard let bundle else { return 0 }
        return SavedLibrary.count(stored: SavedItemStore.decode(savedRaw), in: bundle)
    }

    var body: some View {
        Button(action: onOpen) {
            HStack(alignment: .center, spacing: 10) {
                Image(systemName: "bookmark")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(palette.accent)
                    .frame(width: 32, height: 32)
                    .background(palette.accent.opacity(0.16))
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    FittingWords(
                        text: SavedCopy.title,
                        size: titleSize,
                        weight: .medium,
                        color: palette.text,
                        alignment: .leading,
                        direction: .leftToRight,
                        joinLatinWords: true,
                        shrinksToFit: false
                    )
                    FittingWords(
                        text: SavedCopy.count(count),
                        size: countSize,
                        weight: .regular,
                        color: palette.secondary,
                        alignment: .leading,
                        direction: .leftToRight,
                        joinLatinWords: true,
                        shrinksToFit: false
                    )
                }
                Spacer(minLength: 8)
                Image(systemName: "chevron.forward")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(palette.secondary)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .background(palette.elevated)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "\(SavedCopy.title), \(SavedCopy.count(count))"))
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("saved-row")
    }
}

/// Saved words and phrases, grouped by category.
///
/// The set is item ids in UserDefaults. An id the content no longer has is
/// left stored and is not drawn. Blue is the accent. Category color is the icon.
struct SavedScreen: View {
    var bundle: ContentBundle?
    var previewIDs: Set<ItemID>? = nil
    var startsExpanded: ItemID? = nil
    var onBack: () -> Void
    var onBrowseLessons: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .subheadline) private var groupTitleSize: CGFloat = 15
    @State private var stored: Set<ItemID>
    @State private var filter: SavedFilter = .all
    @State private var expanded: ItemID?
    /// One player for the list. A second tap starts that clip again.
    @State private var clipPlayer = GreetingsClipPlayer()
    @AppStorage(ProfileSettingsStore.audioSpeedKey) private var audioSpeedRaw = AudioSpeed.normal.rawValue

    init(
        bundle: ContentBundle?,
        previewIDs: Set<ItemID>? = nil,
        startsExpanded: ItemID? = nil,
        onBack: @escaping () -> Void,
        onBrowseLessons: @escaping () -> Void
    ) {
        self.bundle = bundle
        self.previewIDs = previewIDs
        self.startsExpanded = startsExpanded
        self.onBack = onBack
        self.onBrowseLessons = onBrowseLessons
        let initial = previewIDs ?? ScreenshotAudioLaunch.savedIDs ?? SavedItemStore.load(from: .standard)
        _stored = State(initialValue: initial)
        _expanded = State(initialValue: startsExpanded)
    }

    private var playbackRate: Float { GreetingsPlaybackRate.rate(for: audioSpeedRaw) }

    /// The leading slot is a list choice. One visible clip keeps it, including on rows with none.
    private var showsPlayColumn: Bool {
        groups.contains { group in
            group.items.contains { clipURL(for: $0.id) != nil }
        }
    }

    private var palette: CategoryOverviewPalette {
        CategoryOverviewPalette.resolve(colorScheme)
    }

    private var groups: [SavedGroup] {
        guard let bundle else { return [] }
        return SavedLibrary.groups(stored: stored, in: bundle, filter: filter)
    }

    private var savedCount: Int {
        guard let bundle else { return 0 }
        return SavedLibrary.count(stored: stored, in: bundle)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
                .padding(.horizontal, 16)
                .padding(.top, 8)
            if savedCount == 0 {
                emptyState
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(alignment: .leading, spacing: 20) {
                            filters
                            ForEach(groups) { group in
                                groupBlock(group)
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.top, 16)
                        .padding(.bottom, 24)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .task(id: expanded) {
                        await pinExpandedRow(using: proxy)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(palette.background.ignoresSafeArea())
        .navigationBarBackButtonHidden(true)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .background(SavedNavigationBarSpace())
        .onAppear(perform: loadStored)
        .onDisappear {
            clipPlayer.stop()
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 2) {
            Button(action: onBack) {
                HStack(spacing: 4) {
                    Image(systemName: "chevron.backward")
                        .font(.body.weight(.semibold))
                        .accessibilityHidden(true)
                    Text(verbatim: SavedCopy.back)
                        .font(.body.weight(.semibold))
                        .fixedSize(horizontal: true, vertical: true)
                }
                .foregroundStyle(palette.accent)
                .frame(minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(verbatim: SavedCopy.back))
            .accessibilityIdentifier("saved-back")
            Text(verbatim: SavedCopy.title)
                .font(.title.weight(.semibold))
                .foregroundStyle(palette.text)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier(savedCount == 0 ? "saved-empty" : "saved-list")
            if savedCount > 0 {
                Text(verbatim: SavedCopy.count(savedCount))
                    .font(.subheadline)
                    .foregroundStyle(palette.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var filters: some View {
        ViewThatFits(in: .horizontal) {
            filterLine
            VStack(alignment: .leading, spacing: 8) {
                ForEach(SavedFilter.allCases) { kind in
                    filterChip(kind)
                }
            }
        }
    }

    private var filterLine: some View {
        HStack(spacing: 8) {
            ForEach(SavedFilter.allCases) { kind in
                filterChip(kind)
            }
        }
    }

    private func filterChip(_ kind: SavedFilter) -> some View {
        let selected = filter == kind
        return Button {
            filter = kind
        } label: {
            Text(verbatim: kind.title)
                .font(.body.weight(.semibold))
                .foregroundStyle(selected ? chipInk : palette.accent)
                .fixedSize(horizontal: true, vertical: true)
                .padding(.horizontal, 14)
                .frame(minHeight: 44)
                .background {
                    Capsule().fill(selected ? palette.accent : palette.elevated)
                }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: kind.title))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var chipInk: Color {
        colorScheme == .dark ? palette.background : .white
    }

    private func groupBlock(_ group: SavedGroup) -> some View {
        let icon = Lapis.MenuCard.resolve(family: group.colorFamily)
        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .center, spacing: 8) {
                Image(systemName: group.symbolName)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(icon.hue)
                    .frame(width: 28, height: 28)
                    .background(icon.fill)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .accessibilityHidden(true)
                FittingWords(
                    text: group.title,
                    size: groupTitleSize,
                    weight: .semibold,
                    color: palette.secondary,
                    alignment: .leading,
                    direction: .leftToRight,
                    joinLatinWords: true,
                    shrinksToFit: false
                )
                .accessibilityAddTraits(.isHeader)
            }
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(group.items.enumerated()), id: \.element.id) { index, entry in
                    if index > 0 {
                        Rectangle()
                            .fill(palette.divider)
                            .frame(height: 0.5)
                            .padding(.leading, 14)
                            .accessibilityHidden(true)
                    }
                    SavedWordRow(
                        entry: entry,
                        saved: stored.contains(entry.id),
                        expanded: expanded == entry.id,
                        accent: palette.accent,
                        detailHue: Lapis.MenuCard.resolve(family: group.colorFamily).hue,
                        showsPlayColumn: showsPlayColumn,
                        clipURL: clipURL(for: entry.id),
                        isPlaying: clipPlayer.isPlaying(clipURL(for: entry.id)),
                        onPlay: {
                            guard let url = clipURL(for: entry.id) else { return }
                            clipPlayer.play(url, rate: playbackRate)
                        },
                        onExpand: { toggleExpanded(entry.id) },
                        onToggle: { toggle(entry.id) }
                    )
                    .id(entry.id)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(palette.elevated)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Spacer(minLength: 0)
            Text(verbatim: SavedCopy.emptyTitle)
                .font(.title3.weight(.semibold))
                .foregroundStyle(palette.text)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Text(verbatim: SavedCopy.emptyDetail)
                .font(.body)
                .foregroundStyle(palette.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Button(action: onBrowseLessons) {
                Text(verbatim: SavedCopy.browse)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(chipInk)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(palette.accent, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .buttonStyle(.plain)
            .padding(.top, 8)
            .accessibilityIdentifier("saved-browse")
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func loadStored() {
        if previewIDs != nil || ScreenshotAudioLaunch.savedIDs != nil { return }
        stored = SavedItemStore.load(from: .standard)
    }

    private func clipURL(for id: ItemID) -> URL? {
        guard let directory = Bundle.main.resourceURL else { return nil }
        return GreetingsAudio.url(for: id, in: directory)
    }

    /// The open row's top, including the word and Play, stays at the top of the list.
    private func pinExpandedRow(using proxy: ScrollViewProxy) async {
        guard let id = expanded else { return }
        await Task.yield()
        pin(id, using: proxy)
        try? await Task.sleep(nanoseconds: 300_000_000)
        guard expanded == id else { return }
        pin(id, using: proxy)
    }

    private func pin(_ id: ItemID, using proxy: ScrollViewProxy) {
        let row = SavedScrollAnchor.button(id)
        if reduceMotion {
            proxy.scrollTo(row, anchor: .top)
        } else {
            withAnimation(.easeInOut(duration: 0.2)) {
                proxy.scrollTo(row, anchor: .top)
            }
        }
    }

    private func toggleExpanded(_ id: ItemID) {
        let change = {
            expanded = expanded == id ? nil : id
        }
        if reduceMotion {
            change()
        } else {
            withAnimation(.easeInOut(duration: 0.2)) {
                change()
            }
        }
    }

    private func toggle(_ id: ItemID) {
        if previewIDs == nil {
            if let next = SavedItemStore.toggleAndSave(id, defaults: .standard) {
                stored = next
            }
        } else {
            stored = SavedItemStore.toggle(id, in: stored)
        }
    }
}

/// English on the left, pronunciation on the right, Pashto smaller underneath.
private struct SavedWordRow: View {
    var entry: SavedEntry
    var saved: Bool
    var expanded: Bool
    var accent: Color
    var detailHue: Color
    var showsPlayColumn: Bool
    var clipURL: URL?
    var isPlaying: Bool
    var onPlay: () -> Void
    var onExpand: () -> Void
    var onToggle: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .body) private var englishSize: CGFloat = 16
    @ScaledMetric(relativeTo: .body) private var pronunciationSize: CGFloat = 19
    @ScaledMetric(relativeTo: .body) private var pashtoSize: CGFloat = 13
    @ScaledMetric(relativeTo: .body) private var pashtoLineSpacing: CGFloat = 8
    @ScaledMetric(relativeTo: .body) private var pashtoPadding: CGFloat = 4
    @ScaledMetric(relativeTo: .caption) private var detailLabelSize: CGFloat = 12.5

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var stacksRow: Bool { dynamicTypeSize >= .xxxLarge }

    var body: some View {
        let details = expanded ? WordDetailCopy.hideDetails : WordDetailCopy.showDetails
        return PlayColumnLimit(
            spacing: 8,
            textReserve: WordDetailView.textReserve(labelSize: detailLabelSize)
        ) { maxCircle in
            HStack(alignment: stacksRow ? .top : .center, spacing: 8) {
                if showsPlayColumn {
                    playSlot(maxCircle: maxCircle)
                }
                VStack(alignment: .leading, spacing: 0) {
                    // A short marker, not the open detail. scrollTo(.top) on a
                    // row taller than the list shows the bottom, which hides
                    // the word. This marker is the word line, so the top stays
                    // on screen at every text size, including the first row.
                    Color.clear
                        .frame(width: 1, height: 1)
                        .accessibilityHidden(true)
                        .id(SavedScrollAnchor.button(entry.id))
                    Group {
                        if stacksRow {
                            VStack(alignment: .leading, spacing: 4) {
                                english
                                pronunciation(.leading)
                                pashto(.leading)
                            }
                        } else {
                            LearnTextColumns(leadingFraction: 0.42) {
                                english
                                VStack(alignment: .trailing, spacing: 2) {
                                    pronunciation(.trailing)
                                    pashto(.trailing)
                                }
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                    .onTapGesture(perform: onExpand)
                    .accessibilityElement(children: .combine)
                    .accessibilityHint(Text(verbatim: details))
                    .accessibilityValue(Text(verbatim: expanded ? WordDetailCopy.expanded : WordDetailCopy.collapsed))
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction { onExpand() }
                    .accessibilityAction(named: Text(verbatim: details)) { onExpand() }
                    .accessibilityIdentifier(entry.id.rawValue)
                    if expanded {
                        WordDetailView(
                            note: entry.pronunciationNote,
                            usage: entry.usage,
                            hue: detailHue,
                            saved: saved,
                            saveAccent: accent,
                            onSave: onToggle
                        )
                        .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
                    }
                }
                .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(expanded ? detailHue.opacity(WordDetailView.openFillOpacity) : Color.clear)
        .background {
            RevealOnOpen(active: expanded, animated: !reduceMotion)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }

    /// The same Play control on every row. No clip draws it invisibly, so the
    /// words stay on the line of a row that can play. That empty control does not expand the row.
    private func playSlot(maxCircle: CGFloat?) -> some View {
        PronunciationPlayButton(isPlaying: isPlaying, tint: accent, maxCircle: maxCircle, action: onPlay)
            .opacity(clipURL == nil ? 0 : 1)
            .allowsHitTesting(clipURL != nil)
            .accessibilityHidden(clipURL == nil)
    }

    private var english: some View {
        FittingWords(
            text: entry.english,
            size: englishSize,
            weight: .medium,
            color: Lapis.text,
            alignment: .leading,
            direction: .leftToRight,
            joinLatinWords: true,
            shrinksToFit: false
        )
    }

    private func pronunciation(_ alignment: TextAlignment) -> some View {
        PronunciationText(
            stored: entry.pronunciation,
            points: pronunciationSize,
            color: accent,
            alignment: alignment,
            unstressedWeight: 500,
            shrinksToFit: false,
            breaksAtHyphens: stacksRow
        )
        .multilineTextAlignment(alignment)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: alignment == .trailing ? .trailing : .leading)
    }

    private func pashto(_ alignment: TextAlignment) -> some View {
        FittingWords(
            text: entry.pashto,
            size: pashtoSize,
            weight: .regular,
            color: Lapis.wordListPashto,
            alignment: alignment,
            direction: .rightToLeft,
            lineSpacing: pashtoLineSpacing,
            verticalPadding: pashtoPadding,
            joinLatinWords: false,
            shrinksToFit: false
        )
    }
}

enum SavedScreenshotMode {
    case list
    case empty
    case expanded
}

/// The Learn tab: Saved row, then the category list. Screenshot capture only.
struct LearnSavedRowScreenshot: View {
    private let course: SavedScreenshotCourse.LearnCourse?

    init() {
        UserDefaults.standard.set(
            SavedItemStore.encode(SavedScreenshotCourse.sampleIDs),
            forKey: SavedItemStore.key
        )
        course = SavedScreenshotCourse.learnCourse()
    }

    var body: some View {
        if let course {
            ContentView(lessons: course.lessons, menu: course.menu, content: course.bundle)
        } else {
            Text(verbatim: "Missing course")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .accessibilityIdentifier("saved-missing")
        }
    }
}

enum SavedScrollAnchor {
    static func button(_ id: ItemID) -> String {
        "saved-button-\(id.rawValue)"
    }
}

/// Saved list, the empty state, or one expanded row. Screenshot capture only.
struct SavedLibraryScreenshot: View {
    var mode: SavedScreenshotMode
    /// Overrides the row opened for `.expanded`. Nil keeps Hello.
    var expandedItem: ItemID? = nil

    private var bundle: ContentBundle? { SavedScreenshotCourse.bundle() }

    var body: some View {
        if bundle == nil {
            Text(verbatim: "Missing course")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .accessibilityIdentifier("saved-missing")
        } else {
            SavedScreen(
                bundle: bundle,
                previewIDs: mode == .empty ? [] : SavedScreenshotCourse.sampleIDs,
                startsExpanded: expandedItem ?? (mode == .expanded ? SavedScreenshotCourse.hello : nil),
                onBack: {},
                onBrowseLessons: {}
            )
        }
    }
}

enum SavedScreenshotCourse {
    static let sampleRaw = ["e-salam", "e-xoday-paman", "e-assalamu-alaykum", "e-mor", "e-tsa-q"]

    static var sampleIDs: Set<ItemID> {
        Set(sampleRaw.compactMap(ItemID.init(rawValue:)))
    }

    static var hello: ItemID? { ItemID(rawValue: "e-salam") }

    struct LearnCourse {
        var bundle: ContentBundle
        var menu: MainMenu
        var lessons: [ReleasedLesson]
    }

    static func bundle() -> ContentBundle? {
        guard
            let content = bundled("content"),
            let releaseUnits = bundled("release-units"),
            case .ready(let course) = BundledCourseLoader.load(content: content, releaseUnits: releaseUnits)
        else {
            return nil
        }
        return PlayableCourse.hidingScript(course.bundle)
    }

    /// The same course the Learn tab draws, so the Saved-row shot includes its categories.
    static func learnCourse() -> LearnCourse? {
        guard
            let content = bundled("content"),
            let releaseUnits = bundled("release-units"),
            case .ready(let course) = BundledCourseLoader.load(content: content, releaseUnits: releaseUnits)
        else {
            return nil
        }
        let playable = PlayableCourse.hidingScript(ReleasedCatalog.showing(course.bundle))
        let lessons = RootLessonSession.lessons(in: playable, releasedUnitIDs: course.releasedUnitIDs)
        guard !lessons.isEmpty else { return nil }
        let menu = MainMenu.make(
            in: playable,
            releasedUnitIDs: course.releasedUnitIDs,
            finishedLessonIDs: [],
            listedLessons: lessons
        )
        guard !menu.categories.isEmpty else { return nil }
        return LearnCourse(bundle: playable, menu: menu, lessons: lessons)
    }

    private static func bundled(_ resource: String) -> Data? {
        guard let url = Bundle.main.url(forResource: resource, withExtension: "json") else { return nil }
        return try? Data(contentsOf: url)
    }
}

/// The navigation bar stays present so the edge swipe can pop Saved.
/// Its height is removed from the safe area, and it does not take taps,
/// so only ‹ Learn shows in that space.
private struct SavedNavigationBarSpace: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> Controller {
        let controller = Controller()
        controller.view.backgroundColor = .clear
        controller.view.isUserInteractionEnabled = false
        return controller
    }

    func updateUIViewController(_ controller: Controller, context: Context) {
        controller.collapseBarSpace()
    }

    final class Controller: UIViewController {
        private weak var adjusted: UIViewController?

        override func viewDidLayoutSubviews() {
            super.viewDidLayoutSubviews()
            collapseBarSpace()
        }

        override func viewWillDisappear(_ animated: Bool) {
            super.viewWillDisappear(animated)
            navigationController?.navigationBar.isUserInteractionEnabled = true
            adjusted?.additionalSafeAreaInsets.top = 0
            adjusted = nil
        }

        func collapseBarSpace() {
            guard let nav = navigationController, let host = nav.topViewController else { return }
            guard let windowTop = host.view.window?.safeAreaInsets.top else { return }
            nav.navigationBar.isUserInteractionEnabled = false
            let extra = nav.navigationBar.frame.maxY - windowTop
            let correction = extra > 0.5 ? -extra : 0
            guard abs(host.additionalSafeAreaInsets.top - correction) > 0.5 else { return }
            host.additionalSafeAreaInsets.top = correction
            adjusted = host
        }
    }
}

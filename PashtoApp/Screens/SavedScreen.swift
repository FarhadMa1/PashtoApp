import PashtoCore
import SwiftUI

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
    @ScaledMetric(relativeTo: .subheadline) private var groupTitleSize: CGFloat = 15
    @State private var stored: Set<ItemID>
    @State private var filter: SavedFilter = .all
    @State private var expanded: ItemID?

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
        let initial = previewIDs ?? SavedItemStore.load(from: .standard)
        _stored = State(initialValue: initial)
        _expanded = State(initialValue: startsExpanded)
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
                    .onAppear {
                        guard let startsExpanded else { return }
                        DispatchQueue.main.async {
                            proxy.scrollTo(startsExpanded, anchor: .bottom)
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(palette.background.ignoresSafeArea())
        .accessibilityIdentifier(savedCount == 0 ? "saved-empty" : "saved-list")
        .onAppear(perform: loadStored)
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
        .accessibilityIdentifier("saved-filter")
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
            VStack(spacing: 0) {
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
                        onExpand: { toggleExpanded(entry.id) },
                        onToggle: { toggle(entry.id) }
                    )
                    .id(entry.id)
                }
            }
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
        guard previewIDs == nil else { return }
        stored = SavedItemStore.load(from: .standard)
    }

    private func toggleExpanded(_ id: ItemID) {
        expanded = expanded == id ? nil : id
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
    var onExpand: () -> Void
    var onToggle: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .body) private var englishSize: CGFloat = 16
    @ScaledMetric(relativeTo: .body) private var pronunciationSize: CGFloat = 19
    @ScaledMetric(relativeTo: .body) private var pashtoSize: CGFloat = 13
    @ScaledMetric(relativeTo: .body) private var pashtoLineSpacing: CGFloat = 8
    @ScaledMetric(relativeTo: .body) private var pashtoPadding: CGFloat = 4

    private var stacksRow: Bool { dynamicTypeSize >= .xxxLarge }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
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
            .accessibilityHint(Text(verbatim: saved ? SavedCopy.saved : SavedCopy.notSaved))
            .accessibilityAction(named: Text(verbatim: "Show save"), onExpand)
            if expanded {
                SavedToggleButton(saved: saved, accent: accent, action: onToggle)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .accessibilityIdentifier(entry.id.rawValue)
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

/// Learn's title and the Saved row, with a count. Screenshot capture only.
struct LearnSavedRowScreenshot: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = CategoryOverviewPalette.resolve(colorScheme)
        let bundle = SavedScreenshotCourse.bundle()
        let count = bundle.map { SavedLibrary.count(stored: SavedScreenshotCourse.sampleIDs, in: $0) } ?? 0
        VStack(alignment: .leading, spacing: 0) {
            Text(verbatim: "Learn")
                .font(.title2.weight(.bold))
                .foregroundStyle(palette.accent)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .padding(.bottom, 16)
                .frame(maxWidth: .infinity, alignment: .leading)
            if bundle == nil {
                Text(verbatim: "Missing course")
                    .accessibilityIdentifier("saved-missing")
            } else {
                SavedLearnRow(bundle: bundle, countOverride: count, onOpen: {})
                    .padding(.horizontal, 16)
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(palette.background.ignoresSafeArea())
    }
}

/// Saved list, the empty state, or one expanded row. Screenshot capture only.
struct SavedLibraryScreenshot: View {
    var mode: SavedScreenshotMode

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
                startsExpanded: mode == .expanded ? SavedScreenshotCourse.hello : nil,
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

    private static func bundled(_ resource: String) -> Data? {
        guard let url = Bundle.main.url(forResource: resource, withExtension: "json") else { return nil }
        return try? Data(contentsOf: url)
    }
}

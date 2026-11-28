import Foundation

/// Direction B fill for a Home category card.
///
/// Light and dark stops come from the approved family palette.
/// Light top is `hueL` mixed 10 percent toward white, except saffron, whose
/// approved light top is `#8F6119`. Light bottom is `hueL` for every family,
/// including saffron `#8A5A12`. Dark top is `fillD` mixed 28 percent toward
/// `hueL`. Dark bottom is `fillD` mixed 18 percent toward black. `hueD` is the
/// watermark and the dark glow. It is too light to sit behind white text, so
/// it is never a fill stop. Title and counter are solid white.
public enum HomeCardFill {
    public struct Family: Equatable, Sendable {
        public var name: String
        /// Light hue. Light bottom of the card.
        public var hueL: UInt32
        /// Dark hue. Watermark and glow only.
        public var hueD: UInt32
        /// Dark fill. The dark stops are mixed from this.
        public var fillD: UInt32

        public init(name: String, hueL: UInt32, hueD: UInt32, fillD: UInt32) {
            self.name = name
            self.hueL = hueL
            self.hueD = hueD
            self.fillD = fillD
        }
    }

    public struct Stops: Equatable, Sendable {
        public var top: UInt32
        public var bottom: UInt32

        public init(top: UInt32, bottom: UInt32) {
            self.top = top
            self.bottom = bottom
        }
    }

    /// Endpoints of a CSS linear gradient, in unit space. Y grows downward.
    public struct GradientLine: Equatable, Sendable {
        public var startX: Double
        public var startY: Double
        public var endX: Double
        public var endY: Double

        public init(startX: Double, startY: Double, endX: Double, endY: Double) {
            self.startX = startX
            self.startY = startY
            self.endX = endX
            self.endY = endY
        }
    }

    /// Point sizes and insets from the approved card. Accessibility size uses the XL set.
    public enum Metrics {
        public static let corner: Double = 20
        public static let minimumHit: Double = 44
        public static let regularMinHeight: Double = 72
        public static let titleRegular: Double = 17
        public static let titleAccessibility: Double = 34
        public static let counterRegular: Double = 13
        public static let counterAccessibility: Double = 18
        public static let watermarkSide: Double = 104
        public static let watermarkRight: Double = 50
        public static let watermarkTop: Double = 18
        public static let watermarkLightOpacity: Double = 0.14
        public static let watermarkDarkOpacity: Double = 0.18
        public static let barHeightRegular: Double = 4
        public static let barHeightAccessibility: Double = 5
        public static let barInset: Double = 16
        public static let barBottomRegular: Double = 11
        public static let barBottomAccessibility: Double = 14
        public static let barRadius: Double = 2
        public static let trackLightOpacity: Double = 0.45
        public static let trackDarkOpacity: Double = 0.40
        public static let highlightOpacity: Double = 0.16
        public static let glowOpacity: Double = 0.22
        public static let glowY: Double = 8
        public static let glowBlur: Double = 28
        public static let hairlineOpacity: Double = 0.18
        /// How far solid white title and counter text must clear each fill stop.
        public static let textContrast: Double = 4.5
    }

    /// CSS angle. 0 is up and angles move clockwise, so 165 points down and slightly right.
    public static let gradientDegrees: Double = 165

    public static let families: [Family] = [
        Family(name: "lapis", hueL: 0x1E3A8A, hueD: 0x93B4F5, fillD: 0x1B2A4A),
        Family(name: "saffron", hueL: 0x8A5A12, hueD: 0xF2B85B, fillD: 0x3A2A12),
        Family(name: "teal", hueL: 0x0F5E55, hueD: 0x5EEAD4, fillD: 0x12352F),
        Family(name: "rose", hueL: 0x8E2F45, hueD: 0xFDA4AF, fillD: 0x3A1A24),
        Family(name: "olive", hueL: 0x3F5F1E, hueD: 0xBEF264, fillD: 0x1F3315),
        Family(name: "violet", hueL: 0x5B2E91, hueD: 0xC4B5FD, fillD: 0x2A1E42),
        Family(name: "sky", hueL: 0x0B5674, hueD: 0x7DD3FC, fillD: 0x0F2A3A),
        Family(name: "orange", hueL: 0x9A3A10, hueD: 0xFDBA74, fillD: 0x3A1F12),
        Family(name: "slate", hueL: 0x2E4560, hueD: 0xBCCDE3, fillD: 0x1A2433),
        Family(name: "magenta", hueL: 0x86198F, hueD: 0xF0ABFC, fillD: 0x36173A),
        Family(name: "jade", hueL: 0x1C6440, hueD: 0x86EFAC, fillD: 0x12301F),
        Family(name: "cocoa", hueL: 0x6B4A2E, hueD: 0xE3C4A8, fillD: 0x2E221A),
    ]

    /// Unknown names use lapis, the same fallback as the menu palette.
    public static func family(named name: String?) -> Family {
        if let name, let match = families.first(where: { $0.name == name }) {
            return match
        }
        return families[0]
    }

    /// Saffron's mixed top `#966A2A` is the one light stop the designer replaced.
    /// The approved top is `#8F6119`. The bottom stays `hueL`.
    public static let saffronLightTop: UInt32 = 0x8F6119

    public static func lightStops(_ family: Family) -> Stops {
        let mixed = mix(base: family.hueL, toward: 0xFFFFFF, amount: 0.10)
        let top = family.name == "saffron" ? saffronLightTop : mixed
        return Stops(top: top, bottom: family.hueL)
    }

    public static func darkStops(_ family: Family) -> Stops {
        Stops(
            top: mix(base: family.fillD, toward: family.hueL, amount: 0.28),
            bottom: mix(base: family.fillD, toward: 0x000000, amount: 0.18)
        )
    }

    /// `amount` is the weight of `toward`. 0 keeps `base`. Rounding is half to even.
    public static func mix(base: UInt32, toward: UInt32, amount: Double) -> UInt32 {
        func channel(_ base: UInt32, _ toward: UInt32) -> UInt32 {
            let mixed = Double(base) * (1 - amount) + Double(toward) * amount
            let rounded = mixed.rounded(.toNearestOrEven)
            return UInt32(min(255, max(0, Int(rounded))))
        }
        let red = channel((base >> 16) & 0xFF, (toward >> 16) & 0xFF)
        let green = channel((base >> 8) & 0xFF, (toward >> 8) & 0xFF)
        let blue = channel(base & 0xFF, toward & 0xFF)
        return (red << 16) | (green << 8) | blue
    }

    /// Straight alpha of `foreground` over `background`.
    public static func composite(foreground: UInt32, over background: UInt32, opacity: Double) -> UInt32 {
        mix(base: background, toward: foreground, amount: opacity)
    }

    public static func counts(completed: Int, total: Int) -> (done: Int, total: Int) {
        (max(0, completed), max(0, total))
    }

    /// Width of the bar fill. Empty and a zero total stay at 0. A full card stays at 1.
    public static func fraction(completed: Int, total: Int) -> Double {
        let pair = counts(completed: completed, total: total)
        guard pair.total > 0 else { return 0 }
        return min(1, Double(pair.done) / Double(pair.total))
    }

    /// The visible counter, for example `0/6`.
    public static func counter(completed: Int, total: Int) -> String {
        let pair = counts(completed: completed, total: total)
        return "\(pair.done)/\(pair.total)"
    }

    /// One VoiceOver label for the whole card.
    public static func speech(title: String, completed: Int, total: Int) -> String {
        let pair = counts(completed: completed, total: total)
        return "\(title), \(pair.done) of \(pair.total) quizzes completed"
    }

    /// CSS gradient line through the center of a box. 0 degrees points up.
    public static func gradientLine(degrees: Double, width: Double, height: Double) -> GradientLine {
        let boxWidth = max(width, 1)
        let boxHeight = max(height, 1)
        let radians = degrees * Double.pi / 180
        let dx = sin(radians)
        let dy = -cos(radians)
        let halfWidth = boxWidth / 2
        let halfHeight = boxHeight / 2
        let tx = abs(dx) < 0.000_001 ? Double.greatestFiniteMagnitude : halfWidth / abs(dx)
        let ty = abs(dy) < 0.000_001 ? Double.greatestFiniteMagnitude : halfHeight / abs(dy)
        let distance = min(tx, ty)
        return GradientLine(
            startX: (halfWidth - dx * distance) / boxWidth,
            startY: (halfHeight - dy * distance) / boxHeight,
            endX: (halfWidth + dx * distance) / boxWidth,
            endY: (halfHeight + dy * distance) / boxHeight
        )
    }
}

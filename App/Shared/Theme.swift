import SwiftUI

/// The app's colors, all from one the player picks in Settings → Appearance (the icon's deep blue
/// unless they pick another). The icon's gradient runs light cyan, middle blue, deep blue; a picked
/// color takes the deep stop, and the other two follow from it the way the icon's do: the hue turns
/// as far, the saturation falls by the same ratio, and the brightness climbs the same share of the
/// way to full. Light mode's accent is the deep color, dark mode's the middle one (as `AccentColor`
/// was), made readable: digits and highlights are drawn in it on the board (white, or black in dark
/// mode), so an accent with less than `minimumContrast` against that is mixed toward black (or
/// white) until it has that much. Picks that already read well are left as they are.
struct Theme: Equatable {
    /// The `@AppStorage` key: the picked color as `RRGGBB`, empty for the icon's blue.
    static let key = "themeColor"

    let light: Color
    let middle: Color
    let deep: Color
    /// What `Color.accentColor` was: the tint of everything the player can act on.
    let accent: Color

    static let standard = Theme(hex: "", dark: false)

    /// WCAG's contrast for body text (AA), and about what the icon's own deep blue has on white.
    static let minimumContrast = 4.5

    init(hex: String, dark: Bool) {
        let base = HSB(Self.rgb(hex: hex) ?? Self.iconDeep)
        let middleStop = base.toward(Self.middleStep)
        deep = base.color
        middle = middleStop.color
        light = base.toward(Self.lightStep).color
        accent = Self.color(Self.readable((dark ? middleStop : base).rgb, on: dark ? (0, 0, 0) : (1, 1, 1)))
    }

    // MARK: Contrast

    /// `color`, mixed toward black on a light surface or white on a dark one just far enough to have
    /// `minimumContrast` against it.
    static func readable(_ color: RGB, on surface: RGB) -> RGB {
        guard contrast(color, surface) < minimumContrast else { return color }
        let target: RGB = luminance(surface) > 0.5 ? (0, 0, 0) : (1, 1, 1)
        func mix(_ t: Double) -> RGB {
            (color.r + (target.r - color.r) * t, color.g + (target.g - color.g) * t, color.b + (target.b - color.b) * t)
        }
        var lo = 0.0, hi = 1.0
        for _ in 0..<20 {
            let t = (lo + hi) / 2
            if contrast(mix(t), surface) < minimumContrast { lo = t } else { hi = t }
        }
        return mix(hi)
    }

    /// WCAG's contrast ratio, 1 to 21.
    static func contrast(_ a: RGB, _ b: RGB) -> Double {
        let la = luminance(a), lb = luminance(b)
        return (max(la, lb) + 0.05) / (min(la, lb) + 0.05)
    }

    /// WCAG's relative luminance of an sRGB color.
    static func luminance(_ c: RGB) -> Double {
        func linear(_ v: Double) -> Double { v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4) }
        return 0.2126 * linear(c.r) + 0.7152 * linear(c.g) + 0.0722 * linear(c.b)
    }

    private static func color(_ c: RGB) -> Color { Color(.sRGB, red: c.r, green: c.g, blue: c.b) }

    // MARK: The icon's gradient (App/AppIcon.icon): top, middle and bottom

    private static let iconLight: RGB = (99 / 255, 233 / 255, 255 / 255)
    private static let iconMiddle: RGB = (50 / 255, 179 / 255, 212 / 255)
    private static let iconDeep: RGB = (0 / 255, 124 / 255, 169 / 255)

    private static let middleStep = HSB(iconDeep).step(to: HSB(iconMiddle))
    private static let lightStep = HSB(iconDeep).step(to: HSB(iconLight))

    // MARK: Hex

    typealias RGB = (r: Double, g: Double, b: Double)

    static func rgb(hex: String) -> RGB? {
        guard hex.count == 6, let n = UInt32(hex, radix: 16) else { return nil }
        return (Double(n >> 16 & 0xFF) / 255, Double(n >> 8 & 0xFF) / 255, Double(n & 0xFF) / 255)
    }

    /// A color as `RRGGBB` (sRGB, clamped).
    static func hex(_ color: Color) -> String {
        let c = color.resolve(in: EnvironmentValues())
        func byte(_ v: Float) -> Int { Int((min(max(Double(v), 0), 1) * 255).rounded()) }
        return String(format: "%02X%02X%02X", byte(c.red), byte(c.green), byte(c.blue))
    }

    static func color(hex: String) -> Color {
        color(rgb(hex: hex) ?? iconDeep)
    }

    // MARK: Hue, saturation, brightness

    /// How one stop of the icon's gradient differs from the deep one.
    struct Step { let hue, saturation, brightness: Double }

    private struct HSB {
        var h, s, v: Double   // h in turns (0..<1)

        init(_ c: RGB) {
            let hi = max(c.r, c.g, c.b), lo = min(c.r, c.g, c.b), d = hi - lo
            v = hi
            s = hi > 0 ? d / hi : 0
            if d == 0 { h = 0 }
            else if hi == c.r { h = ((c.g - c.b) / d).truncatingRemainder(dividingBy: 6) / 6 }
            else if hi == c.g { h = ((c.b - c.r) / d + 2) / 6 }
            else { h = ((c.r - c.g) / d + 4) / 6 }
            if h < 0 { h += 1 }
        }

        func step(to other: HSB) -> Step {
            Step(hue: other.h - h,
                 saturation: s > 0 ? other.s / s : 1,
                 brightness: v < 1 ? (other.v - v) / (1 - v) : 0)
        }

        func toward(_ step: Step) -> HSB {
            var out = self
            out.h = (h + step.hue).truncatingRemainder(dividingBy: 1)
            if out.h < 0 { out.h += 1 }
            out.s = min(max(s * step.saturation, 0), 1)
            out.v = min(max(v + (1 - v) * step.brightness, 0), 1)
            return out
        }

        var color: Color { Theme.color(rgb) }

        var rgb: RGB {
            let i = Int(h * 6) % 6, f = h * 6 - Double(Int(h * 6))
            let p = v * (1 - s), q = v * (1 - s * f), t = v * (1 - s * (1 - f))
            switch i {
            case 0: return (v, t, p)
            case 1: return (q, v, p)
            case 2: return (p, v, t)
            case 3: return (p, q, v)
            case 4: return (t, p, v)
            default: return (v, p, q)
            }
        }
    }
}

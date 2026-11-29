// Theme.swift
// Style guide tokens for Argument Tracker (Technical Requirement 2: "Hello styles").
// AI attribution: written with Claude Code (Anthropic), reviewed by the Argument Tracker team.

import SwiftUI
import CoreText

/// Color tokens. The four required style-guide colors come first; the rest are the
/// warm "paper" surfaces carried over from our Figma Make hi-fi prototype.
enum Brand {
    // Required style-guide colors
    static let affirmative = Color(hex: 0x2563EB)   // Side 1 (Pro / Aff / Gov)
    static let negative = Color(hex: 0xDC2626)      // Side 2 (Con / Neg / Opp)
    static let dropped = Color(hex: 0xF59E0B)       // Dropped-argument alert
    static let ink = Color(hex: 0x1F2937)           // Neutral text

    // Surfaces from the hi-fi prototype
    static let muted = Color(hex: 0x66706A)
    static let faint = Color(hex: 0x9A9E97)
    static let line = Color(hex: 0xDDDCD4)
    static let paper = Color(hex: 0xF7F6F1)
    static let canvas = Color(hex: 0xF1EFE8)
    static let surface = Color.white
    static let chip = Color(hex: 0xF2F1EC)
    static let accent = Color(hex: 0x176B87)
    static let accentPale = Color(hex: 0xE6F1F4)
    static let charcoal = Color(hex: 0x20231F)
    static let success = Color(hex: 0x15803D)

    static func side(_ side: Side?) -> Color {
        switch side {
        case .one: return affirmative
        case .two: return negative
        case nil: return muted
        }
    }

    static func sideTint(_ side: Side?) -> Color {
        switch side {
        case .one: return Color(hex: 0xEFF4FF)
        case .two: return Color(hex: 0xFEF1F1)
        case nil: return chip
        }
    }
}

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        let r = Double((hex >> 16) & 0xFF) / 255
        let g = Double((hex >> 8) & 0xFF) / 255
        let b = Double(hex & 0xFF) / 255
        self.init(.sRGB, red: r, green: g, blue: b, opacity: opacity)
    }
}

enum InterWeight: String, CaseIterable, Identifiable {
    case regular, semibold, bold
    var id: String { rawValue }

    var postScriptName: String {
        switch self {
        case .regular: return "Inter-Regular"
        case .semibold: return "Inter-SemiBold"
        case .bold: return "Inter-Bold"
        }
    }

    var label: String {
        switch self {
        case .regular: return "Regular"
        case .semibold: return "Semibold"
        case .bold: return "Bold"
        }
    }
}

extension Font {
    /// Inter at a given size and weight. Scales with Dynamic Type relative to `.body`.
    static func inter(_ size: CGFloat, _ weight: InterWeight = .regular) -> Font {
        .custom(weight.postScriptName, size: size, relativeTo: .body)
    }

    /// Serif display face used for page titles (matches the Georgia headings in the Figma prototype).
    static func display(_ size: CGFloat) -> Font {
        .system(size: size, weight: .semibold, design: .serif)
    }
}

/// Registers the bundled Inter font files at launch so we do not depend on Info.plist `UIAppFonts`.
enum FontRegistry {
    static func registerAll() {
        for weight in InterWeight.allCases {
            let name = weight.postScriptName
            let url = Bundle.main.url(forResource: name, withExtension: "otf")
                ?? Bundle.main.url(forResource: name, withExtension: "otf", subdirectory: "Fonts")
                ?? Bundle.main.url(forResource: name, withExtension: "otf", subdirectory: "Resources/Fonts")
            guard let url else {
                print("[FontRegistry] Missing font file \(name).otf")
                continue
            }
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
    }

    static func isInterAvailable(_ weight: InterWeight) -> Bool {
        UIFont(name: weight.postScriptName, size: 12) != nil
    }
}

/// Core icon set from the style guide (Lucide icons, ISC license), stored as vector PDFs.
enum BrandIcon: String, CaseIterable, Identifiable {
    case gitBranch = "icon-git-branch"
    case alertTriangle = "icon-triangle-alert"
    case gavel = "icon-gavel"
    case timer = "icon-timer"
    case flag = "icon-flag"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .gitBranch: return "GitBranch"
        case .alertTriangle: return "AlertTriangle"
        case .gavel: return "Gavel"
        case .timer: return "Timer"
        case .flag: return "Flag"
        }
    }

    var meaning: String {
        switch self {
        case .gitBranch: return "Link / thread"
        case .alertTriangle: return "Dropped argument"
        case .gavel: return "Decision & ballot"
        case .timer: return "Speech & prep timers"
        case .flag: return "Flag for later"
        }
    }
}

struct BrandIconView: View {
    let icon: BrandIcon
    var size: CGFloat = 16
    var body: some View {
        Image(icon.rawValue)
            .renderingMode(.template)
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
            .accessibilityLabel(icon.label)
    }
}

// MARK: - Reusable styles

struct PrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.inter(14, .semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .background(RoundedRectangle(cornerRadius: 10).fill(Brand.charcoal.opacity(configuration.isPressed ? 0.8 : 1)))
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.inter(14, .semibold))
            .foregroundStyle(Brand.ink)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(RoundedRectangle(cornerRadius: 10).fill(configuration.isPressed ? Brand.line : Brand.chip))
    }
}

struct IconButtonStyle: ButtonStyle {
    var active = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(active ? .white : Brand.ink)
            .frame(width: 36, height: 36)
            .background(RoundedRectangle(cornerRadius: 9).fill(active ? Brand.charcoal : (configuration.isPressed ? Brand.line : Brand.chip)))
            .contentShape(Rectangle())
    }
}

struct SectionLabel: View {
    let text: String
    var body: some View {
        Text(text.uppercased())
            .font(.inter(10, .bold))
            .tracking(1.6)
            .foregroundStyle(Brand.faint)
    }
}

struct Panel<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        content
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 20).fill(Brand.surface))
            .overlay(RoundedRectangle(cornerRadius: 20).stroke(Brand.line))
    }
}

struct TagChip: View {
    let text: String
    var color: Color = Brand.ink
    var filled = false
    var body: some View {
        Text(text)
            .font(.inter(10, .bold))
            .foregroundStyle(filled ? .white : color)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(Capsule().fill(filled ? color : color.opacity(0.1)))
    }
}

/// A simple wrapping layout for chips.
struct WrapLayout: Layout {
    var spacing: CGFloat = 6
    var lineSpacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, lineHeight: CGFloat = 0, widest: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > 0 && x + size.width > maxWidth {
                x = 0
                y += lineHeight + lineSpacing
                lineHeight = 0
            }
            x += size.width + spacing
            widest = max(widest, x - spacing)
            lineHeight = max(lineHeight, size.height)
        }
        return CGSize(width: proposal.width ?? widest, height: y + lineHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, lineHeight: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > bounds.minX && x + size.width > bounds.maxX {
                x = bounds.minX
                y += lineHeight + lineSpacing
                lineHeight = 0
            }
            view.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            lineHeight = max(lineHeight, size.height)
        }
    }
}

extension Int {
    /// Formats seconds as m:ss (negative values show overtime as +m:ss).
    var clockString: String {
        let value = abs(self)
        let text = String(format: "%d:%02d", value / 60, value % 60)
        return self < 0 ? "+\(text)" : text
    }
}

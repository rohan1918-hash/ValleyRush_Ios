import SwiftUI
import UIKit

enum AppAppearance: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var label: String {
        switch self {
        case .system: "System"
        case .light: "Light"
        case .dark: "Dark"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}

/// Valley Rush brand tokens + White, Obsidian & Saffron Gold Liquid Glass styling.
enum Brand {
    // Burnished Saffron Gold & Bronze accents over neutral White + Obsidian surfaces.
    static let violet       = Color.adaptive(light: 0xB56E15, dark: 0xF0B95A)
    static let violetDeep   = Color.adaptive(light: 0x8E530B, dark: 0xF7D388)
    static let violetDarker = Color.adaptive(light: 0x161920, dark: 0xFFF4DF)
    static let violetBright = Color.adaptive(light: 0xCE8422, dark: 0xE2A544)
    static let lilac        = Color.adaptive(light: 0xC6B79E, dark: 0x6E6454)
    static let lavender     = Color.adaptive(light: 0xF0EFEA, dark: 0x1C1E25)
    static let lavenderTile = Color.adaptive(light: 0xE9E7E0, dark: 0x23262F)
    static let lavenderLine = Color.adaptive(light: 0xDCDAD2, dark: 0x2E323D)

    // Primary CTAs: Deep Obsidian in Light mode, rich Burnished Saffron Gold in Dark mode.
    static let action       = Color.adaptive(light: 0x151821, dark: 0xC27317)
    static let actionDeep   = Color.adaptive(light: 0x0C0E14, dark: 0x99540B)
    static let actionAccent = Color.adaptive(light: 0xC87A19, dark: 0xF2BC5E)

    // Neutral Gallery White & Deep Obsidian surfaces
    static let ink     = Color.adaptive(light: 0x111317, dark: 0xF5F5F7)
    static let inkSoft = Color.adaptive(light: 0x3D414A, dark: 0xC9CDD6)
    static let muted   = Color.adaptive(light: 0x6D727E, dark: 0x949AA8)
    static let faint   = Color.adaptive(light: 0x9CA1AD, dark: 0x686E7C)
    static let line    = Color.adaptive(light: 0xE5E4DE, dark: 0x292C35)
    static let page    = Color.adaptive(light: 0xF5F5F2, dark: 0x0C0D10)
    static let card    = Color.adaptive(light: 0xFFFFFF, dark: 0x17191F)
    static let surface = Color.adaptive(light: 0xFAF9F6, dark: 0x111318)

    // Semantic
    static let success   = Color.adaptive(light: 0x15803D, dark: 0x4ADE80)
    static let successBg = Color.adaptive(light: 0xE8F7EE, dark: 0x122D1D)
    static let warning   = Color.adaptive(light: 0xB45309, dark: 0xFBBF24)
    static let warningBg = Color.adaptive(light: 0xFFF4E5, dark: 0x33220D)
    static let danger    = Color.adaptive(light: 0xDC2626, dark: 0xF87171)
    static let dangerBg  = Color.adaptive(light: 0xFDECEC, dark: 0x351517)
    static let info      = Color.adaptive(light: 0x2563EB, dark: 0x60A5FA)
    static let infoBg    = Color.adaptive(light: 0xEAF1FE, dark: 0x12223C)
    static let deal      = Color.adaptive(light: 0xD9264E, dark: 0xFB7185)

    static let radius: CGFloat   = 16
    static let radiusLg: CGFloat = 20

    static let heroGradient = LinearGradient(
        colors: [Color(hex: 0x0D0F14), Color(hex: 0x171A22), Color(hex: 0x2B2113)],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let buttonGradient = LinearGradient(
        colors: [actionDeep, action],
        startPoint: .leading,
        endPoint: .trailing
    )

    static func font(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        let name: String = switch weight {
        case .medium: "Poppins-Medium"
        case .semibold: "Poppins-SemiBold"
        case .bold: "Poppins-Bold"
        case .heavy, .black: "Poppins-ExtraBold"
        default: "Poppins-Regular"
        }
        if UIFont(name: name, size: size) != nil {
            return .custom(name, size: size)
        }
        return .system(size: size, weight: weight, design: .rounded)
    }
}

enum Food {
    static let flame = Color.adaptive(light: 0xC44324, dark: 0xF26E4D)
    static let pink  = Color.adaptive(light: 0x9C2D36, dark: 0xD95562)
    static let ember = Color.adaptive(light: 0xB33B1E, dark: 0xF58958)
    static let cream = Color.adaptive(light: 0xF5F5F2, dark: 0x0D0E11)
    static let peach = Color.adaptive(light: 0xFBECE4, dark: 0x271C19)
    static let leaf  = Color.adaptive(light: 0x168A42, dark: 0x4ADE80)
    static let chipBorder = Color.adaptive(light: 0xE8D8D0, dark: 0x3A2A24)

    static let sunset = LinearGradient(
        colors: [flame, pink],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let night = LinearGradient(
        colors: [Color(hex: 0x0E0F14), Color(hex: 0x1D1615), Color(hex: 0x3C2117)],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
}

extension Color {
    init(hex: UInt32, alpha: Double = 1.0) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: alpha)
    }

    static func adaptive(light: UInt32, dark: UInt32, alpha: Double = 1.0) -> Color {
        Color(uiColor: UIColor { traits in
            let hex = traits.userInterfaceStyle == .dark ? dark : light
            let r = CGFloat((hex >> 16) & 0xFF) / 255.0
            let g = CGFloat((hex >> 8) & 0xFF) / 255.0
            let b = CGFloat(hex & 0xFF) / 255.0
            return UIColor(red: r, green: g, blue: b, alpha: alpha)
        })
    }

    init?(hexString: String?) {
        guard let raw = hexString?.trimmingCharacters(in: .whitespacesAndNewlines) else { return nil }
        let clean = raw.hasPrefix("#") ? String(raw.dropFirst()) : raw
        guard clean.count == 6, let val = UInt32(clean, radix: 16) else { return nil }
        self.init(hex: val)
    }
}

private final class RupeeFormatterBox: @unchecked Sendable {
    static let shared = RupeeFormatterBox()
    private let lock = NSLock()
    private let whole: NumberFormatter = {
        let f = NumberFormatter()
        f.locale = Locale(identifier: "en_IN")
        f.numberStyle = .decimal
        f.maximumFractionDigits = 0
        f.minimumFractionDigits = 0
        return f
    }()
    private let fractional: NumberFormatter = {
        let f = NumberFormatter()
        f.locale = Locale(identifier: "en_IN")
        f.numberStyle = .decimal
        f.minimumFractionDigits = 2
        f.maximumFractionDigits = 2
        return f
    }()

    func format(_ amount: Double) -> String {
        lock.lock()
        defer { lock.unlock() }
        let rounded = amount.rounded()
        if abs(amount - rounded) < 0.005 {
            return "₹" + (whole.string(from: NSNumber(value: Int(rounded))) ?? "\(Int(rounded))")
        }
        return "₹" + (fractional.string(from: NSNumber(value: amount)) ?? String(format: "%.2f", amount))
    }
}

/// Formats a rupee figure using Indian grouping (`₹1,299`, `₹1,25,000`, `₹49.50`).
func rupees(_ amount: Double) -> String {
    RupeeFormatterBox.shared.format(amount)
}

// MARK: - iOS Liquid Glass & 120Hz Card Modifiers

private func resolvedGlassTint(_ tint: Color, for scheme: ColorScheme) -> Color {
    if scheme == .dark && tint == .white {
        return Brand.card
    }
    return tint
}

struct LiquidGlassSurface: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    var cornerRadius: CGFloat = 20
    var tint: Color = .white
    var tintOpacity: Double = 0.22
    var shadowOpacity: Double = 0.08

    func body(content: Content) -> some View {
        let isDark = colorScheme == .dark
        let effectiveTint = resolvedGlassTint(tint, for: colorScheme)
        let effectiveOpacity = isDark && tint == .white
            ? min(max(tintOpacity * 0.56, 0.28), 0.52)
            : min(tintOpacity, 0.42)
        content
            .background {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(.ultraThinMaterial)
                    .overlay {
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .fill(effectiveTint.opacity(effectiveOpacity))
                    }
                    .overlay {
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .strokeBorder(
                                LinearGradient(
                                    colors: isDark
                                        ? [.white.opacity(0.24), Brand.actionAccent.opacity(0.18), .white.opacity(0.05)]
                                        : [.white.opacity(0.90), .white.opacity(0.32), Brand.lavenderLine.opacity(0.50)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 0.9
                            )
                    }
            }
            .shadow(color: (isDark ? Color.black : Color(hex: 0x111317)).opacity(isDark ? max(shadowOpacity * 2.8, 0.34) : shadowOpacity), radius: 16, x: 0, y: 7)
    }
}

/// Crisp gallery card surface for scrolling grids & lists (zero offscreen shadow passes at 120Hz).
struct LiquidGlassCard: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    var cornerRadius: CGFloat = 18
    var tint: Color = .white
    var tintOpacity: Double = 0.94

    func body(content: Content) -> some View {
        let isDark = colorScheme == .dark
        let effectiveTint = resolvedGlassTint(tint, for: colorScheme)
        let effectiveOpacity = isDark && tint == .white ? 0.98 : max(tintOpacity, 0.92)
        content
            .background {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(effectiveTint.opacity(effectiveOpacity))
                    .overlay {
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .strokeBorder(
                                isDark ? .white.opacity(0.10) : Brand.line.opacity(0.85),
                                lineWidth: 0.85
                            )
                    }
            }
    }
}

struct LiquidGlassCapsule: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    var tint: Color = .white
    var tintOpacity: Double = 0.28
    var strokeColor: Color = .white.opacity(0.65)
    var shadowColor: Color = Brand.ink.opacity(0.10)

    func body(content: Content) -> some View {
        let isDark = colorScheme == .dark
        let effectiveTint = resolvedGlassTint(tint, for: colorScheme)
        let effectiveOpacity = isDark && tint == .white
            ? min(max(tintOpacity * 0.48, 0.24), 0.46)
            : min(tintOpacity, 0.36)
        let effectiveStroke = isDark && tint == .white ? Color.white.opacity(0.24) : strokeColor
        content
            .background {
                Capsule()
                    .fill(.ultraThinMaterial)
                    .overlay { Capsule().fill(effectiveTint.opacity(effectiveOpacity)) }
                    .overlay {
                        Capsule()
                            .strokeBorder(
                                LinearGradient(
                                    colors: [effectiveStroke, effectiveStroke.opacity(0.22)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 0.9
                            )
                    }
            }
            .shadow(color: isDark ? .black.opacity(0.36) : shadowColor, radius: 14, x: 0, y: 6)
    }
}

/// Uses Apple's native Liquid Glass for interactive controls on iOS 26+, with
/// luminous refractive translucency and adaptive Obsidian smoked glass in Dark Mode.
struct LiquidGlassControl: ViewModifier {
    enum ControlShape {
        case roundedRectangle
        case capsule
    }

    @Environment(\.colorScheme) private var colorScheme
    var cornerRadius: CGFloat = 18
    var shape: ControlShape = .roundedRectangle
    var tint: Color = .white
    var tintOpacity: Double = 0.22
    var shadowOpacity: Double = 0.08
    var strokeColor: Color = .white.opacity(0.65)
    var shadowColor: Color = Brand.ink.opacity(0.10)
    var clear: Bool = false
    var isInteractive: Bool = false

    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            let isDark = colorScheme == .dark
            let isNeutralTint = tint == .white || tint == Brand.page || tint == Brand.card
            let effectiveTint: Color = (isDark && isNeutralTint) ? Color(hex: 0x151821) : tint
            let effectiveOpacity: Double = if clear {
                isDark ? min(tintOpacity * 0.35, 0.18) : min(tintOpacity * 0.25, 0.14)
            } else if isDark && isNeutralTint {
                min(max(tintOpacity * 0.42, 0.24), 0.42)
            } else if isNeutralTint {
                min(max(tintOpacity * 0.32, 0.14), 0.28)
            } else {
                min(tintOpacity, 0.72)
            }
            let base: Glass = clear ? .clear : .regular
            let tinted: Glass = effectiveOpacity > 0 ? base.tint(effectiveTint.opacity(effectiveOpacity)) : base
            let configured: Glass = isInteractive ? tinted.interactive() : tinted
            let rimColors: [Color] = isDark
                ? [.white.opacity(0.24), Brand.actionAccent.opacity(0.16), .white.opacity(0.05)]
                : [.white.opacity(0.85), .white.opacity(0.25), Brand.line.opacity(0.4)]
            switch shape {
            case .roundedRectangle:
                content
                    .glassEffect(configured, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .strokeBorder(
                                LinearGradient(colors: rimColors, startPoint: .topLeading, endPoint: .bottomTrailing),
                                lineWidth: 0.75
                            )
                            .allowsHitTesting(false)
                    }
                    .shadow(color: (isDark ? Color.black : Color(hex: 0x111317)).opacity(isDark ? 0.32 : shadowOpacity), radius: 14, x: 0, y: 6)
            case .capsule:
                content
                    .glassEffect(configured, in: Capsule())
                    .overlay {
                        Capsule()
                            .strokeBorder(
                                LinearGradient(colors: rimColors, startPoint: .topLeading, endPoint: .bottomTrailing),
                                lineWidth: 0.75
                            )
                            .allowsHitTesting(false)
                    }
                    .shadow(color: isDark ? .black.opacity(0.32) : shadowColor, radius: 14, x: 0, y: 6)
            }
        } else {
            switch shape {
            case .roundedRectangle:
                content.modifier(LiquidGlassSurface(cornerRadius: cornerRadius, tint: tint, tintOpacity: tintOpacity, shadowOpacity: shadowOpacity))
            case .capsule:
                content.modifier(LiquidGlassCapsule(tint: tint, tintOpacity: tintOpacity, strokeColor: strokeColor, shadowColor: shadowColor))
            }
        }
    }
}

/// Isolated observable state for scroll-driven navbar visibility so scrolling home/catalog views
/// never re-renders the entire view tree when the floating bar hides or reappears.
@MainActor
final class TabBarChromeState: ObservableObject {
    @Published var scrollHidden: Bool = false
    @Published var allowed: Bool = true
    private var lastScrollY: CGFloat? = nil
    private var scrollDeltaAccum: CGFloat = 0

    var isVisible: Bool { !scrollHidden && allowed }

    func show() {
        lastScrollY = nil
        scrollDeltaAccum = 0
        if scrollHidden {
            scrollHidden = false
        }
    }

    func resetScrollAnchor() {
        lastScrollY = nil
        scrollDeltaAccum = 0
    }

    func handleScroll(offsetY: CGFloat, maxOffsetY: CGFloat) {
        guard maxOffsetY > 40 else {
            show()
            return
        }

        if offsetY <= 8 {
            lastScrollY = offsetY
            scrollDeltaAccum = 0
            if scrollHidden {
                scrollHidden = false
            }
            return
        }

        if offsetY >= maxOffsetY - 12 {
            lastScrollY = offsetY
            return
        }

        guard let prev = lastScrollY else {
            lastScrollY = offsetY
            return
        }
        let delta = offsetY - prev
        lastScrollY = offsetY
        guard abs(delta) > 0.5 else { return }

        if (delta > 0 && scrollDeltaAccum < 0) || (delta < 0 && scrollDeltaAccum > 0) {
            scrollDeltaAccum = 0
        }
        scrollDeltaAccum += delta

        if scrollDeltaAccum > 16 && offsetY > 28 {
            if !scrollHidden {
                scrollHidden = true
            }
            scrollDeltaAccum = 0
        } else if scrollDeltaAccum < -8 {
            if scrollHidden {
                scrollHidden = false
            }
            scrollDeltaAccum = 0
        }
    }

    func handleLegacyDrag(_ deltaY: CGFloat) {
        guard abs(deltaY) > 0.5 else { return }
        if (deltaY > 0 && scrollDeltaAccum < 0) || (deltaY < 0 && scrollDeltaAccum > 0) {
            scrollDeltaAccum = 0
        }
        scrollDeltaAccum += deltaY
        if scrollDeltaAccum < -16 {
            if !scrollHidden {
                scrollHidden = true
            }
            scrollDeltaAccum = 0
        } else if scrollDeltaAccum > 8 {
            if scrollHidden {
                scrollHidden = false
            }
            scrollDeltaAccum = 0
        }
    }
}

/// Isolated wishlist set so grid product cards never re-evaluate when cart, tabs, or other AppState fields change.
@MainActor
final class WishlistState: ObservableObject {
    @Published var ids: Set<Int> = []
    var toggleHandler: ((Int) async -> Void)?
}

struct MainTabBarVisibilityKey: PreferenceKey {
    static let defaultValue = true

    static func reduce(value: inout Bool, nextValue: () -> Bool) {
        value = value && nextValue()
    }
}

struct HideTabBarWhenPushedModifier: ViewModifier {
    func body(content: Content) -> some View {
        content
            .preference(key: MainTabBarVisibilityKey.self, value: false)
    }
}

private struct TabBarScrollMetrics: Equatable {
    let bucketY: Int
    let atTop: Bool
    let atBottom: Bool
    let scrollable: Bool
}

struct TrackTabBarScrollModifier: ViewModifier {
    @EnvironmentObject private var appState: AppState
    @State private var lastDragY: CGFloat? = nil

    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(iOS 18.0, *) {
            content
                .onScrollGeometryChange(for: TabBarScrollMetrics.self) { geo in
                    let rawY = geo.contentOffset.y + geo.contentInsets.top
                    let maxY = max(0, geo.contentSize.height + geo.contentInsets.top + geo.contentInsets.bottom - geo.containerSize.height)
                    let scrollable = maxY > 40
                    return TabBarScrollMetrics(
                        bucketY: Int((rawY / 10).rounded(.down)),
                        atTop: rawY <= 8,
                        atBottom: scrollable && rawY >= maxY - 12,
                        scrollable: scrollable
                    )
                } action: { _, next in
                    let effectiveMax: CGFloat = next.scrollable ? 1000 : 0
                    let mappedY: CGFloat = if !next.scrollable || next.atTop {
                        0
                    } else if next.atBottom {
                        effectiveMax
                    } else {
                        CGFloat(next.bucketY) * 10
                    }
                    appState.tabBarChrome.handleScroll(offsetY: mappedY, maxOffsetY: effectiveMax)
                }
                .onAppear {
                    appState.tabBarChrome.resetScrollAnchor()
                }
        } else {
            content.simultaneousGesture(
                DragGesture(minimumDistance: 6)
                    .onChanged { value in
                        guard abs(value.translation.height) > abs(value.translation.width) * 1.15 else { return }
                        if let prev = lastDragY {
                            appState.tabBarChrome.handleLegacyDrag(value.translation.height - prev)
                        }
                        lastDragY = value.translation.height
                    }
                    .onEnded { _ in
                        lastDragY = nil
                    }
            )
        }
    }
}

// MARK: - Shimmer & Skeleton Loading

struct ShimmerModifier: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    var baseColor: Color = Brand.lavenderTile
    var highlightColor: Color? = nil
    @State private var phase: CGFloat = -1.0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let shimmerColor = highlightColor ?? (colorScheme == .dark ? Color.white.opacity(0.18) : Color.white.opacity(0.75))
        content
            .overlay {
                GeometryReader { geo in
                    let width = max(geo.size.width, 120)
                    LinearGradient(
                        colors: [.clear, shimmerColor, .clear],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                    .frame(width: width * 0.75)
                    .offset(x: phase * width * 1.6)
                }
                .allowsHitTesting(false)
            }
            .clipped()
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.linear(duration: 1.15).repeatForever(autoreverses: false)) {
                    phase = 1.0
                }
            }
    }
}

struct SkeletonBox: View {
    @Environment(\.colorScheme) private var colorScheme
    var width: CGFloat? = nil
    var height: CGFloat = 14
    var cornerRadius: CGFloat = 8
    var tint: Color = Brand.lavender

    var body: some View {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            .fill(tint)
            .frame(width: width, height: height)
            .shimmer(highlightColor: colorScheme == .dark ? .white.opacity(0.16) : .white.opacity(0.72))
    }
}

struct SpringPressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var scale: CGFloat = 0.985

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? scale : 1.0)
            .animation(
                reduceMotion ? nil : .interpolatingSpring(mass: 0.65, stiffness: 460, damping: 28),
                value: configuration.isPressed
            )
    }
}

struct StyledInputFieldModifier: ViewModifier {
    var cornerRadius: CGFloat = 12
    var fill: Color = Brand.card

    func body(content: Content) -> some View {
        content
            .foregroundStyle(Brand.ink)
            .tint(Brand.actionAccent)
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(fill)
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(Brand.line, lineWidth: 1)
            )
    }
}

struct AmbientMeshBackdrop: View {
    enum Style {
        case foodNight
        case groceryGlow
    }

    let style: Style
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        if #available(iOS 18.0, *) {
            MeshGradient(
                width: 3,
                height: 3,
                locations: .points([
                    SIMD2(0.0, 0.0), SIMD2(0.5, 0.0), SIMD2(1.0, 0.0),
                    SIMD2(0.0, 0.5), SIMD2(0.62, 0.42), SIMD2(1.0, 0.5),
                    SIMD2(0.0, 1.0), SIMD2(0.5, 1.0), SIMD2(1.0, 1.0),
                ]),
                colors: .colors(meshColors)
            )
        } else {
            switch style {
            case .foodNight:
                Food.night
            case .groceryGlow:
                LinearGradient(
                    colors: colorScheme == .dark
                        ? [Color(hex: 0x0E1015), Color(hex: 0x161922), Brand.surface]
                        : [Color(hex: 0xEFECE3), Color(hex: 0xF7F5EF), Brand.surface],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            }
        }
    }

    private var meshColors: [Color] {
        switch style {
        case .foodNight:
            return [
                Color(hex: 0x0D0E13), Color(hex: 0x171416), Color(hex: 0x351E15),
                Color(hex: 0x121318), Color(hex: 0x4A2918), Color(hex: 0x291812),
                Color(hex: 0x0E0F13), Color(hex: 0x221916), Color(hex: 0x151419),
            ]
        case .groceryGlow:
            if colorScheme == .dark {
                return [
                    Color(hex: 0x0D0F14), Color(hex: 0x151820), Color(hex: 0x211C15),
                    Color(hex: 0x101218), Color(hex: 0x1C1E26), Color(hex: 0x181512),
                    Color(hex: 0x0E1015), Color(hex: 0x111318), Color(hex: 0x111318),
                ]
            } else {
                return [
                    Color(hex: 0xECE8DC), Color(hex: 0xF7F5EF), Color(hex: 0xF4EBD9),
                    Color(hex: 0xF7F6F1), Color(hex: 0xFFFFFF), Color(hex: 0xF6F3EC),
                    Color(hex: 0xFAF9F6), Color(hex: 0xFAF9F6), Color(hex: 0xFAF9F6),
                ]
            }
        }
    }
}

extension View {
    func liquidGlass(cornerRadius: CGFloat = 20, tint: Color = .white, tintOpacity: Double = 0.22, shadowOpacity: Double = 0.08) -> some View {
        modifier(LiquidGlassSurface(cornerRadius: cornerRadius, tint: tint, tintOpacity: tintOpacity, shadowOpacity: shadowOpacity))
    }

    func liquidGlassCard(cornerRadius: CGFloat = 18, tint: Color = .white, tintOpacity: Double = 0.94) -> some View {
        modifier(LiquidGlassCard(cornerRadius: cornerRadius, tint: tint, tintOpacity: tintOpacity))
    }

    func liquidGlassCapsule(tint: Color = .white, tintOpacity: Double = 0.28, strokeColor: Color = .white.opacity(0.65), shadowColor: Color = Brand.ink.opacity(0.10)) -> some View {
        modifier(LiquidGlassCapsule(tint: tint, tintOpacity: tintOpacity, strokeColor: strokeColor, shadowColor: shadowColor))
    }

    func liquidGlassControl(cornerRadius: CGFloat = 18, tint: Color = .white, tintOpacity: Double = 0.22, shadowOpacity: Double = 0.08, clear: Bool = false, isInteractive: Bool = false) -> some View {
        modifier(LiquidGlassControl(cornerRadius: cornerRadius, tint: tint, tintOpacity: tintOpacity, shadowOpacity: shadowOpacity, clear: clear, isInteractive: isInteractive))
    }

    func liquidGlassControlCapsule(tint: Color = .white, tintOpacity: Double = 0.28, strokeColor: Color = .white.opacity(0.65), shadowColor: Color = Brand.ink.opacity(0.10), clear: Bool = false, isInteractive: Bool = false) -> some View {
        modifier(LiquidGlassControl(shape: .capsule, tint: tint, tintOpacity: tintOpacity, strokeColor: strokeColor, shadowColor: shadowColor, clear: clear, isInteractive: isInteractive))
    }

    func hideTabBarWhenPushed() -> some View {
        modifier(HideTabBarWhenPushedModifier())
    }

    func trackTabBarScroll() -> some View {
        modifier(TrackTabBarScrollModifier())
    }

    @ViewBuilder
    func softScrollEdge(_ edges: Edge.Set = [.bottom]) -> some View {
        if #available(iOS 26.0, *) {
            self.scrollEdgeEffectStyle(.soft, for: edges)
        } else {
            self
        }
    }

    @ViewBuilder
    func smoothScrollCard(axis: Axis = .vertical) -> some View {
        self
    }

    @ViewBuilder
    func carouselDepthCard() -> some View {
        self
    }

    func styledInputField(cornerRadius: CGFloat = 12, fill: Color = Brand.card) -> some View {
        modifier(StyledInputFieldModifier(cornerRadius: cornerRadius, fill: fill))
    }

    func shimmer(baseColor: Color = Brand.lavenderTile, highlightColor: Color? = nil) -> some View {
        modifier(ShimmerModifier(baseColor: baseColor, highlightColor: highlightColor))
    }
}

enum RecentSearchStore {
    static func load(key: String) -> [String] {
        UserDefaults.standard.stringArray(forKey: key) ?? []
    }

    static func add(_ term: String, key: String, limit: Int = 6) -> [String] {
        let cleaned = term.trimmingCharacters(in: .whitespacesAndNewlines)
        guard cleaned.count >= 2 else { return load(key: key) }
        var current = load(key: key).filter { $0.caseInsensitiveCompare(cleaned) != .orderedSame }
        current.insert(cleaned, at: 0)
        if current.count > limit { current = Array(current.prefix(limit)) }
        UserDefaults.standard.set(current, forKey: key)
        return current
    }

    static func clear(key: String) {
        UserDefaults.standard.removeObject(forKey: key)
    }
}

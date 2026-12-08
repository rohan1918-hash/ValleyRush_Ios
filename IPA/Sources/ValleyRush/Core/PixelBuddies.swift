import SwiftUI
import UIKit

enum PixelBuddyKind: Sendable, Hashable {
    case cartBuddy
    case pizzaBuddy
    case scooterBuddy
    case searchBuddy

    var displayName: String {
        switch self {
        case .cartBuddy: "Tote Pixie"
        case .pizzaBuddy: "Slice Pixie"
        case .scooterBuddy: "Rush Pixie"
        case .searchBuddy: "Scout Pixie"
        }
    }

    var badgeIcon: String {
        switch self {
        case .cartBuddy: "basket.fill"
        case .pizzaBuddy: "flame.fill"
        case .scooterBuddy: "bolt.fill"
        case .searchBuddy: "sparkle.magnifyingglass"
        }
    }

    var quips: [String] {
        switch self {
        case .cartBuddy:
            [
                "Tap & fill me up with valley goodies!",
                "Saffron, honey & crisp apples—ready when you are ✨",
                "Zero squished tomatoes under my watch 🍅",
                "Psst… check deals for hidden bundle steals!",
                "Slide-to-add feels dangerously smooth, right?",
                "Happy tote = happy doorstep haul 🛍️",
                "Standing by for your next favorite pick!"
            ]
        case .pizzaBuddy:
            [
                "Extra cheese, golden crust, zero regrets 🍕",
                "Fresh out of the valley oven for you!",
                "Wazwan or pizza tonight? Why not both 🔥",
                "Tap any dish to customize sizes & freebies!",
                "Chefs are spinning fresh dough right now 🧀",
                "Best paired with something chilled 🥤",
                "Hot from the kitchen—handle with care!"
            ]
        case .scooterBuddy:
            [
                "Beep beep! Zooming across the valley 🛵",
                "Helmet strapped, shortcuts mapped ⚡️",
                "120Hz wheels engaged—zero lag ahead!",
                "No mountain road slows this pixie down",
                "From local shops straight to your gate ✨",
                "Fast, warm, and handled with love!",
                "See you at the doorstep in minutes!"
            ]
        case .searchBuddy:
            [
                "Ask me for anything—I sniff out deals ✨",
                "Type just two letters and watch me sprint!",
                "Hidden gems? Always on my radar 🌿",
                "I know where the crispiest snacks hide 👀",
                "Try sorting by discount for pure gold!",
                "Exploring every aisle across the valley!",
                "Fresh arrivals spotted—go take a peek!"
            ]
        }
    }
}

/// High-craft shaded 16x16 retro Pixel Buddy mascot rendered via crisp integer-snapped Canvas pixels.
/// Runs a smooth idle animation cycle, springs with sparkles when tapped, and shares random pixie messages.
struct PixelBuddyView: View {
    let kind: PixelBuddyKind
    var size: CGFloat = 56
    var interactive: Bool? = nil
    @State private var artworkFrames: [[String]]

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme

    @State private var tapJump: CGFloat = 0
    @State private var tapScale: CGFloat = 1.0
    @State private var tapTilt: Double = 0
    @State private var sparkleBurst = false
    @State private var showQuip = false
    @State private var currentQuip = ""
    @State private var lastQuipIndex: Int? = nil
    @State private var dismissTask: Task<Void, Never>? = nil

    private var isInteractive: Bool {
        interactive ?? (size >= 26)
    }

    init(kind: PixelBuddyKind, size: CGFloat = 56, interactive: Bool? = nil) {
        self.kind = kind
        self.size = size
        self.interactive = interactive
        _artworkFrames = State(initialValue: Self.frames(for: kind))
    }

    var body: some View {
        TimelineView(.periodic(from: .now, by: reduceMotion ? 10 : 0.34)) { context in
            let tick = reduceMotion ? 0 : Int((context.date.timeIntervalSinceReferenceDate / 0.34).rounded(.down))
            let frameIndex = abs(tick) % 4
            let hopUnit: CGFloat = reduceMotion ? 0 : [0, -1.2, -2.4, -1.0][frameIndex] * max(0.75, size / 34)

            Canvas { graphics, canvasSize in
                let grid = artworkFrames[frameIndex]
                let rows = grid.count
                let cols = grid.first?.count ?? 16
                let cell = max(1, floor(min(canvasSize.width / CGFloat(cols), canvasSize.height / CGFloat(rows))))
                let drawW = cell * CGFloat(cols)
                let drawH = cell * CGFloat(rows)
                let originX = floor((canvasSize.width - drawW) / 2)
                let originY = floor((canvasSize.height - drawH) / 2) + hopUnit

                // Subtle grounded pixel shadow so sprites pop cleanly off cards in Light & Dark Mode
                let shadowW = max(4, drawW * (frameIndex == 2 ? 0.46 : 0.62))
                let shadowH = max(2, cell * 0.75)
                let shadowRect = CGRect(
                    x: floor((canvasSize.width - shadowW) / 2),
                    y: floor((canvasSize.height + drawH) / 2) - cell * 0.5,
                    width: shadowW,
                    height: shadowH
                )
                graphics.fill(
                    Path(roundedRect: shadowRect, cornerRadius: shadowH / 2),
                    with: .color((colorScheme == .dark ? Color.black : Brand.ink).opacity(0.14))
                )

                var pixelPaths: [Character: Path] = [:]
                for r in 0..<rows {
                    let row = Array(grid[r])
                    for c in 0..<min(cols, row.count) {
                        let ch = row[c]
                        guard paletteColor(for: ch) != nil else { continue }
                        let rect = CGRect(
                            x: originX + CGFloat(c) * cell,
                            y: originY + CGFloat(r) * cell,
                            width: cell + 0.4,
                            height: cell + 0.4
                        )
                        var path = pixelPaths[ch, default: Path()]
                        path.addRect(rect)
                        pixelPaths[ch] = path
                    }
                }

                for (symbol, path) in pixelPaths {
                    if let color = paletteColor(for: symbol) {
                        graphics.fill(path, with: .color(color))
                    }
                }
            }
            .frame(width: size, height: size)
        }
        .scaleEffect(tapScale)
        .rotationEffect(.degrees(tapTilt))
        .offset(y: tapJump)
        .overlay {
            if sparkleBurst && !reduceMotion {
                sparkleRing
                    .allowsHitTesting(false)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture {
            guard isInteractive else { return }
            triggerPixieTap()
        }
        .popover(isPresented: $showQuip, arrowEdge: .bottom) {
            quipBubble
                .presentationCompactAdaptation(.popover)
        }
        .onDisappear {
            dismissTask?.cancel()
            dismissTask = nil
            showQuip = false
        }
        .accessibilityElement(children: .ignore)
        .accessibilityHidden(!isInteractive)
        .accessibilityLabel(kind.displayName)
        .accessibilityHint(isInteractive ? "Double tap for a surprise message" : "")
        .accessibilityAddTraits(isInteractive ? .isButton : [])
    }

    private var sparkleRing: some View {
        let r = max(size * 0.56, 18)
        return ZStack {
            ForEach(0..<4, id: \.self) { idx in
                let angle = Double(idx) * 90.0 + 45.0
                Image(systemName: "sparkle")
                    .font(.system(size: max(8, size * 0.22), weight: .bold))
                    .foregroundStyle(Color(hex: 0xF2BC5E))
                    .offset(
                        x: cos(angle * .pi / 180) * r,
                        y: sin(angle * .pi / 180) * r
                    )
            }
        }
        .transition(.scale.combined(with: .opacity))
    }

    private var quipBubble: some View {
        HStack(spacing: 8) {
            Image(systemName: kind.badgeIcon)
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(Color(hex: 0xF2BC5E))
                .frame(width: 26, height: 26)
                .background(Circle().fill(Color(hex: 0x13161D)))

            VStack(alignment: .leading, spacing: 2) {
                Text(kind.displayName)
                    .font(Brand.font(10.5, weight: .heavy))
                    .tracking(0.3)
                    .foregroundStyle(Brand.actionAccent)
                Text(currentQuip)
                    .font(Brand.font(12.5, weight: .semibold))
                    .foregroundStyle(Brand.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(maxWidth: 250, alignment: .leading)
        .background(Brand.card)
    }

    private func triggerPixieTap() {
        let pool = kind.quips
        if !pool.isEmpty {
            let candidates = pool.indices.filter { $0 != lastQuipIndex }
            let picked = candidates.randomElement() ?? 0
            lastQuipIndex = picked
            currentQuip = pool[picked]
        }

        UIImpactFeedbackGenerator(style: .soft).impactOccurred()
        showQuip = true

        dismissTask?.cancel()
        dismissTask = Task {
            try? await Task.sleep(for: .milliseconds(2600))
            guard !Task.isCancelled else { return }
            await MainActor.run {
                showQuip = false
            }
        }

        guard !reduceMotion else { return }
        withAnimation(.spring(response: 0.24, dampingFraction: 0.56)) {
            tapJump = -7
            tapScale = 1.18
            tapTilt = [-7.0, 7.0].randomElement() ?? 6.0
            sparkleBurst = true
        }
        Task {
            try? await Task.sleep(for: .milliseconds(240))
            guard !Task.isCancelled else { return }
            await MainActor.run {
                withAnimation(.spring(response: 0.34, dampingFraction: 0.70)) {
                    tapJump = 0
                    tapScale = 1.0
                    tapTilt = 0
                }
            }
            try? await Task.sleep(for: .milliseconds(220))
            guard !Task.isCancelled else { return }
            await MainActor.run {
                withAnimation(.easeOut(duration: 0.20)) {
                    sparkleBurst = false
                }
            }
        }
    }

    private func paletteColor(for symbol: Character) -> Color? {
        let isDark = colorScheme == .dark
        switch symbol {
        case ".":
            return nil
        case "k": // Crisp obsidian pixel outline ink
            return isDark ? Color(hex: 0x101218) : Color(hex: 0x161922)
        case "b": // Saffron gold / obsidian primary body
            return isDark ? Color(hex: 0xF0B95A) : Color(hex: 0xC87A19)
        case "d": // Rich amber-bronze shading
            return isDark ? Color(hex: 0xB86D14) : Color(hex: 0x8E520A)
        case "h": // Pale saffron-champagne specular highlight
            return isDark ? Color(hex: 0xFBE5B4) : Color(hex: 0xF2C97D)
        case "e": // Expressive eyes
            return Color(hex: 0x14171F)
        case "w": // Pure highlight / eye gleam / helmet sheen
            return Color.white
        case "p": // Warm kawaii cheek blush
            return Color(hex: 0xFF7B9C)
        case "m": // Smile / mouthpiece
            return Color(hex: 0x181B24)
        case "s": // Star & sparkle gold
            return Color(hex: 0xF5B53F)
        case "g": // Soft butter / glow accent
            return Color(hex: 0xFEF08A)
        case "f": // Boots / wheel rubber
            return isDark ? Color(hex: 0x262B38) : Color(hex: 0x1A1D26)
        case "c": // Golden toasted crust / box wood
            return Color(hex: 0xD97706)
        case "a": // Warm amber crust highlight
            return Color(hex: 0xF59E0B)
        case "y": // Rich melted cheese
            return Color(hex: 0xFACC15)
        case "r": // Pepperoni / flame red-orange
            return Color(hex: 0xFF5A36)
        case "t": // Scooter crimson accent
            return Color(hex: 0xE11D48)
        case "o": // Soft steam puff
            return isDark ? Color.white.opacity(0.62) : Color(hex: 0xD4DDE6)
        case "v": // Obsidian-slate search buddy body
            return isDark ? Color(hex: 0xC4C9D4) : Color(hex: 0x4C5260)
        case "l": // Frosted pearl highlight
            return isDark ? Color(hex: 0xE5E8F0) : Color(hex: 0x9197A6)
        case "u": // Deep obsidian shading
            return isDark ? Color(hex: 0x6F7687) : Color(hex: 0x262A34)
        case "n": // Saffron-olive sprout
            return isDark ? Color(hex: 0xE2A544) : Color(hex: 0x9E6816)
        default:
            return nil
        }
    }

    private static func frames(for kind: PixelBuddyKind) -> [[String]] {
        switch kind {
        case .cartBuddy:
            // 16x16 shaded champagne shopping tote buddy with handle, eyes, blush, gold heart/sparkle & wave
            return [
                [
                    ".....kkkkkk.....",
                    "....khhhhhhk....",
                    "....kh....hk....",
                    "..kkbbbbbbbbkk..",
                    ".khhbbbbbbbbhhk.",
                    ".kbbbbbbbbbbbbk.",
                    ".kbkeekbbkeekbk.",
                    ".kbkeekbbkeekbk.",
                    ".kbppbbmmbbppbk.",
                    ".kbbbbbbbbbbbbk.",
                    "..kddddddddddk..",
                    "..kddddsdddddk..",
                    "...kkbb..bbkk...",
                    "....kff..ffk....",
                    ".....kk..kk.....",
                    "................",
                ],
                [
                    "s....kkkkkk....s",
                    "....khhhhhhk....",
                    "....kh....hk....",
                    ".kkkbbbbbbbbkkk.",
                    "khhhbbbbbbbbhhhk",
                    ".kbbbbbbbbbbbbk.",
                    ".kbkwwkbbkwwkbk.",
                    ".kbkbbkbbkbbkbk.",
                    ".kbppmmmmmmppbk.",
                    ".kbbbbbbbbbbbbk.",
                    "..kddddddddddk..",
                    "..kdddsggddddk..",
                    "...kkbb..bbkk...",
                    "...kff....ffk...",
                    "....kk....kk....",
                    "................",
                ],
                [
                    ".g...kkkkkk...g.",
                    "....khhhhhhk....",
                    "....kh....hk....",
                    "..kkbbbbbbbbkk..",
                    ".khhbbbbbbbbhhk.",
                    ".kbbbbbbbbbbbbk.",
                    ".kbkeekbbkeekbk.",
                    ".kbkewkbbkewkbk.",
                    ".kbppbbmmbbppbk.",
                    ".kbbbbbbbbbbbbk.",
                    "..kddddddddddk..",
                    "..kddddsdddddk..",
                    "...kkbb..bbkk...",
                    "....kff..ffk....",
                    ".....kk..kk.....",
                    "................",
                ],
                [
                    ".....kkkkkk.....",
                    ".s..khhhhhhk..s.",
                    "....kh....hk....",
                    "..kkbbbbbbbbkk..",
                    ".khhbbbbbbbbhhk.",
                    "hkbbbbbbbbbbbbkh",
                    ".kbkeekbbkeekbk.",
                    ".kbkewkbbkewkbk.",
                    ".kbppbbmmbbppbk.",
                    "..kddddddddddk..",
                    "..kddddddddddk..",
                    "...kkbb..bbkk...",
                    "...kff....ffk...",
                    "....kk....kk....",
                    "................",
                    "................",
                ],
            ]

        case .pizzaBuddy:
            // 16x16 shaded golden pizza slice with pepperoni, kawaii face & animated steam
            return [
                [
                    "....o......o....",
                    "...o........o...",
                    "..kkcccccccckk..",
                    ".kccaaaaaaaaack.",
                    ".kccyyyyyyyycck.",
                    "..kyyryyyyryyk..",
                    "..kykeekykeeky..",
                    "..kyppmmmmmppy..",
                    "...kyyyyyyyyk...",
                    "...kyyyryyyyk...",
                    "....kyyyyyyk....",
                    ".....kyyyyk.....",
                    "......kyyk......",
                    ".....kfkffk.....",
                    ".....kk..kk.....",
                    "................",
                ],
                [
                    "...o........o...",
                    ".....o....o.....",
                    "..kkcccccccckk..",
                    ".kccaaaaaaaaack.",
                    ".kccyyyyyyyycck.",
                    "..kyyryyyyryyk..",
                    "..kykwwkykwwky..",
                    "..kyppmmmmppyk..",
                    "...kyyyyyyyyk...",
                    "...kyyyryyyyk...",
                    "....kyyyyyyk....",
                    ".....kyyyyk.....",
                    "......kyyk......",
                    "....kfk..kfk....",
                    ".....kk..kk.....",
                    "................",
                ],
                [
                    ".....o....o.....",
                    "....o......o....",
                    "..kkcccccccckk..",
                    ".kccaaaaaaaaack.",
                    ".kccyyyyyyyycck.",
                    "..kyyryyyyryyk..",
                    "..kykeekykeeky..",
                    "..kyppmwmwmppy..",
                    "...kyyyyyyyyk...",
                    "...kyyyryyyyk...",
                    "....kyyyyyyk....",
                    ".....kyyyyk.....",
                    "......kyyk......",
                    ".....kfkffk.....",
                    ".....kk..kk.....",
                    "................",
                ],
                [
                    "s......oo......s",
                    "...o........o...",
                    "..kkcccccccckk..",
                    ".kccaaaaaaaaack.",
                    ".kccyyyyyyyycck.",
                    "..kyyryyyyryyk..",
                    "..kykeekykeeky..",
                    "..kyppmmmmmppy..",
                    "...kyyyyyyyyk...",
                    "...kyyyryyyyk...",
                    "....kyyyyyyk....",
                    ".....kyyyyk.....",
                    "......kyyk......",
                    "....kfk..kfk....",
                    "................",
                    "................",
                ],
            ]

        case .scooterBuddy:
            // 16x16 speedy turbo delivery courier on retro scooter with illuminated headlight & animated exhaust puffs
            return [
                [
                    "........kkkk....",
                    ".......kwwwwk...",
                    "......kbbwwwek..",
                    "......kbbbbeek..",
                    "...kkk.kbbbbk...",
                    "..kccckbbbbbrr..",
                    "..kccckkrrrkkrs.",
                    "o.kccckrrrrrrrk.",
                    ".okkkkrrrrrrrrk.",
                    "..krrrrrrrrrrk..",
                    "..kffk....kffk..",
                    ".kfwwfk..kfwwfk.",
                    ".kfwffk..kfwffk.",
                    "..kffk....kffk..",
                    "...kk......kk...",
                    "................",
                ],
                [
                    "........kkkk....",
                    ".......kwwwwk...",
                    "......kbbwwwek..",
                    "......kbbbbeek..",
                    "..kkk..kbbbbk...",
                    ".kccck.bbbbbrr..",
                    ".kccckkkrrrkkry.",
                    "..kccckrrrrrrrk.",
                    "o..kkkkrrrrrrrk.",
                    ".o.krrrrrrrrrk..",
                    "..kffk....kffk..",
                    ".kffwfk..kffwfk.",
                    ".kfwffk..kfwffk.",
                    "..kffk....kffk..",
                    "...kk......kk...",
                    "................",
                ],
                [
                    ".......kkkk.....",
                    "......kwwwwk....",
                    ".....kbbwwwek...",
                    ".....kbbbbeek...",
                    "..kkk.kbbbbk....",
                    ".kccckbbbbbrr...",
                    ".kccckkrrrkkrs..",
                    "o.kccckrrrrrrrk.",
                    ".okkkkrrrrrrrrk.",
                    "..krrrrrrrrrrk..",
                    "..kffk....kffk..",
                    ".kfwwfk..kfwwfk.",
                    ".kfwwfk..kfwwfk.",
                    "..kffk....kffk..",
                    "...kk......kk...",
                    "................",
                ],
                [
                    "........kkkk....",
                    ".......kwwwwk...",
                    "......kbbwwwek..",
                    "......kbbbbeek..",
                    "...kkk.kbbbbk...",
                    "..kccckbbbbbrrg.",
                    "o.kccckkrrrkkrs.",
                    ".okccckrrrrrrrk.",
                    "..kkkkrrrrrrrrk.",
                    "...krrrrrrrrrk..",
                    "..kffk....kffk..",
                    ".kffwfk..kffwfk.",
                    ".kfwffk..kfwffk.",
                    "..kffk....kffk..",
                    "...kk......kk...",
                    "................",
                ],
            ]

        case .searchBuddy:
            // 16x16 warm stone sprout-cloud buddy with muted leaf, rosy cheeks & orbiting gold stars
            return [
                [
                    "......knn.......",
                    ".......kn....s..",
                    ".....kkkkkk.....",
                    "...kkllllllkk...",
                    "..kllvvvvvvllk..",
                    ".kllvvvvvvvvllk.",
                    ".kvkeekvvkeekvk.",
                    ".kvkeekvvkeekvk.",
                    ".kvppvvmmvvppvk.",
                    ".kvvvvvvvvvvvvk.",
                    "..kuuuuuuuuuuk..",
                    "...kkvv..vvkk...",
                    "....kff..ffk....",
                    ".....kk..kk.....",
                    "................",
                    "................",
                ],
                [
                    ".......nnk......",
                    ".s.....nk....g..",
                    ".....kkkkkk.....",
                    "...kkllllllkk...",
                    "..kllvvvvvvllk..",
                    ".kllvvvvvvvvllk.",
                    ".kvkwwkvvkwwkvk.",
                    ".kvkvvkvvkvvkvk.",
                    ".kvppmmmmmmppvk.",
                    ".kvvvvvvvvvvvvk.",
                    "..kuuuuuuuuuuk..",
                    "...kkvv..vvkk...",
                    "...kff....ffk...",
                    "....kk....kk....",
                    "................",
                    "................",
                ],
                [
                    "......knn.......",
                    ".......kn....s..",
                    ".....kkkkkk.....",
                    "...kkllllllkk...",
                    "..kllvvvvvvllk..",
                    ".kllvvvvvvvvllk.",
                    ".kvkeekvvkeekvk.",
                    ".kvkewkvvkewkvk.",
                    ".kvppvvmmvvppvk.",
                    ".kvvvvvvvvvvvvk.",
                    "..kuuuuuuuuuuk..",
                    "...kkvv..vvkk...",
                    "....kff..ffk....",
                    ".....kk..kk.....",
                    "................",
                    "................",
                ],
                [
                    "......nkn....s..",
                    ".......n........",
                    ".....kkkkkk.....",
                    "...kkllllllkk...",
                    "..kllvvvvvvllk..",
                    ".kllvvvvvvvvllk.",
                    ".kvkeekvvkeekvk.",
                    ".kvkewkvvkewkvk.",
                    ".kvppvvmmvvppvk.",
                    "..kuuuuuuuuuuk..",
                    "..kuuuuuuuuuuk..",
                    "...kkvv..vvkk...",
                    "...kff....ffk...",
                    "....kk....kk....",
                    "................",
                    "................",
                ],
            ]
        }
    }
}

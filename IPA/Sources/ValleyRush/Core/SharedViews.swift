import SwiftUI
import UIKit
import ImageIO

// MARK: - Brand Logo & Wordmark

struct VrLogo: View {
    var height: CGFloat = 28
    var onDark: Bool = false
    var showWordmark: Bool = true

    var body: some View {
        HStack(spacing: 8) {
            if let img = BundleImage.load(onDark ? "vr_mark_white" : "vr_mark") {
                Image(uiImage: img)
                    .resizable()
                    .scaledToFit()
                    .frame(height: height)
            } else {
                ZStack {
                    RoundedRectangle(cornerRadius: height * 0.28, style: .continuous)
                        .fill(onDark ? Color.white.opacity(0.2) : Brand.violet)
                        .frame(width: height, height: height)
                    Image(systemName: "bolt.fill")
                        .font(.system(size: height * 0.52, weight: .bold))
                        .foregroundStyle(.white)
                }
            }
            if showWordmark {
                BrandWordmark(size: height * 0.72, onDark: onDark)
            }
        }
    }
}

struct BrandWordmark: View {
    var size: CGFloat = 22
    var onDark: Bool = false

    var body: some View {
        HStack(spacing: 0) {
            Text("Valley")
                .font(Brand.font(size, weight: .heavy))
                .foregroundStyle(onDark ? .white : Brand.ink)
            Text("Rush")
                .font(Brand.font(size, weight: .heavy))
                .foregroundStyle(onDark ? Color(hex: 0xF2BC5E) : Brand.violet)
        }
    }
}

enum BundleImage {
    static func load(_ name: String) -> UIImage? {
        if let url = Bundle.main.url(forResource: name, withExtension: "png"),
           let img = UIImage(contentsOfFile: url.path) {
            return img
        }
        return UIImage(named: name)
    }
}

// MARK: - Buttons & Pills

struct GradientButton: View {
    let label: String
    var trailingIcon: String? = nil
    var loading: Bool = false
    var disabled: Bool = false
    var gradient: LinearGradient = Brand.buttonGradient
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if loading {
                    ProgressView().tint(.white)
                } else {
                    Text(label)
                        .font(Brand.font(15, weight: .semibold))
                    if let trailingIcon {
                        Image(systemName: trailingIcon)
                            .font(.system(size: 15, weight: .semibold))
                    }
                }
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .frame(height: 52)
            .background {
                Capsule()
                    .fill(disabled || loading ? AnyShapeStyle(Brand.lavenderLine) : AnyShapeStyle(gradient))
            }
            .shadow(color: (disabled || loading) ? .clear : Brand.actionDeep.opacity(0.18), radius: 10, x: 0, y: 5)
        }
        .buttonStyle(SpringPressStyle(scale: 0.97))
        .disabled(disabled || loading)
    }
}

/// Interactive iPhone Music / Phone style Liquid Glass slider with magnifying droplet thumb.
struct LiquidGlassSlider: View {
    @Binding var value: Double
    let range: ClosedRange<Double>
    var step: Double = 1
    var accent: Color = Brand.action
    var onEditingChanged: ((Bool) -> Void)? = nil

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @State private var isDragging = false
    @State private var hitBoundary = false

    private var span: Double { max(range.upperBound - range.lowerBound, 0.0001) }
    private var fraction: Double {
        min(max((value - range.lowerBound) / span, 0), 1)
    }

    var body: some View {
        let isDark = colorScheme == .dark
        GeometryReader { geo in
            let thumbW: CGFloat = isDragging ? 48 : 38
            let thumbH: CGFloat = isDragging ? 29 : 23
            let trackH: CGFloat = isDragging ? 11 : 7
            let travel = max(geo.size.width - thumbW, 1)
            let thumbX = CGFloat(fraction) * travel

            ZStack(alignment: .leading) {
                Capsule()
                    .fill(isDark ? Brand.lavenderTile : Brand.lavenderLine.opacity(0.82))
                    .overlay {
                        Capsule()
                            .strokeBorder(.white.opacity(isDark ? 0.12 : 0.65), lineWidth: 0.6)
                    }
                    .frame(height: trackH)

                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [accent, Brand.actionAccent],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(width: max(thumbW * 0.5 + thumbX, trackH), height: trackH)

                thumbView(width: thumbW, height: thumbH)
                    .offset(x: thumbX)
            }
            .frame(height: 36)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { drag in
                        if !isDragging {
                            isDragging = true
                            onEditingChanged?(true)
                        }
                        let rawFrac = min(max((drag.location.x - thumbW / 2) / travel, 0), 1)
                        let rawVal = range.lowerBound + Double(rawFrac) * span
                        let stepped: Double = step > 0
                            ? min(max((rawVal / step).rounded() * step, range.lowerBound), range.upperBound)
                            : rawVal
                        if stepped != value {
                            value = stepped
                        }
                        let atEdge = rawFrac <= 0 || rawFrac >= 1
                        if atEdge && !hitBoundary {
                            UISelectionFeedbackGenerator().selectionChanged()
                            hitBoundary = true
                        } else if !atEdge {
                            hitBoundary = false
                        }
                    }
                    .onEnded { _ in
                        isDragging = false
                        hitBoundary = false
                        onEditingChanged?(false)
                    }
            )
            .animation(reduceMotion ? nil : .spring(response: 0.24, dampingFraction: 0.78), value: isDragging)
        }
        .frame(height: 36)
        .accessibilityElement(children: .ignore)
        .accessibilityValue("\(Int(value.rounded()))")
        .accessibilityAdjustableAction { direction in
            let delta = max(step, span / 10)
            switch direction {
            case .increment:
                value = min(range.upperBound, value + delta)
            case .decrement:
                value = max(range.lowerBound, value - delta)
            @unknown default:
                break
            }
        }
    }

    @ViewBuilder
    private func thumbView(width: CGFloat, height: CGFloat) -> some View {
        let isDark = colorScheme == .dark
        let rim = LinearGradient(
            colors: isDark
                ? [.white.opacity(isDragging ? 0.62 : 0.42), Brand.actionAccent.opacity(0.28), .white.opacity(0.12)]
                : [.white, .white.opacity(0.65), Brand.line.opacity(0.45)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        if #available(iOS 26.0, *) {
            let glass: Glass = isDragging
                ? .clear.tint(.white.opacity(isDark ? 0.06 : 0.08)).interactive()
                : .regular.tint((isDark ? Color.white : Color.white).opacity(isDark ? 0.10 : 0.26)).interactive()
            GlassEffectContainer(spacing: 4) {
                Capsule()
                    .fill(Color.clear)
                    .frame(width: width, height: height)
                    .glassEffect(glass, in: Capsule())
                    .overlay {
                        Capsule()
                            .strokeBorder(rim, lineWidth: isDragging ? 1.15 : 0.85)
                    }
                    .shadow(color: (isDark ? Color.black : Color(hex: 0x111317)).opacity(isDragging ? 0.24 : 0.14), radius: isDragging ? 9 : 4, x: 0, y: 2)
            }
        } else {
            Capsule()
                .fill(.ultraThinMaterial)
                .overlay {
                    Capsule().fill(
                        isDark
                            ? Color.white.opacity(isDragging ? 0.08 : 0.16)
                            : Color.white.opacity(isDragging ? 0.18 : 0.45)
                    )
                }
                .overlay {
                    Capsule()
                        .strokeBorder(rim, lineWidth: 1)
                }
                .frame(width: width, height: height)
                .shadow(color: (isDark ? Color.black : Brand.ink).opacity(isDragging ? 0.26 : 0.14), radius: isDragging ? 8 : 4, x: 0, y: 2)
        }
    }
}

/// Interactive Liquid Glass capsule toggle switch with Saffron Gold active glow.
struct LiquidGlassToggle: View {
    @Binding var isOn: Bool
    var accent: Color = Brand.actionAccent

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @State private var isPressing = false

    private let trackW: CGFloat = 52
    private let trackH: CGFloat = 31

    var body: some View {
        let isDark = colorScheme == .dark
        let knobW: CGFloat = isPressing ? 29 : 25
        let knobH: CGFloat = 25
        let travel = trackW - knobW - 6
        let offsetX: CGFloat = isOn ? travel : 0

        ZStack(alignment: .leading) {
            Capsule(style: .continuous)
                .fill(
                    isOn
                        ? AnyShapeStyle(
                            LinearGradient(
                                colors: [Brand.violet, accent],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        : AnyShapeStyle(isDark ? Brand.lavenderTile : Brand.lavenderLine.opacity(0.9))
                )
                .overlay {
                    Capsule(style: .continuous)
                        .strokeBorder(
                            isOn
                                ? .white.opacity(isDark ? 0.28 : 0.45)
                                : (isDark ? .white.opacity(0.14) : Brand.line),
                            lineWidth: 0.85
                        )
                }
                .frame(width: trackW, height: trackH)

            toggleKnob(width: knobW, height: knobH, isDark: isDark)
                .offset(x: 3 + offsetX)
        }
        .frame(width: trackW, height: trackH)
        .contentShape(Capsule())
        .onTapGesture {
            let next = !isOn
            UISelectionFeedbackGenerator().selectionChanged()
            if reduceMotion {
                isOn = next
            } else {
                withAnimation(.spring(response: 0.24, dampingFraction: 0.72)) {
                    isOn = next
                }
            }
        }
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    if !isPressing {
                        withAnimation(reduceMotion ? nil : .spring(response: 0.16, dampingFraction: 0.76)) {
                            isPressing = true
                        }
                    }
                }
                .onEnded { _ in
                    withAnimation(reduceMotion ? nil : .spring(response: 0.22, dampingFraction: 0.78)) {
                        isPressing = false
                    }
                }
        )
        .accessibilityElement(children: .ignore)
        .accessibilityValue(isOn ? "On" : "Off")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction(.default) {
            isOn.toggle()
        }
    }

    @ViewBuilder
    private func toggleKnob(width: CGFloat, height: CGFloat, isDark: Bool) -> some View {
        let rim = LinearGradient(
            colors: [.white, .white.opacity(0.45)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        if #available(iOS 26.0, *) {
            GlassEffectContainer(spacing: 2) {
                Capsule(style: .continuous)
                    .fill(Color.white.opacity(isDark ? 0.28 : 0.72))
                    .frame(width: width, height: height)
                    .glassEffect(
                        .regular.tint(.white.opacity(isDark ? 0.18 : 0.42)).interactive(),
                        in: Capsule()
                    )
                    .overlay {
                        Capsule(style: .continuous)
                            .strokeBorder(rim, lineWidth: 0.8)
                    }
                    .shadow(color: .black.opacity(0.18), radius: 3, y: 1.5)
            }
        } else {
            Capsule(style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay {
                    Capsule(style: .continuous)
                        .fill(Color.white.opacity(isDark ? 0.78 : 0.94))
                }
                .overlay {
                    Capsule(style: .continuous)
                        .strokeBorder(rim, lineWidth: 0.8)
                }
                .frame(width: width, height: height)
                .shadow(color: .black.opacity(0.16), radius: 3, y: 1.5)
        }
    }
}

/// Interactive Liquid Glass 3-way selector for System / Light / Dark appearance.
struct AppearanceGlassPicker: View {
    @Binding var selectionRaw: String
    @Namespace private var glassSelectionNamespace
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let isDark = colorScheme == .dark
        HStack(spacing: 4) {
            ForEach(AppAppearance.allCases) { mode in
                let selected = selectionRaw == mode.rawValue
                Button {
                    guard selectionRaw != mode.rawValue else { return }
                    UISelectionFeedbackGenerator().selectionChanged()
                    if reduceMotion {
                        selectionRaw = mode.rawValue
                    } else {
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.78)) {
                            selectionRaw = mode.rawValue
                        }
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: icon(for: mode))
                            .font(.system(size: 12, weight: .semibold))
                        Text(mode.label)
                            .font(Brand.font(12.5, weight: selected ? .bold : .medium))
                    }
                    .foregroundStyle(
                        selected
                            ? (isDark ? Color(hex: 0xF2BC5E) : Color(hex: 0x151821))
                            : Brand.muted
                    )
                    .frame(maxWidth: .infinity)
                    .frame(height: 34)
                    .background {
                        if selected {
                            Capsule(style: .continuous)
                                .fill(isDark ? Brand.card : .white)
                                .overlay {
                                    Capsule(style: .continuous)
                                        .strokeBorder(
                                            isDark ? Color(hex: 0xF2BC5E).opacity(0.32) : Brand.line.opacity(0.9),
                                            lineWidth: 0.85
                                        )
                                }
                                .matchedGeometryEffect(id: "appearancePill", in: glassSelectionNamespace)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .background(
            Capsule(style: .continuous)
                .fill(Brand.lavenderTile)
                .overlay(
                    Capsule(style: .continuous)
                        .strokeBorder(Brand.line.opacity(0.75), lineWidth: 0.75)
                )
        )
    }

    private func icon(for mode: AppAppearance) -> String {
        switch mode {
        case .system: "circle.lefthalf.filled"
        case .light: "sun.max.fill"
        case .dark: "moon.stars.fill"
        }
    }
}

struct StatusPill: View {
    let label: String
    var fg: Color = Brand.violetDeep
    var bg: Color = Brand.lavenderTile

    var body: some View {
        Text(label)
            .font(Brand.font(11, weight: .semibold))
            .foregroundStyle(fg)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(Capsule().fill(bg))
    }
}

struct NoticeBox: View {
    let icon: String
    var fg: Color = Brand.violetDeep
    var bg: Color = Brand.lavender
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(fg)
                .padding(.top, 2)
            Text(text)
                .font(Brand.font(13))
                .foregroundStyle(fg)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(14)
        .background {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(bg.opacity(0.88))
                .overlay {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(fg.opacity(0.22), lineWidth: 1)
                }
        }
    }
}

// MARK: - High-Performance Cached Image Pipeline (WebP/AVIF + Pre-decoding)

private final class ImageCacheBox: @unchecked Sendable {
    let storage: NSCache<NSString, UIImage> = {
        let c = NSCache<NSString, UIImage>()
        c.countLimit = 240
        c.totalCostLimit = 64 * 1024 * 1024
        return c
    }()
}

actor ImagePipeline {
    static let shared = ImagePipeline()

    private static let memoryCache = ImageCacheBox()

    private let session: URLSession = {
        let cfg = URLSessionConfiguration.default
        cfg.urlCache = URLCache(
            memoryCapacity: 24 * 1024 * 1024,
            diskCapacity: 200 * 1024 * 1024,
            diskPath: "vr_image_cache"
        )
        cfg.requestCachePolicy = .returnCacheDataElseLoad
        cfg.timeoutIntervalForRequest = 12
        cfg.timeoutIntervalForResource = 25
        cfg.httpMaximumConnectionsPerHost = 8
        cfg.httpAdditionalHeaders = [
            "Accept": "image/avif,image/webp,image/png,image/jpeg,*/*",
            "Accept-Encoding": "br, gzip, deflate",
        ]
        return URLSession(configuration: cfg)
    }()

    private var inFlight: [String: Task<UIImage?, Never>] = [:]

    nonisolated func cached(_ urlString: String?) -> UIImage? {
        guard let urlString, !urlString.isEmpty else { return nil }
        return Self.memoryCache.storage.object(forKey: urlString as NSString)
    }

    func load(_ urlString: String?) async -> UIImage? {
        guard let urlString, !urlString.isEmpty, let url = URL(string: urlString) else {
            return nil
        }
        if let hit = Self.memoryCache.storage.object(forKey: urlString as NSString) {
            return hit
        }
        if let existing = inFlight[urlString] {
            return await existing.value
        }

        let task = Task<UIImage?, Never> { [session] in
            var req = URLRequest(url: url)
            req.cachePolicy = .returnCacheDataElseLoad
            req.setValue("image/avif,image/webp,image/png,image/jpeg,*/*", forHTTPHeaderField: "Accept")
            guard let (data, resp) = try? await session.data(for: req) else { return nil }
            if let http = resp as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
                return nil
            }
            return await Task.detached(priority: .utility) {
                guard let source = CGImageSourceCreateWithData(data as CFData, nil) else {
                    return UIImage(data: data)?.preparingForDisplay()
                }
                let options: [CFString: Any] = [
                    kCGImageSourceCreateThumbnailFromImageAlways: true,
                    kCGImageSourceCreateThumbnailWithTransform: true,
                    kCGImageSourceThumbnailMaxPixelSize: 1_600,
                    kCGImageSourceShouldCacheImmediately: true,
                ]
                guard let thumbnail = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
                    return UIImage(data: data)?.preparingForDisplay()
                }
                let decoded = UIImage(cgImage: thumbnail)
                return decoded.preparingForDisplay() ?? decoded
            }.value
        }

        inFlight[urlString] = task
        let image = await task.value
        inFlight.removeValue(forKey: urlString)
        if let image {
            let cost = Int(image.size.width * image.size.height * image.scale * image.scale * 4)
            Self.memoryCache.storage.setObject(image, forKey: urlString as NSString, cost: max(1, cost))
        }
        return image
    }

    nonisolated func prefetch(_ urlStrings: [String?]) {
        var seen = Set<String>()
        let valid = urlStrings.compactMap { $0 }
            .filter { !$0.isEmpty && seen.insert($0).inserted }
        guard !valid.isEmpty else { return }
        Task(priority: .utility) {
            let urls = Array(valid.prefix(9))
            for start in stride(from: 0, to: urls.count, by: 3) {
                let end = min(start + 3, urls.count)
                let batch = Array(urls[start..<end])
                await withTaskGroup(of: Void.self) { group in
                    for url in batch {
                        group.addTask {
                            _ = await self.load(url)
                        }
                    }
                }
            }
        }
    }
}

struct AsyncImageBox: View {
    let urlString: String?
    var contentMode: ContentMode = .fill
    var placeholderIcon: String = "photo"
    var tint: Color = Brand.lilac

    @State private var loaded: UIImage?
    @State private var failed = false

    init(urlString: String?, contentMode: ContentMode = .fill, placeholderIcon: String = "photo", tint: Color = Brand.lilac) {
        self.urlString = urlString
        self.contentMode = contentMode
        self.placeholderIcon = placeholderIcon
        self.tint = tint
        _loaded = State(initialValue: ImagePipeline.shared.cached(urlString))
    }

    var body: some View {
        Group {
            if let img = loaded ?? ImagePipeline.shared.cached(urlString) {
                if contentMode == .fill {
                    Color.clear
                        .overlay {
                            Image(uiImage: img)
                                .resizable()
                                .scaledToFill()
                        }
                        .clipped()
                } else {
                    Image(uiImage: img)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                }
            } else if urlString == nil || urlString?.isEmpty == true || failed {
                fallbackBox
            } else {
                Brand.lavenderTile.opacity(0.55)
            }
        }
        .task(id: urlString) {
            guard let urlString, !urlString.isEmpty else { return }
            if let hit = ImagePipeline.shared.cached(urlString) {
                loaded = hit
                return
            }
            failed = false
            if let img = await ImagePipeline.shared.load(urlString) {
                if !Task.isCancelled {
                    loaded = img
                }
            } else if !Task.isCancelled {
                failed = true
            }
        }
    }

    private var fallbackBox: some View {
        ZStack {
            Brand.lavenderTile.opacity(0.6)
            Circle()
                .fill(Brand.card)
                .frame(width: 40, height: 40)
            Image(systemName: placeholderIcon)
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(tint)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// Studio-clean image well for product cards. Uses a light studio pad so white-background
/// product cutouts remain seamless in both Light and Obsidian Dark Mode without box gaps.
struct ProductImageWell: View {
    @Environment(\.colorScheme) private var colorScheme
    let urlString: String?
    let height: CGFloat
    var placeholderIcon: String = "bag"
    var tint: Color = Brand.lilac
    var cornerRadius: CGFloat = 12

    var body: some View {
        let studioFill: Color = colorScheme == .dark ? Color(hex: 0xF3F2EE) : .white
        let innerPad: CGFloat = height <= 72 ? 4 : 6
        ZStack {
            studioFill
            AsyncImageBox(
                urlString: urlString,
                contentMode: .fit,
                placeholderIcon: placeholderIcon,
                tint: tint
            )
            .padding(innerPad)
        }
        .frame(maxWidth: .infinity)
        .frame(height: height)
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .strokeBorder(
                    colorScheme == .dark ? .white.opacity(0.14) : Brand.line.opacity(0.75),
                    lineWidth: 0.75
                )
        }
    }
}

struct EmptyStateView: View {
    let icon: String
    let title: String
    var message: String = ""
    var actionLabel: String? = nil
    var buddy: PixelBuddyKind? = nil
    var action: (() -> Void)? = nil

    private var resolvedBuddy: PixelBuddyKind? {
        if let buddy { return buddy }
        switch icon {
        case "cart": return .cartBuddy
        case "fork.knife": return .pizzaBuddy
        case "magnifyingglass", "shippingbox", "heart", "heart.slash", "bell": return .searchBuddy
        default: return nil
        }
    }

    var body: some View {
        VStack(spacing: 14) {
            ZStack {
                Circle().fill(Brand.lavenderTile).frame(width: 86, height: 86)
                if let kind = resolvedBuddy {
                    PixelBuddyView(kind: kind, size: 52)
                } else {
                    Image(systemName: icon)
                        .font(.system(size: 36, weight: .medium))
                        .foregroundStyle(Brand.violet)
                }
            }
            .liquidGlass(cornerRadius: 43, tint: Brand.lavender, tintOpacity: 0.3)
            Text(title)
                .font(Brand.font(18, weight: .bold))
                .foregroundStyle(Brand.ink)
                .multilineTextAlignment(.center)
            if !message.isEmpty {
                Text(message)
                    .font(Brand.font(13.5))
                    .foregroundStyle(Brand.muted)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
            }
            if let actionLabel, let action {
                Button(actionLabel, action: action)
                    .font(Brand.font(14, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 26)
                    .padding(.vertical, 12)
                    .background(Capsule().fill(Brand.buttonGradient))
                    .padding(.top, 4)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(28)
    }
}

struct ErrorStateView: View {
    let error: Error
    var title: String = "Something went wrong"
    let onRetry: () -> Void

    var body: some View {
        EmptyStateView(
            icon: isOfflineError(error) ? "wifi.slash" : "exclamationmark.triangle",
            title: title,
            message: apiMessage(error),
            actionLabel: "Retry",
            action: onRetry
        )
    }
}

// MARK: - Stars

struct StarRow: View {
    let value: Int
    var size: CGFloat = 14

    var body: some View {
        HStack(spacing: 2) {
            ForEach(1...5, id: \.self) { i in
                Image(systemName: i <= value ? "star.fill" : "star")
                    .font(.system(size: size))
                    .foregroundStyle(i <= value ? Color(hex: 0xF59E0B) : Brand.lavenderLine)
            }
        }
    }
}

struct StarPicker: View {
    @Binding var value: Int
    private let words = ["", "Terrible", "Poor", "Okay", "Good", "Excellent"]

    var body: some View {
        VStack(spacing: 6) {
            HStack(spacing: 10) {
                ForEach(1...5, id: \.self) { i in
                    Button {
                        withAnimation(.spring(response: 0.25)) { value = i }
                    } label: {
                        Image(systemName: i <= value ? "star.fill" : "star")
                            .font(.system(size: 34))
                            .foregroundStyle(i <= value ? Color(hex: 0xF59E0B) : Brand.lavenderLine)
                            .scaleEffect(i <= value ? 1.08 : 1.0)
                    }
                }
            }
            Text(value == 0 ? "Tap a star to rate" : words[min(value, 5)])
                .font(Brand.font(13, weight: value == 0 ? .regular : .semibold))
                .foregroundStyle(value == 0 ? Brand.muted : Brand.ink)
        }
    }
}

// MARK: - Product Cards

struct ProductCardView: View {
    let product: ProductModel
    var ribbon: String? = nil
    var width: CGFloat? = 160
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 4) {
                ZStack {
                    ProductImageWell(urlString: product.imageUrl, height: 122)

                    HStack(alignment: .top) {
                        if product.discountPercent > 0 {
                            Text("\(product.discountPercent)% OFF")
                                .font(Brand.font(9.5, weight: .bold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3.5)
                                .background(Capsule().fill(Brand.deal))
                        } else if let ribbon {
                            Text(ribbon)
                                .font(Brand.font(9.5, weight: .bold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3.5)
                                .background(Capsule().fill(Brand.violet))
                        }
                        Spacer(minLength: 0)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .padding(7)
                }
                .padding(.bottom, 3)

                if let brand = product.brandName, !brand.isEmpty {
                    Text(brand)
                        .font(Brand.font(10.5, weight: .medium))
                        .foregroundStyle(Brand.muted)
                        .lineLimit(1)
                }

                Text(product.name)
                    .font(Brand.font(12.5, weight: .semibold))
                    .foregroundStyle(Brand.ink)
                    .lineSpacing(1.5)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)

                if product.reviewCount > 0 {
                    HStack(spacing: 3) {
                        Image(systemName: "star.fill")
                            .font(.system(size: 10))
                            .foregroundStyle(Color(hex: 0xF59E0B))
                        Text(String(format: "%.1f", product.ratingAvg))
                            .font(Brand.font(10.5, weight: .semibold))
                            .foregroundStyle(Brand.inkSoft)
                        Text("(\(product.reviewCount))")
                            .font(Brand.font(10))
                            .foregroundStyle(Brand.faint)
                    }
                }

                Spacer(minLength: 0)

                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    Text(rupees(product.sellingPrice))
                        .font(Brand.font(14.5, weight: .bold))
                        .foregroundStyle(Brand.ink)
                        .contentTransition(.numericText())
                    if product.discountPercent > 0 {
                        Text(rupees(product.mrp))
                            .font(Brand.font(11))
                            .foregroundStyle(Brand.faint)
                            .strikethrough()
                    }
                }
            }
            .padding(10)
            .frame(width: width, height: 246, alignment: .topLeading)
            .liquidGlassCard(cornerRadius: 16, tint: .white, tintOpacity: 0.96)
        }
        .buttonStyle(SpringPressStyle())
        .contextMenu {
            Button(action: onTap) {
                Label("View product", systemImage: "bag")
            }
            ShareLink(item: URL(string: "https://valleyrush.shop/products/\(product.id)")!) {
                Label("Share", systemImage: "square.and.arrow.up")
            }
        }
        .overlay(alignment: .topTrailing) {
            WishlistCornerButton(productId: product.id)
                .padding(16)
        }
    }
}

private struct WishlistCornerButton: View {
    @EnvironmentObject private var wishlistStore: WishlistState
    let productId: Int
    @State private var busy = false

    private var wished: Bool {
        wishlistStore.ids.contains(productId)
    }

    var body: some View {
        Button {
            guard !busy else { return }
            busy = true
            UISelectionFeedbackGenerator().selectionChanged()
            Task {
                defer { busy = false }
                await wishlistStore.toggleHandler?(productId)
            }
        } label: {
            Image(systemName: wished ? "heart.fill" : "heart")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(wished ? Brand.deal : Brand.inkSoft)
                .frame(width: 28, height: 28)
                .background(
                    Circle()
                        .fill(Brand.card.opacity(0.92))
                        .overlay(Circle().strokeBorder(Brand.line, lineWidth: 0.8))
                )
                .symbolEffect(.bounce, value: wished)
        }
        .buttonStyle(SpringPressStyle(scale: 0.96))
        .accessibilityLabel(wished ? "Remove from wishlist" : "Add to wishlist")
    }
}

struct WideProductCardView: View {
    let product: ProductModel
    var rank: Int? = nil
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 12) {
                if let rank {
                    Text("#\(rank)")
                        .font(Brand.font(15, weight: .heavy))
                        .foregroundStyle(Brand.violet)
                        .frame(width: 28)
                }
                ProductImageWell(urlString: product.imageUrl, height: 88, cornerRadius: 12)
                    .frame(width: 88, height: 88)
                VStack(alignment: .leading, spacing: 4) {
                    if let brand = product.brandName, !brand.isEmpty {
                        Text(brand).font(Brand.font(10.5, weight: .medium)).foregroundStyle(Brand.muted)
                    }
                    Text(product.name)
                        .font(Brand.font(13.5, weight: .semibold))
                        .foregroundStyle(Brand.ink)
                        .lineSpacing(1.5)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                    HStack(spacing: 6) {
                        Text(rupees(product.sellingPrice))
                            .font(Brand.font(15, weight: .bold))
                            .foregroundStyle(Brand.ink)
                        if product.discountPercent > 0 {
                            Text(rupees(product.mrp))
                                .font(Brand.font(11.5))
                                .foregroundStyle(Brand.faint)
                                .strikethrough()
                            Text("\(product.discountPercent)% off")
                                .font(Brand.font(11, weight: .semibold))
                                .foregroundStyle(Brand.success)
                        }
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(10)
            .liquidGlassCard(cornerRadius: 16, tint: .white, tintOpacity: 0.96)
        }
        .buttonStyle(SpringPressStyle())
        .contextMenu {
            Button(action: onTap) {
                Label("View product", systemImage: "bag")
            }
            ShareLink(item: URL(string: "https://valleyrush.shop/products/\(product.id)")!) {
                Label("Share", systemImage: "square.and.arrow.up")
            }
        }
    }
}

struct MiniProductCardView: View {
    let product: ProductModel
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 4) {
                ProductImageWell(urlString: product.imageUrl, height: 86, cornerRadius: 10)
                Text(product.name)
                    .font(Brand.font(11.5, weight: .semibold))
                    .foregroundStyle(Brand.ink)
                    .lineSpacing(1)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                Text(rupees(product.sellingPrice))
                    .font(Brand.font(13, weight: .bold))
                    .foregroundStyle(Brand.ink)
            }
            .padding(8)
            .frame(height: 178, alignment: .topLeading)
            .liquidGlassCard(cornerRadius: 14, tint: .white, tintOpacity: 0.96)
        }
        .buttonStyle(SpringPressStyle())
        .contextMenu {
            Button(action: onTap) {
                Label("View product", systemImage: "bag")
            }
            ShareLink(item: URL(string: "https://valleyrush.shop/products/\(product.id)")!) {
                Label("Share", systemImage: "square.and.arrow.up")
            }
        }
    }
}

func categorySymbol(for name: String) -> String {
    let n = name.lowercased()
    if n.contains("audio") || n.contains("video") || n.contains("headphone") || n.contains("earbud") || n.contains("speaker") {
        return "headphones"
    }
    if n.contains("phone") || n.contains("mobile") || n.contains("laptop") || n.contains("computer") || n.contains("electr") || n.contains("tech") {
        return "cpu"
    }
    if n.contains("cloth") || n.contains("fashion") || n.contains("wear") || n.contains("apparel") || n.contains("shoe") || n.contains("foot") {
        return "tshirt.fill"
    }
    if n.contains("snack") || n.contains("munch") || n.contains("chip") || n.contains("namkeen") {
        return "popcorn.fill"
    }
    if n.contains("drink") || n.contains("bever") || n.contains("tea") || n.contains("coffee") || n.contains("kahwa") || n.contains("juice") || n.contains("dairy") || n.contains("milk") {
        return "cup.and.saucer.fill"
    }
    if n.contains("clean") || n.contains("laundry") || n.contains("detergent") || n.contains("household") {
        return "hands.sparkles.fill"
    }
    if n.contains("bath") || n.contains("body") || n.contains("soap") || n.contains("skin") || n.contains("wash") {
        return "drop.fill"
    }
    if n.contains("beauty") || n.contains("cosmetic") || n.contains("groom") || n.contains("fragrance") {
        return "sparkles"
    }
    if n.contains("fruit") || n.contains("veg") || n.contains("produce") || n.contains("fresh") {
        return "carrot.fill"
    }
    if n.contains("bakery") || n.contains("sweet") || n.contains("cake") || n.contains("biscuit") || n.contains("chocolate") {
        return "birthday.cake.fill"
    }
    if n.contains("meat") || n.contains("chicken") || n.contains("fish") || n.contains("egg") {
        return "flame.fill"
    }
    if n.contains("frozen") || n.contains("ice") {
        return "snowflake"
    }
    if n.contains("grocer") || n.contains("kitchen") || n.contains("pantry") || n.contains("staple") || n.contains("spice") || n.contains("rice") || n.contains("atta") {
        return "basket.fill"
    }
    if n.contains("health") || n.contains("pharma") || n.contains("med") {
        return "cross.case.fill"
    }
    if n.contains("baby") || n.contains("kid") || n.contains("toy") {
        return "teddybear.fill"
    }
    if n.contains("pet") {
        return "pawprint.fill"
    }
    if n.contains("home") || n.contains("living") || n.contains("decor") {
        return "house.fill"
    }
    if n.contains("book") || n.contains("station") || n.contains("office") {
        return "book.fill"
    }
    if n.contains("sport") || n.contains("fitness") || n.contains("gym") {
        return "figure.run"
    }
    return "square.grid.2x2.fill"
}

struct CategoryGlyph: View {
    let category: CategoryModel
    var size: CGFloat = 24

    var body: some View {
        Image(systemName: categorySymbol(for: category.name))
            .font(.system(size: size * 0.88, weight: .semibold))
            .symbolRenderingMode(.hierarchical)
            .foregroundStyle(Brand.actionAccent)
    }
}

struct AuthRequiredSheet: View {
    let actionText: String
    let onSignIn: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "lock.shield.fill")
                .font(.system(size: 40))
                .foregroundStyle(Brand.violet)
                .padding(.top, 8)
            Text("Sign in to \(actionText)")
                .font(Brand.font(18, weight: .bold))
                .foregroundStyle(Brand.ink)
                .multilineTextAlignment(.center)
            Text("Create a free account or sign in to shop and place orders.")
                .font(Brand.font(13.5))
                .foregroundStyle(Brand.muted)
                .multilineTextAlignment(.center)
            GradientButton(label: "Sign in") {
                dismiss()
                onSignIn()
            }
            Button("Keep browsing") { dismiss() }
                .font(Brand.font(14, weight: .semibold))
                .foregroundStyle(Brand.muted)
        }
        .padding(24)
        .presentationDetents([.height(310)])
        .presentationDragIndicator(.visible)
    }
}

// MARK: - Loading Cards & Reimagined Full-Screen Loading

struct ProductCardSkeleton: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Brand.lavenderTile)
                .frame(height: 122)
                .shimmer()

            RoundedRectangle(cornerRadius: 5, style: .continuous)
                .fill(Brand.lavenderTile)
                .frame(width: 56, height: 9)
                .shimmer()

            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(Brand.lavenderTile)
                .frame(height: 12)
                .shimmer()

            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(Brand.lavenderTile)
                .frame(width: 104, height: 12)
                .shimmer()

            Spacer(minLength: 0)

            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(Brand.lavenderTile)
                .frame(width: 68, height: 15)
                .shimmer()
        }
        .padding(10)
        .frame(maxWidth: .infinity)
        .frame(height: 246, alignment: .topLeading)
        .liquidGlassCard(cornerRadius: 16, tint: .white, tintOpacity: 0.96)
    }
}

struct ProductGridSkeleton: View {
    var count: Int = 6

    var body: some View {
        ScrollView(showsIndicators: false) {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                ForEach(0..<max(count, 2), id: \.self) { _ in
                    ProductCardSkeleton()
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 10)
            .padding(.bottom, 96)
        }
    }
}

enum TabScreenLoadingKind: Equatable {
    case grocery
    case food
    case categories
    case cart

    var title: String {
        switch self {
        case .grocery: "Curating today's aisles"
        case .food: "Firing up the kitchens"
        case .categories: "Organizing every shelf"
        case .cart: "Preparing your basket"
        }
    }

    var subtitles: [String] {
        switch self {
        case .grocery:
            [
                "Picking freshest items nearby",
                "Checking live stock & local deals",
                "Almost ready to shop"
            ]
        case .food:
            [
                "Finding open kitchens near you",
                "Loading chef specials & combos",
                "Plating up the menu"
            ]
        case .categories:
            [
                "Organizing departments & aisles",
                "Preloading top local picks",
                "Just a moment"
            ]
        case .cart:
            [
                "Syncing quantities & savings",
                "Calculating live delivery rates",
                "Ready in a moment"
            ]
        }
    }

    var icon: String {
        switch self {
        case .grocery: "basket.fill"
        case .food: "fork.knife"
        case .categories: "square.grid.2x2.fill"
        case .cart: "cart.fill"
        }
    }

    var accent: Color {
        switch self {
        case .grocery: Brand.actionAccent
        case .food: Food.ember
        case .categories: Brand.violet
        case .cart: Brand.actionAccent
        }
    }
}

struct TabScreenLoadingPreferenceKey: PreferenceKey {
    static let defaultValue: TabScreenLoadingKind? = nil

    static func reduce(value: inout TabScreenLoadingKind?, nextValue: () -> TabScreenLoadingKind?) {
        if let next = nextValue() { value = next }
    }
}

struct FullScreenLoadingView: View {
    let icon: String
    let title: String
    var subtitles: [String] = ["Just a moment…"]
    var accent: Color = Brand.actionAccent
    var background: Color = Brand.surface
    var tiltDegrees: Double = 0

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @State private var pulse = false
    @State private var orbitSpin = false
    @State private var counterSpin = false
    @State private var barSweep = false
    @State private var entered = false
    @State private var subtitleIndex = 0

    private var activeSubtitle: String {
        guard !subtitles.isEmpty else { return "" }
        return subtitles[subtitleIndex % subtitles.count]
    }

    var body: some View {
        let isDark = colorScheme == .dark
        let emblemFill: LinearGradient = isDark
            ? LinearGradient(colors: [Color(hex: 0x1E212B), Color(hex: 0x13151C)], startPoint: .topLeading, endPoint: .bottomTrailing)
            : LinearGradient(colors: [.white, Color(hex: 0xFAF8F3)], startPoint: .topLeading, endPoint: .bottomTrailing)
        let rimGradient = LinearGradient(
            colors: isDark
                ? [.white.opacity(0.24), accent.opacity(0.45), .white.opacity(0.06)]
                : [.white, accent.opacity(0.32), Brand.line],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )

        VStack(spacing: 0) {
            Spacer(minLength: 0)

            VStack(spacing: 22) {
                // Dead-center locked concentric kinetic emblem (zero glass-layer anchor offset)
                ZStack {
                    // Ambient radial luminescence
                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [accent.opacity(isDark ? 0.24 : 0.16), accent.opacity(0.02), .clear],
                                center: .center,
                                startRadius: 18,
                                endRadius: 68
                            )
                        )
                        .frame(width: 136, height: 136)
                        .scaleEffect(pulse ? 1.07 : 0.94)

                    // Outer track + sweeping primary arc
                    Circle()
                        .strokeBorder(accent.opacity(isDark ? 0.16 : 0.12), lineWidth: 1.5)
                        .frame(width: 98, height: 98)

                    Circle()
                        .trim(from: 0.0, to: 0.30)
                        .stroke(
                            AngularGradient(
                                colors: [accent.opacity(0.0), accent.opacity(0.95)],
                                center: .center,
                                startAngle: .degrees(0),
                                endAngle: .degrees(108)
                            ),
                            style: StrokeStyle(lineWidth: 2.4, lineCap: .round)
                        )
                        .frame(width: 98, height: 98)
                        .rotationEffect(.degrees(orbitSpin ? 360 : 0))

                    // Counter-rotating inner precision arc
                    Circle()
                        .trim(from: 0.0, to: 0.22)
                        .stroke(
                            accent.opacity(0.42),
                            style: StrokeStyle(lineWidth: 1.4, lineCap: .round)
                        )
                        .frame(width: 78, height: 78)
                        .rotationEffect(.degrees(counterSpin ? -360 : 0))

                    // Pure SwiftUI frosted monogram emblem (mathematically centered, no pet, no offset)
                    ZStack {
                        Circle()
                            .fill(emblemFill)
                            .overlay(Circle().strokeBorder(rimGradient, lineWidth: 1))
                            .shadow(color: accent.opacity(isDark ? 0.22 : 0.12), radius: 14, x: 0, y: 6)

                        Image(systemName: icon)
                            .font(.system(size: 23, weight: .semibold))
                            .symbolRenderingMode(.hierarchical)
                            .foregroundStyle(accent)
                            .rotationEffect(.degrees(pulse ? tiltDegrees : 0))
                            .scaleEffect(pulse ? 1.05 : 0.96)
                    }
                    .frame(width: 62, height: 62)
                }
                .frame(width: 136, height: 136, alignment: .center)
                .allowsHitTesting(false)

                VStack(spacing: 6) {
                    Text(title)
                        .font(Brand.font(18.5, weight: .heavy))
                        .foregroundStyle(Brand.ink)
                        .multilineTextAlignment(.center)

                    if !activeSubtitle.isEmpty {
                        Text(activeSubtitle)
                            .id(subtitleIndex)
                            .font(Brand.font(13, weight: .medium))
                            .foregroundStyle(Brand.muted)
                            .multilineTextAlignment(.center)
                            .transition(
                                reduceMotion
                                    ? .opacity
                                    : .asymmetric(
                                        insertion: .move(edge: .bottom).combined(with: .opacity),
                                        removal: .move(edge: .top).combined(with: .opacity)
                                    )
                            )
                    }
                }
                .padding(.horizontal, 28)

                // Ultra-clean calibrated progress bar
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Brand.lavenderTile)
                        .frame(width: 112, height: 4)
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [accent.opacity(0.25), accent, accent.opacity(0.25)],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: 44, height: 4)
                        .offset(x: reduceMotion ? 34 : (barSweep ? 68 : 0))
                }
                .clipShape(Capsule())
                .padding(.top, 2)
            }
            .opacity(entered ? 1 : 0)
            .offset(y: entered ? 0 : 8)

            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(background.ignoresSafeArea())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue("Loading")
        .onAppear {
            if reduceMotion {
                entered = true
            } else {
                withAnimation(.spring(response: 0.42, dampingFraction: 0.84)) {
                    entered = true
                }
                withAnimation(.easeInOut(duration: 1.45).repeatForever(autoreverses: true)) {
                    pulse = true
                }
                withAnimation(.linear(duration: 1.15).repeatForever(autoreverses: false)) {
                    orbitSpin = true
                }
                withAnimation(.linear(duration: 1.85).repeatForever(autoreverses: false)) {
                    counterSpin = true
                }
                withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) {
                    barSweep = true
                }
            }
        }
        .onDisappear {
            pulse = false
            orbitSpin = false
            counterSpin = false
            barSweep = false
            entered = false
        }
        .task(id: subtitles) {
            guard !reduceMotion, subtitles.count > 1 else { return }
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(1650))
                guard !Task.isCancelled else { return }
                withAnimation(.easeInOut(duration: 0.28)) {
                    subtitleIndex = (subtitleIndex + 1) % subtitles.count
                }
            }
        }
    }
}

struct FullScreenTabLoadingView: View {
    let kind: TabScreenLoadingKind

    private var iconTilt: Double {
        switch kind {
        case .food: 5
        case .categories: -4
        case .grocery, .cart: 0
        }
    }

    var body: some View {
        FullScreenLoadingView(
            icon: kind.icon,
            title: kind.title,
            subtitles: kind.subtitles,
            accent: kind.accent,
            background: kind == .food ? Food.cream : Brand.surface,
            tiltDegrees: iconTilt
        )
    }
}

struct GroceryHomeSkeleton: View {
    var body: some View {
        Color.clear
            .frame(height: 1)
            .preference(key: TabScreenLoadingPreferenceKey.self, value: .grocery)
    }
}

struct FoodHomeSkeleton: View {
    var body: some View {
        Color.clear
            .frame(height: 1)
            .preference(key: TabScreenLoadingPreferenceKey.self, value: .food)
    }
}

struct CategoriesSkeleton: View {
    var body: some View {
        Color.clear
            .frame(height: 1)
            .preference(key: TabScreenLoadingPreferenceKey.self, value: .categories)
    }
}

struct ProductDetailSkeleton: View {
    var body: some View {
        FullScreenLoadingView(
            icon: "bag.fill",
            title: "Inspecting this pick",
            subtitles: [
                "Loading studio photos",
                "Checking sellers & availability",
                "Grabbing the best price"
            ],
            accent: Brand.actionAccent,
            background: Brand.page
        )
    }
}

struct CartSkeleton: View {
    var body: some View {
        Color.clear
            .frame(height: 1)
            .preference(key: TabScreenLoadingPreferenceKey.self, value: .cart)
    }
}

struct OrdersListSkeleton: View {
    var body: some View {
        FullScreenLoadingView(
            icon: "shippingbox.fill",
            title: "Pulling up your orders",
            subtitles: [
                "Checking live delivery status",
                "Loading receipts & items",
                "Nearly there"
            ],
            accent: Brand.actionAccent,
            background: Brand.page
        )
    }
}

struct RestaurantSkeleton: View {
    var body: some View {
        FullScreenLoadingView(
            icon: "fork.knife",
            title: "Opening kitchen menu",
            subtitles: [
                "Prepping dishes & sizes",
                "Loading combos & complimentary extras",
                "Almost ready to order"
            ],
            accent: Food.ember,
            background: Food.cream,
            tiltDegrees: 5
        )
    }
}

struct SimpleListSkeleton: View {
    var rows: Int = 5
    var tint: Color = Brand.lavender

    var body: some View {
        let isFood = tint == Food.peach
        FullScreenLoadingView(
            icon: isFood ? "fork.knife" : "sparkles",
            title: isFood ? "Searching nearby kitchens" : "Fetching your details",
            subtitles: isFood
                ? ["Matching hot dishes & restaurants", "Checking open kitchens", "Almost ready"]
                : ["Syncing latest updates", "Just a moment…"],
            accent: isFood ? Food.ember : Brand.actionAccent,
            background: isFood ? Food.cream : Brand.page,
            tiltDegrees: isFood ? 5 : 0
        )
    }
}

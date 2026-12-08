import SwiftUI

private struct OnboardingSlide: Identifiable {
    let id = UUID()
    let buddy: PixelBuddyKind
    let title: String
    let body: String
}

private let onboardingSlides = [
    OnboardingSlide(
        buddy: .cartBuddy,
        title: "Many sellers, one app",
        body: "Every product is offered by multiple shops. Compare prices and pick the seller you trust."
    ),
    OnboardingSlide(
        buddy: .searchBuddy,
        title: "Find it fast",
        body: "Search across everything and filter by brand, price, rating and discount. Grab the daily deals."
    ),
    OnboardingSlide(
        buddy: .scooterBuddy,
        title: "Order & track with ease",
        body: "Pay by UPI, card or cash on delivery, then track every order from placed to delivered."
    ),
]

struct OnboardingView: View {
    @EnvironmentObject private var appState: AppState
    @State private var page = 0

    private func finish() {
        UserDefaults.standard.set(true, forKey: AppState.onboardingSeenKey)
        appState.route = .login
    }

    var body: some View {
        let isLast = page == onboardingSlides.count - 1
        ZStack {
            AmbientMeshBackdrop(style: .groceryGlow)
                .ignoresSafeArea()

            VStack(spacing: 0) {
                HStack {
                    Spacer()
                    Button("Skip") { finish() }
                        .font(Brand.font(14, weight: .semibold))
                        .foregroundStyle(Brand.muted)
                        .padding(.horizontal, 20)
                        .padding(.top, 12)
                }

                TabView(selection: $page) {
                    ForEach(Array(onboardingSlides.enumerated()), id: \.offset) { idx, slide in
                        VStack(spacing: 20) {
                            ZStack {
                                Circle()
                                    .fill(Brand.lavender)
                                    .frame(width: 138, height: 138)
                                PixelBuddyView(kind: slide.buddy, size: 84)
                            }
                            .liquidGlass(cornerRadius: 69, tint: Brand.lavender, tintOpacity: 0.4)
                            .scaleEffect(idx == page ? 1.0 : 0.92)
                            .animation(.interpolatingSpring(mass: 0.78, stiffness: 380, damping: 28), value: page)
                            .padding(.bottom, 16)

                            Text(slide.title)
                                .font(Brand.font(24, weight: .heavy))
                                .foregroundStyle(Brand.ink)
                                .multilineTextAlignment(.center)

                            Text(slide.body)
                                .font(Brand.font(15))
                                .foregroundStyle(Brand.muted)
                                .multilineTextAlignment(.center)
                                .lineSpacing(4)
                        }
                        .padding(.horizontal, 32)
                        .tag(idx)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))

                HStack(spacing: 6) {
                    ForEach(0..<onboardingSlides.count, id: \.self) { i in
                        Capsule()
                            .fill(i == page ? Brand.violet : Brand.line)
                            .frame(width: i == page ? 22 : 8, height: 8)
                            .animation(.spring(response: 0.25), value: page)
                    }
                }
                .padding(.bottom, 28)

                GradientButton(label: isLast ? "Get Started" : "Next") {
                    if isLast {
                        finish()
                    } else {
                        withAnimation(.interpolatingSpring(mass: 0.8, stiffness: 380, damping: 30)) { page += 1 }
                    }
                }
                .padding(.horizontal, 32)
                .padding(.bottom, 28)
            }
        }
    }
}

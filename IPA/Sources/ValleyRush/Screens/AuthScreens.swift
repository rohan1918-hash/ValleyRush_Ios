import SwiftUI

struct AuthHeaderView<Trailing: View>: View {
    let title: String
    let subtitle: String
    @ViewBuilder var trailing: Trailing

    init(
        title: String,
        subtitle: String,
        @ViewBuilder trailing: () -> Trailing = { EmptyView() }
    ) {
        self.title = title
        self.subtitle = subtitle
        self.trailing = trailing()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center) {
                VrLogo(height: 24, onDark: true)
                Spacer()
                trailing
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(Brand.font(24, weight: .heavy))
                    .foregroundStyle(.white)
                Text(subtitle)
                    .font(Brand.font(13))
                    .foregroundStyle(Color.white.opacity(0.76))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 20)
        .padding(.top, 16)
        .padding(.bottom, 24)
        .background {
            Brand.heroGradient
                .clipShape(
                    UnevenRoundedRectangle(
                        topLeadingRadius: 0,
                        bottomLeadingRadius: 28,
                        bottomTrailingRadius: 28,
                        topTrailingRadius: 0,
                        style: .continuous
                    )
                )
                .ignoresSafeArea(edges: .top)
        }
    }
}

struct GlassInputField: View {
    let icon: String
    let placeholder: String
    @Binding var text: String
    var isSecure: Bool = false
    var showToggle: Bool = false
    var keyboard: UIKeyboardType = .default
    var capitalization: TextInputAutocapitalization = .never
    var prefixText: String? = nil

    @State private var revealed = false
    @FocusState private var isFocused: Bool

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 15.5, weight: isFocused ? .semibold : .regular))
                .foregroundStyle(isFocused ? Brand.actionAccent : Brand.muted)
                .frame(width: 20)
            if let prefixText {
                Text(prefixText)
                    .font(Brand.font(14.5, weight: .semibold))
                    .foregroundStyle(Brand.ink)
                Divider().frame(height: 18)
            }
            if isSecure && !revealed {
                SecureField("", text: $text, prompt: Text(placeholder).foregroundStyle(Brand.muted))
                    .font(Brand.font(14.5))
                    .foregroundStyle(Brand.ink)
                    .tint(Brand.actionAccent)
                    .textInputAutocapitalization(.never)
                    .focused($isFocused)
            } else {
                TextField("", text: $text, prompt: Text(placeholder).foregroundStyle(Brand.muted))
                    .font(Brand.font(14.5))
                    .foregroundStyle(Brand.ink)
                    .tint(Brand.actionAccent)
                    .keyboardType(keyboard)
                    .textInputAutocapitalization(capitalization)
                    .autocorrectionDisabled()
                    .focused($isFocused)
            }
            if showToggle {
                Button {
                    revealed.toggle()
                } label: {
                    Image(systemName: revealed ? "eye" : "eye.slash")
                        .font(.system(size: 15.5))
                        .foregroundStyle(Brand.muted)
                }
            }
        }
        .padding(.horizontal, 14)
        .frame(height: 50)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Brand.surface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(isFocused ? Brand.actionAccent : Brand.line, lineWidth: isFocused ? 1.5 : 1)
        )
        .animation(.easeOut(duration: 0.16), value: isFocused)
    }
}

// MARK: - Login

struct LoginView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss
    @State private var identifier = ""
    @State private var password = ""
    @State private var loading = false
    @State private var error: String? = nil
    @State private var notice: String? = nil

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 0) {
                AuthHeaderView(
                    title: "Welcome back",
                    subtitle: "Sign in to order groceries & food"
                ) {
                    Button {
                        appState.route = .home
                        dismiss()
                    } label: {
                        Text("Skip")
                            .font(Brand.font(12.5, weight: .semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(Capsule().fill(Color.white.opacity(0.14)))
                            .overlay(Capsule().strokeBorder(Color.white.opacity(0.2), lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }

                VStack(spacing: 16) {
                    if let notice {
                        NoticeBox(icon: "clock.badge.exclamationmark", fg: Brand.warning, bg: Brand.warningBg, text: notice)
                    }
                    if let error {
                        NoticeBox(icon: "exclamationmark.circle", fg: Brand.danger, bg: Brand.dangerBg, text: error)
                    }

                    VStack(spacing: 12) {
                        GlassInputField(
                            icon: "person",
                            placeholder: "Email or mobile number",
                            text: $identifier,
                            keyboard: .emailAddress
                        )

                        GlassInputField(
                            icon: "lock",
                            placeholder: "Password",
                            text: $password,
                            isSecure: true,
                            showToggle: true
                        )

                        HStack {
                            Spacer()
                            NavigationLink("Forgot password?") {
                                ForgotPasswordView()
                            }
                            .font(Brand.font(12.5, weight: .semibold))
                            .foregroundStyle(Brand.actionAccent)
                        }
                        .padding(.top, 2)
                    }
                    .padding(16)
                    .liquidGlassCard(cornerRadius: 22)

                    GradientButton(label: "Sign in", loading: loading) {
                        Task { await submit() }
                    }

                    SocialSignInSection(loading: $loading, error: $error)

                    HStack(spacing: 5) {
                        Text("New to Valley Rush?")
                            .foregroundStyle(Brand.muted)
                        NavigationLink("Create account") {
                            RegisterView()
                        }
                        .fontWeight(.semibold)
                        .foregroundStyle(Brand.actionAccent)
                    }
                    .font(Brand.font(13.5))
                    .padding(.top, 6)

                    HStack(spacing: 5) {
                        Image(systemName: "eye.fill")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(Brand.actionAccent)
                        Text("TeamGodsEye")
                            .font(Brand.font(11.5, weight: .bold))
                            .tracking(0.8)
                            .foregroundStyle(Brand.inkSoft)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(Brand.lavender))
                    .overlay(Capsule().strokeBorder(Brand.lavenderLine, lineWidth: 1))

                    HStack(spacing: 8) {
                        NavigationLink("Terms of Use") {
                            LegalDocumentView(slug: "terms-of-use", initialTitle: "Terms of Use")
                        }
                        Text("·")
                        NavigationLink("Privacy Policy") {
                            LegalDocumentView(slug: "privacy-policy", initialTitle: "Privacy Policy")
                        }
                    }
                    .font(Brand.font(11.5))
                    .foregroundStyle(Brand.muted)
                    .padding(.top, 2)
                }
                .padding(.horizontal, 20)
                .padding(.top, 20)
                .padding(.bottom, 28)
            }
        }
        .background(Brand.page.ignoresSafeArea())
        .navigationBarHidden(true)
        .onAppear {
            if let ended = appState.endedMessage {
                notice = ended
                appState.endedMessage = nil
            }
        }
    }

    private func submit() async {
        let id = identifier.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !id.isEmpty else { error = "Enter your email or mobile number"; return }
        guard !password.isEmpty else { error = "Enter your password"; return }
        loading = true
        error = nil
        do {
            try await appState.login(identifier: id, password: password)
            appState.route = .home
            dismiss()
        } catch {
            self.error = apiMessage(error)
        }
        loading = false
    }
}

// MARK: - Register

struct RegisterView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var phone = ""
    @State private var email = ""
    @State private var password = ""
    @State private var confirm = ""
    @State private var accepted = false
    @State private var loading = false
    @State private var error: String? = nil

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 0) {
                AuthHeaderView(
                    title: "Create account",
                    subtitle: "Quick sign up for fresh local delivery"
                ) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 30, height: 30)
                            .background(Circle().fill(Color.white.opacity(0.14)))
                            .overlay(Circle().strokeBorder(Color.white.opacity(0.2), lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }

                VStack(spacing: 16) {
                    if let error {
                        NoticeBox(icon: "exclamationmark.circle", fg: Brand.danger, bg: Brand.dangerBg, text: error)
                    }

                    VStack(spacing: 12) {
                        GlassInputField(icon: "person", placeholder: "Full name", text: $name, capitalization: .words)
                        GlassInputField(icon: "phone", placeholder: "10-digit mobile number", text: $phone, keyboard: .numberPad, prefixText: "+91")
                        GlassInputField(icon: "envelope", placeholder: "Email address", text: $email, keyboard: .emailAddress)
                        GlassInputField(icon: "lock", placeholder: "Password (min 8 chars)", text: $password, isSecure: true, showToggle: true)
                        GlassInputField(icon: "lock.shield", placeholder: "Confirm password", text: $confirm, isSecure: true, showToggle: true)
                    }
                    .padding(16)
                    .liquidGlassCard(cornerRadius: 22)

                    Toggle(isOn: $accepted) {
                        Text("I agree to the Terms of Use and Privacy Policy (18+).")
                            .font(Brand.font(12.5))
                            .foregroundStyle(Brand.inkSoft)
                    }
                    .tint(Brand.violet)
                    .padding(.horizontal, 4)

                    GradientButton(label: "Create account", loading: loading) {
                        Task { await submit() }
                    }

                    SocialSignInSection(loading: $loading, error: $error)

                    HStack(spacing: 5) {
                        Text("Already have an account?")
                            .foregroundStyle(Brand.muted)
                        Button("Sign in") { dismiss() }
                            .fontWeight(.semibold)
                            .foregroundStyle(Brand.actionAccent)
                    }
                    .font(Brand.font(13.5))
                    .padding(.top, 4)
                }
                .padding(.horizontal, 20)
                .padding(.top, 20)
                .padding(.bottom, 28)
            }
        }
        .background(Brand.page.ignoresSafeArea())
        .navigationBarHidden(true)
    }

    private func submit() async {
        let n = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let p = phone.trimmingCharacters(in: .whitespacesAndNewlines)
        let e = email.trimmingCharacters(in: .whitespacesAndNewlines)
        guard n.count >= 2 else { error = "Enter your full name"; return }
        guard p.range(of: #"^[6-9]\d{9}$"#, options: .regularExpression) != nil else {
            error = "Enter a valid 10-digit mobile number"
            return
        }
        guard e.contains("@") && e.contains(".") else { error = "Enter a valid email address"; return }
        guard password.count >= 8 else { error = "Password must be at least 8 characters"; return }
        guard password == confirm else { error = "Passwords don't match"; return }
        guard accepted else { error = "Please accept the Terms of Use and Privacy Policy."; return }

        loading = true
        error = nil
        do {
            try await appState.signupCheck(email: e, phone: p)
            try await appState.register(name: n, email: e, password: password, phone: p, acceptTerms: true)
            appState.route = .home
            dismiss()
        } catch {
            self.error = apiMessage(error)
        }
        loading = false
    }
}

// MARK: - Forgot Password

struct ForgotPasswordView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss

    @State private var identifier = ""
    @State private var otp = ""
    @State private var newPassword = ""
    @State private var confirm = ""
    @State private var codeSent = false
    @State private var infoMsg: String? = nil
    @State private var error: String? = nil
    @State private var loading = false

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                if let infoMsg {
                    NoticeBox(icon: "checkmark.circle", fg: Brand.success, bg: Brand.successBg, text: infoMsg)
                }
                if let error {
                    NoticeBox(icon: "exclamationmark.circle", fg: Brand.danger, bg: Brand.dangerBg, text: error)
                }

                VStack(spacing: 12) {
                    GlassInputField(icon: "person", placeholder: "Email or 10-digit number", text: $identifier, keyboard: .emailAddress)

                    if codeSent {
                        GlassInputField(icon: "number", placeholder: "6-digit verification code", text: $otp, keyboard: .numberPad)
                        GlassInputField(icon: "lock", placeholder: "New password (min 8 chars)", text: $newPassword, isSecure: true, showToggle: true)
                        GlassInputField(icon: "lock.shield", placeholder: "Confirm new password", text: $confirm, isSecure: true, showToggle: true)
                    }
                }
                .padding(16)
                .liquidGlassCard(cornerRadius: 22)

                GradientButton(label: codeSent ? "Reset password" : "Send reset code", loading: loading) {
                    Task {
                        if codeSent {
                            await reset()
                        } else {
                            await sendCode()
                        }
                    }
                }
            }
            .padding(20)
        }
        .background(Brand.page.ignoresSafeArea())
        .navigationTitle("Reset password")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func sendCode() async {
        let id = identifier.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !id.isEmpty else { error = "Enter your email or mobile number"; return }
        loading = true
        error = nil
        do {
            infoMsg = try await appState.forgotPassword(identifier: id)
            codeSent = true
        } catch {
            self.error = apiMessage(error)
        }
        loading = false
    }

    private func reset() async {
        let id = identifier.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !otp.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { error = "Enter the reset code"; return }
        guard newPassword.count >= 8 else { error = "Use at least 8 characters"; return }
        guard newPassword == confirm else { error = "Passwords don't match"; return }
        loading = true
        error = nil
        do {
            try await appState.resetPassword(identifier: id, otp: otp.trimmingCharacters(in: .whitespacesAndNewlines), newPassword: newPassword)
            appState.showToast("Password updated. Please sign in.")
            dismiss()
        } catch {
            self.error = apiMessage(error)
        }
        loading = false
    }
}

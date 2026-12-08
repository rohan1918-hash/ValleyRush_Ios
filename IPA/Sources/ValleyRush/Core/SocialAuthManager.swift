import AuthenticationServices
import CryptoKit
import Foundation
import Security
import SwiftUI
import UIKit

enum SocialAuthConfig {
    static let googleClientId = "1052877870988-o1nges5odce8mulvc9k3lfh5jru1t3ho.apps.googleusercontent.com"
    static let googleCallbackScheme = "com.googleusercontent.apps.1052877870988-o1nges5odce8mulvc9k3lfh5jru1t3ho"
    static let googleRedirectURI = "\(googleCallbackScheme):/oauth2redirect/google"
}

enum SocialAuthError: LocalizedError {
    case cancelled
    case message(String)

    var errorDescription: String? {
        switch self {
        case .cancelled:
            return nil
        case .message(let text):
            return text
        }
    }
}

struct GoogleAuthResult: Sendable {
    let idToken: String
}

struct AppleAuthResult: Sendable {
    let identityToken: String
    let fullName: String?
    let email: String?
}

@MainActor
final class SocialAuthManager: NSObject {
    static let shared = SocialAuthManager()

    private var activeWebSession: ASWebAuthenticationSession?

    func signInWithGoogle() async throws -> GoogleAuthResult {
        let state = Self.randomURLSafeString(byteCount: 24)
        let codeVerifier = Self.randomURLSafeString(byteCount: 32)
        let codeChallenge = Self.sha256Base64URL(codeVerifier)

        var components = URLComponents(string: "https://accounts.google.com/o/oauth2/v2/auth")!
        components.queryItems = [
            URLQueryItem(name: "client_id", value: SocialAuthConfig.googleClientId),
            URLQueryItem(name: "redirect_uri", value: SocialAuthConfig.googleRedirectURI),
            URLQueryItem(name: "response_type", value: "code"),
            URLQueryItem(name: "scope", value: "openid email profile"),
            URLQueryItem(name: "code_challenge", value: codeChallenge),
            URLQueryItem(name: "code_challenge_method", value: "S256"),
            URLQueryItem(name: "state", value: state),
        ]
        guard let authURL = components.url else {
            throw SocialAuthError.message("Could not build Google sign-in URL.")
        }

        let callbackURL: URL = try await withCheckedThrowingContinuation { continuation in
            let session = ASWebAuthenticationSession(
                url: authURL,
                callbackURLScheme: SocialAuthConfig.googleCallbackScheme
            ) { [weak self] url, error in
                Task { @MainActor in
                    self?.activeWebSession = nil
                }
                if let err = error as? ASWebAuthenticationSessionError, err.code == .canceledLogin {
                    continuation.resume(throwing: SocialAuthError.cancelled)
                    return
                }
                if let error {
                    continuation.resume(throwing: SocialAuthError.message(error.localizedDescription))
                    return
                }
                guard let url else {
                    continuation.resume(throwing: SocialAuthError.message("Google sign-in returned no response."))
                    return
                }
                continuation.resume(returning: url)
            }
            session.presentationContextProvider = self
            session.prefersEphemeralWebBrowserSession = false
            self.activeWebSession = session
            if !session.start() {
                self.activeWebSession = nil
                continuation.resume(throwing: SocialAuthError.message("Unable to open Google sign-in."))
            }
        }

        let callbackItems = URLComponents(url: callbackURL, resolvingAgainstBaseURL: false)?.queryItems ?? []
        if let oauthError = callbackItems.first(where: { $0.name == "error" })?.value {
            if oauthError == "access_denied" {
                throw SocialAuthError.cancelled
            }
            throw SocialAuthError.message("Google sign-in failed (\(oauthError)).")
        }
        guard let returnedState = callbackItems.first(where: { $0.name == "state" })?.value,
              returnedState == state else {
            throw SocialAuthError.message("Google sign-in state mismatch. Please try again.")
        }
        guard let code = callbackItems.first(where: { $0.name == "code" })?.value, !code.isEmpty else {
            throw SocialAuthError.message("Missing authorization code from Google.")
        }

        let idToken = try await exchangeGoogleCodeForIdToken(code: code, codeVerifier: codeVerifier)
        return GoogleAuthResult(idToken: idToken)
    }

    static func sha256Hex(_ input: String) -> String {
        let digest = SHA256.hash(data: Data(input.utf8))
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    static func randomURLSafeString(byteCount: Int) -> String {
        var bytes = [UInt8](repeating: 0, count: byteCount)
        let status = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        if status != errSecSuccess {
            return UUID().uuidString.replacingOccurrences(of: "-", with: "")
        }
        return Data(bytes).base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    private static func sha256Base64URL(_ input: String) -> String {
        let digest = SHA256.hash(data: Data(input.utf8))
        return Data(digest).base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    private func exchangeGoogleCodeForIdToken(code: String, codeVerifier: String) async throws -> String {
        var req = URLRequest(url: URL(string: "https://oauth2.googleapis.com/token")!)
        req.httpMethod = "POST"
        req.timeoutInterval = 20
        req.setValue("application/x-www-form-urlencoded; charset=utf-8", forHTTPHeaderField: "Content-Type")

        var form = URLComponents()
        form.queryItems = [
            URLQueryItem(name: "client_id", value: SocialAuthConfig.googleClientId),
            URLQueryItem(name: "code", value: code),
            URLQueryItem(name: "code_verifier", value: codeVerifier),
            URLQueryItem(name: "grant_type", value: "authorization_code"),
            URLQueryItem(name: "redirect_uri", value: SocialAuthConfig.googleRedirectURI),
        ]
        req.httpBody = Data((form.percentEncodedQuery ?? "").utf8)

        let (data, response) = try await URLSession.shared.data(for: req)
        let http = response as? HTTPURLResponse
        let json = (try? JSONSerialization.jsonObject(with: data) as? [String: Any]) ?? [:]
        guard let status = http?.statusCode, (200...299).contains(status) else {
            let desc = (json["error_description"] as? String) ?? (json["error"] as? String) ?? "HTTP \(http?.statusCode ?? 0)"
            throw SocialAuthError.message("Google token exchange failed: \(desc)")
        }
        guard let idToken = json["id_token"] as? String, !idToken.isEmpty else {
            throw SocialAuthError.message("Google did not return an identity token.")
        }
        return idToken
    }

    fileprivate static func presentationWindow() -> ASPresentationAnchor {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        if let key = scenes.flatMap(\.windows).first(where: { $0.isKeyWindow }) {
            return key
        }
        if let first = scenes.flatMap(\.windows).first {
            return first
        }
        if let scene = scenes.first {
            return UIWindow(windowScene: scene)
        }
        return UIWindow()
    }
}

extension SocialAuthManager: ASWebAuthenticationPresentationContextProviding {
    nonisolated func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        MainActor.assumeIsolated {
            Self.presentationWindow()
        }
    }
}

// MARK: - Social Sign-In Buttons Section

struct GoogleGMark: View {
    var size: CGFloat = 18

    var body: some View {
        Canvas { ctx, canvasSize in
            let w = canvasSize.width
            let h = canvasSize.height
            let r = min(w, h) * 0.42
            let center = CGPoint(x: w / 2, y: h / 2)
            let lineWidth = min(w, h) * 0.21

            func arc(from startDeg: Double, to endDeg: Double, color: Color) {
                var p = Path()
                p.addArc(center: center, radius: r, startAngle: .degrees(startDeg), endAngle: .degrees(endDeg), clockwise: false)
                ctx.stroke(p, with: .color(color), style: StrokeStyle(lineWidth: lineWidth, lineCap: .butt))
            }

            arc(from: -145, to: -40, color: Color(hex: 0xEA4335)) // Red top
            arc(from: 145, to: 215, color: Color(hex: 0xFBBC05))  // Yellow left
            arc(from: 42, to: 148, color: Color(hex: 0x34A853))   // Green bottom
            arc(from: -12, to: 45, color: Color(hex: 0x4285F4))   // Blue right

            var bar = Path()
            bar.move(to: CGPoint(x: center.x - lineWidth * 0.05, y: center.y))
            bar.addLine(to: CGPoint(x: center.x + r + lineWidth * 0.48, y: center.y))
            ctx.stroke(bar, with: .color(Color(hex: 0x4285F4)), style: StrokeStyle(lineWidth: lineWidth, lineCap: .butt))
        }
        .frame(width: size, height: size)
    }
}

struct SocialSignInSection: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.colorScheme) private var colorScheme
    @Binding var loading: Bool
    @Binding var error: String?

    @State private var activeProvider: String? = nil

    var body: some View {
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                Rectangle().fill(Brand.line).frame(height: 1)
                Text("or")
                    .font(Brand.font(12, weight: .medium))
                    .foregroundStyle(Brand.muted)
                    .fixedSize()
                Rectangle().fill(Brand.line).frame(height: 1)
            }
            .padding(.vertical, 2)

            ZStack {
                SignInWithAppleButton(.continue) { request in
                    request.requestedScopes = [.fullName, .email]
                    let rawNonce = SocialAuthManager.randomURLSafeString(byteCount: 32)
                    request.nonce = SocialAuthManager.sha256Hex(rawNonce)
                } onCompletion: { result in
                    Task { await handleApple(result: result) }
                }
                .signInWithAppleButtonStyle(colorScheme == .dark ? .white : .black)
                .frame(height: 52)
                .clipShape(Capsule())
                .disabled(loading || activeProvider != nil)

                if activeProvider == "apple" {
                    Capsule()
                        .fill(.black.opacity(0.35))
                        .overlay(ProgressView().tint(.white))
                        .frame(height: 52)
                }
            }

            Button {
                Task { await handleGoogle() }
            } label: {
                HStack(spacing: 10) {
                    if activeProvider == "google" {
                        ProgressView()
                            .tint(Brand.ink)
                    } else {
                        GoogleGMark(size: 18)
                    }
                    Text("Continue with Google")
                        .font(Brand.font(15, weight: .semibold))
                        .foregroundStyle(Brand.ink)
                }
                .frame(maxWidth: .infinity)
                .frame(height: 52)
                .background {
                    Capsule()
                        .fill(Brand.card)
                }
                .overlay {
                    Capsule()
                        .strokeBorder(Brand.line, lineWidth: 1)
                }
            }
            .buttonStyle(SpringPressStyle(scale: 0.97))
            .disabled(loading || activeProvider != nil)
        }
    }

    private func handleGoogle() async {
        activeProvider = "google"
        loading = true
        error = nil
        defer {
            activeProvider = nil
            loading = false
        }
        do {
            try await appState.signInWithGoogle()
            appState.route = .home
        } catch SocialAuthError.cancelled {
            // User dismissed the sheet; keep screen calm without error notice.
        } catch let social as SocialAuthError {
            error = social.errorDescription ?? "Google sign-in failed."
        } catch {
            self.error = apiMessage(error)
        }
    }

    private func handleApple(result: Result<ASAuthorization, Error>) async {
        switch result {
        case .failure(let err):
            if let authErr = err as? ASAuthorizationError {
                if authErr.code == .canceled { return }
                if authErr.code == .unknown {
                    error = "Sign in with Apple couldn't complete. Verify iCloud sign-in and ensure the app is signed with Sign in with Apple capability."
                    return
                }
            }
            error = err.localizedDescription
        case .success(let auth):
            guard let cred = auth.credential as? ASAuthorizationAppleIDCredential,
                  let tokenData = cred.identityToken,
                  let idToken = String(data: tokenData, encoding: .utf8),
                  !idToken.isEmpty else {
                error = "Apple did not return an identity token."
                return
            }

            let formattedName: String? = cred.fullName.flatMap {
                let s = PersonNameComponentsFormatter().string(from: $0).trimmingCharacters(in: .whitespacesAndNewlines)
                return s.isEmpty ? nil : s
            }

            activeProvider = "apple"
            loading = true
            error = nil
            defer {
                activeProvider = nil
                loading = false
            }
            do {
                try await appState.signInWithApple(identityToken: idToken, name: formattedName, email: cred.email)
                appState.route = .home
            } catch {
                self.error = apiMessage(error)
            }
        }
    }
}

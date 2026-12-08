import Foundation
import SwiftUI

struct ServiceArea: Sendable, Equatable {
    let enabled: Bool
    let name: String
    let centerLabel: String
    let centerLat: Double
    let centerLng: Double
    let radiusKm: Double
    let pincode: String
    let pincodes: [String]
    let description: String

    var radiusText: String { Self.formatKm(radiusKm) }
    var promise: String { "We deliver \(description)" }

    func distanceKm(lat: Double, lng: Double) -> Double {
        let r = 6371.0
        func rad(_ d: Double) -> Double { d * .pi / 180.0 }
        let dLat = rad(lat - centerLat)
        let dLng = rad(lng - centerLng)
        let a = sin(dLat / 2) * sin(dLat / 2) +
            cos(rad(centerLat)) * cos(rad(lat)) * sin(dLng / 2) * sin(dLng / 2)
        return r * 2 * atan2(sqrt(a), sqrt(1 - a))
    }

    func problem(lat: Double, lng: Double, pincode: String? = nil) -> String? {
        guard enabled else { return nil }
        let km = distanceKm(lat: lat, lng: lng)
        if km > radiusKm {
            let rounded = ((km * 10).rounded()) / 10
            return "Sorry, we don't deliver here yet. Valley Rush currently delivers within \(radiusText) km of \(centerLabel), and this location is \(Self.formatKm(rounded)) km away."
        }
        let pin = pincode?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !pincodes.isEmpty && !pin.isEmpty && !pincodes.contains(pin) {
            return "Sorry, we don't deliver to PIN \(pin) yet. Valley Rush currently delivers to PIN \(pincodes.joined(separator: ", "))."
        }
        return nil
    }

    static func formatKm(_ v: Double) -> String {
        v == v.rounded() ? "\(Int(v))" : String(format: "%.1f", v)
    }

    static func from(json: [String: Any]?) -> ServiceArea? {
        guard let j = json, let cLat = (j["centerLat"] as? NSNumber)?.doubleValue,
              let cLng = (j["centerLng"] as? NSNumber)?.doubleValue else {
            return nil
        }
        return ServiceArea(
            enabled: (j["enabled"] as? Bool) ?? true,
            name: "\(j["name"] ?? "")",
            centerLabel: "\(j["centerLabel"] ?? "")",
            centerLat: cLat,
            centerLng: cLng,
            radiusKm: (j["radiusKm"] as? NSNumber)?.doubleValue ?? 0,
            pincode: "\(j["pincode"] ?? "")",
            pincodes: (j["pincodes"] as? [Any] ?? []).map { "\($0)" },
            description: "\(j["description"] ?? "")"
        )
    }
}

struct AppConfig: Sendable {
    let minVersion: String
    let latestVersion: String
    let androidUrl: String
    let iosUrl: String
    let maintenance: Bool
    let maintenanceMessage: String
    let codEnabled: Bool
    let codMaxAmount: Double
    let minOrderValue: Double
    let onlinePaymentsEnabled: Bool
    let paymentGateway: String
    let paymentEnvironment: String
    let currentVersion: String

    var mustUpdate: Bool { Self.compareVersions(currentVersion, minVersion) < 0 }
    var canUpdate: Bool { Self.compareVersions(currentVersion, latestVersion) < 0 }
    var storeUrl: String { iosUrl }

    static func compareVersions(_ a: String, _ b: String) -> Int {
        func parts(_ v: String) -> [Int] {
            String(v.split(separator: "+").first ?? "").split(separator: ".").map { Int($0) ?? 0 }
        }
        let x = parts(a), y = parts(b)
        for i in 0..<3 {
            let xi = i < x.count ? x[i] : 0
            let yi = i < y.count ? y[i] : 0
            if xi != yi { return xi < yi ? -1 : 1 }
        }
        return 0
    }
}

struct GateOverlayView: View {
    let icon: String
    let title: String
    let message: String
    let actionLabel: String
    let action: (() -> Void)?

    var body: some View {
        ZStack {
            Brand.page.ignoresSafeArea()
            VStack(spacing: 22) {
                VrLogo(height: 30)
                    .padding(.top, 12)
                Spacer()
                ZStack {
                    Circle()
                        .fill(Brand.lavenderTile)
                        .frame(width: 96, height: 96)
                    Image(systemName: icon)
                        .font(.system(size: 40, weight: .semibold))
                        .foregroundStyle(Brand.violet)
                }
                .liquidGlass(cornerRadius: 48, tint: Brand.lavender, tintOpacity: 0.35)
                Text(title)
                    .font(Brand.font(22, weight: .bold))
                    .foregroundStyle(Brand.ink)
                    .multilineTextAlignment(.center)
                Text(message)
                    .font(Brand.font(14.5))
                    .foregroundStyle(Brand.muted)
                    .multilineTextAlignment(.center)
                    .lineSpacing(4)
                Spacer()
                if let action {
                    GradientButton(label: actionLabel, action: action)
                }
            }
            .padding(28)
        }
    }
}

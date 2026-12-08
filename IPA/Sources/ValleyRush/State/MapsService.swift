import CoreLocation
import Foundation

enum MapsService {
    static func config() async throws -> MapsConfig {
        let obj = try await ApiClient.shared.getJSON("/api/maps/config", timeout: 6, cacheTTL: 300)
        let j = obj as? [String: Any] ?? [:]
        return MapsConfig(
            defaultLat: (j["defaultLat"] as? NSNumber)?.doubleValue ?? 34.42008,
            defaultLng: (j["defaultLng"] as? NSNumber)?.doubleValue ?? 74.638792
        )
    }

    static func reverse(lat: Double, lng: Double) async throws -> PlaceResult {
        let data = try await ApiClient.shared.requestData(
            "GET",
            path: "/api/maps/reverse",
            query: ["lat": String(format: "%.5f", lat), "lng": String(format: "%.5f", lng)],
            timeout: 6,
            cacheTTL: 120
        )
        return try JSONDecoder().decode(PlaceResult.self, from: data)
    }

    static func search(_ q: String, lat: Double? = nil, lng: Double? = nil) async throws -> [PlaceResult] {
        var query = ["q": q.trimmingCharacters(in: .whitespacesAndNewlines)]
        if let lat { query["lat"] = String(format: "%.4f", lat) }
        if let lng { query["lng"] = String(format: "%.4f", lng) }
        let data = try await ApiClient.shared.requestData("GET", path: "/api/maps/search", query: query, timeout: 6, cacheTTL: 60)
        return try JSONDecoder().decode([PlaceResult].self, from: data)
    }

    static func route(stops: [(Double, Double)]) async throws -> RouteResult? {
        let points = stops.map { "\($0.0),\($0.1)" }.joined(separator: ";")
        let obj = try await ApiClient.shared.getJSON("/api/maps/route", query: ["points": points], timeout: 8, cacheTTL: 30)
        return parseRoute(obj as? [String: Any])
    }

    static func parseRoute(_ j: [String: Any]?) -> RouteResult? {
        guard let j, let rawPath = j["path"] as? [[Any]] else { return nil }
        if let avail = j["available"] as? Bool, !avail { return nil }
        let coords: [CLLocationCoordinate2D] = rawPath.compactMap { pt in
            guard pt.count >= 2,
                  let lat = (pt[0] as? NSNumber)?.doubleValue,
                  let lng = (pt[1] as? NSNumber)?.doubleValue else { return nil }
            return CLLocationCoordinate2D(latitude: lat, longitude: lng)
        }
        return RouteResult(
            distanceMeters: (j["distanceMeters"] as? NSNumber)?.doubleValue ?? 0,
            durationSeconds: (j["durationSeconds"] as? NSNumber)?.doubleValue ?? 0,
            coordinates: coords
        )
    }
}

@MainActor
final class DeviceLocationFetcher: NSObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    private var authCont: CheckedContinuation<CLAuthorizationStatus, Never>?
    private var locCont: CheckedContinuation<CLLocation?, Never>?

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBest
    }

    func currentLocation() async -> CLLocation? {
        let status = manager.authorizationStatus
        if status == .denied || status == .restricted {
            return nil
        }
        if status == .notDetermined {
            let newStatus = await withCheckedContinuation { (c: CheckedContinuation<CLAuthorizationStatus, Never>) in
                self.authCont = c
                self.manager.requestWhenInUseAuthorization()
            }
            if newStatus != .authorizedWhenInUse && newStatus != .authorizedAlways {
                return nil
            }
        }
        return await withCheckedContinuation { (c: CheckedContinuation<CLLocation?, Never>) in
            self.locCont = c
            self.manager.requestLocation()
        }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor [weak self] in
            guard let self, let cont = self.authCont, status != .notDetermined else { return }
            self.authCont = nil
            cont.resume(returning: status)
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        let best = locations.last
        Task { @MainActor [weak self] in
            guard let self, let cont = self.locCont else { return }
            self.locCont = nil
            cont.resume(returning: best)
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        let fallback = manager.location
        Task { @MainActor [weak self] in
            guard let self, let cont = self.locCont else { return }
            self.locCont = nil
            cont.resume(returning: fallback)
        }
    }
}

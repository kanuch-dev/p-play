import Foundation
import CoreLocation
import MapKit
import AVFoundation
import Network
import Combine

enum CarMode { case web, map }

@MainActor
final class CarPlayState: ObservableObject {
    static let shared = CarPlayState()
    @Published var connected = false
    @Published var mode: CarMode = .web
}

// MARK: - Location (navigation + "stop the car to watch" lock)

@MainActor
final class LocationService: NSObject, ObservableObject, CLLocationManagerDelegate {
    static let shared = LocationService()

    private let manager = CLLocationManager()

    @Published var authorization: CLAuthorizationStatus = .notDetermined
    @Published var location: CLLocation?
    @Published var speedKmh: Double = 0
    @Published var isMoving = false

    var isAuthorized: Bool {
        authorization == .authorizedWhenInUse || authorization == .authorizedAlways
    }

    /// Video pictures on the car screen are shown only while the car is stopped.
    var videoAllowed: Bool { isAuthorized && !isMoving }

    private override init() {
        super.init()
        authorization = manager.authorizationStatus
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBestForNavigation
        manager.activityType = .automotiveNavigation
        manager.pausesLocationUpdatesAutomatically = false
    }

    func start() {
        if manager.authorizationStatus == .notDetermined {
            manager.requestWhenInUseAuthorization()
        }
        manager.startUpdatingLocation()
    }

    func setBackgroundUpdates(_ on: Bool) {
        guard isAuthorized else { return }
        manager.allowsBackgroundLocationUpdates = on
        manager.showsBackgroundLocationIndicator = on
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor in
            self.authorization = status
            if self.isAuthorized { self.manager.startUpdatingLocation() }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let last = locations.last else { return }
        Task { @MainActor in self.handle(last) }
    }

    private func handle(_ loc: CLLocation) {
        location = loc
        if loc.speed >= 0 {
            speedKmh = loc.speed * 3.6
            // Hysteresis so the lock doesn't flicker at low speed.
            if isMoving {
                if speedKmh < 3 { isMoving = false }
            } else if speedKmh > 8 {
                isMoving = true
            }
        }
        NavigationStore.shared.update(with: loc)
    }
}

// MARK: - Navigation

@MainActor
final class NavigationStore: ObservableObject {
    static let shared = NavigationStore()

    @Published var query = ""
    @Published var results: [MKMapItem] = []
    @Published var destination: MKMapItem?
    @Published var route: MKRoute?
    @Published var isNavigating = false
    @Published var nextIndex = 0
    @Published var distanceToNext: CLLocationDistance = 0
    @Published var voiceOn = true
    @Published var isBusy = false
    @Published var errorText: String?

    private let synth = AVSpeechSynthesizer()
    private var announced = false

    var nextStep: MKRoute.Step? {
        guard isNavigating, let r = route, nextIndex < r.steps.count else { return nil }
        return r.steps[nextIndex]
    }

    func search() async {
        let q = query.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { results = []; return }
        isBusy = true
        defer { isBusy = false }
        errorText = nil
        let req = MKLocalSearch.Request()
        req.naturalLanguageQuery = q
        if let loc = LocationService.shared.location {
            req.region = MKCoordinateRegion(center: loc.coordinate, latitudinalMeters: 80_000, longitudinalMeters: 80_000)
        }
        do {
            results = try await MKLocalSearch(request: req).start().mapItems
            if results.isEmpty { errorText = L("nav.notFound") }
        } catch {
            results = []
            errorText = L("nav.notFound")
        }
    }

    func select(_ item: MKMapItem) async {
        destination = item
        results = []
        errorText = nil
        isBusy = true
        defer { isBusy = false }
        let req = MKDirections.Request()
        req.source = .forCurrentLocation()
        req.destination = item
        req.transportType = .automobile
        do {
            route = try await MKDirections(request: req).calculate().routes.first
        } catch {
            route = nil
            errorText = L("nav.noRoute")
        }
    }

    func start() {
        guard let r = route else { return }
        isNavigating = true
        nextIndex = 1
        skipEmptySteps(in: r)
        announced = false
        LocationService.shared.setBackgroundUpdates(true)
        if let s = nextStep { speak(s.instructions) }
    }

    func stop() {
        isNavigating = false
        LocationService.shared.setBackgroundUpdates(false)
    }

    func clear() {
        stop()
        route = nil
        destination = nil
        results = []
        query = ""
        errorText = nil
    }

    func update(with loc: CLLocation) {
        guard isNavigating, let r = route, let step = nextStep, step.polyline.pointCount > 0 else { return }
        let start = step.polyline.points()[0].coordinate
        let d = loc.distance(from: CLLocation(latitude: start.latitude, longitude: start.longitude))
        distanceToNext = d
        if !announced && d < 300 {
            speak("\(L("nav.in")) \(Int(d.rounded())) \(L("nav.meters")) \(step.instructions)")
            announced = true
        }
        if d < 30 {
            nextIndex += 1
            skipEmptySteps(in: r)
            announced = false
            if nextIndex >= r.steps.count {
                speak(L("nav.arrived"))
                stop()
            }
        }
    }

    private func skipEmptySteps(in r: MKRoute) {
        while nextIndex < r.steps.count && r.steps[nextIndex].instructions.isEmpty { nextIndex += 1 }
    }

    private func speak(_ text: String) {
        guard voiceOn, !text.isEmpty else { return }
        let u = AVSpeechUtterance(string: text)
        u.voice = AVSpeechSynthesisVoice(language: L10n.lang == .th ? "th-TH" : "en-US")
        synth.speak(u)
    }
}

// MARK: - Network

@MainActor
final class NetworkMonitor: ObservableObject {
    @Published var online = true
    private let monitor = NWPathMonitor()

    init() {
        monitor.pathUpdateHandler = { @Sendable [weak self] path in
            let ok = path.status == .satisfied
            Task { @MainActor in self?.online = ok }
        }
        monitor.start(queue: DispatchQueue(label: "pplay.network"))
    }

    func stop() { monitor.cancel() }
}

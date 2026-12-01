import Foundation
import CoreLocation
import UserNotifications
import Combine

@MainActor
final class PermissionsManager: NSObject, ObservableObject {
    @Published var locationStatus: CLAuthorizationStatus
    @Published var userCoordinate: CLLocationCoordinate2D?
    @Published var notificationStatus: UNAuthorizationStatus = .notDetermined

    private let locationManager = CLLocationManager()
    private var locationCompletion: (() -> Void)?

    override init() {
        self.locationStatus = locationManager.authorizationStatus
        super.init()
        locationManager.delegate = self
        locationManager.desiredAccuracy = kCLLocationAccuracyBest

        if locationStatus == .authorizedWhenInUse || locationStatus == .authorizedAlways {
            locationManager.requestLocation()
        }

        Task {
            await refreshNotificationStatus()
        }
    }

    var isLocationGranted: Bool {
        locationStatus == .authorizedWhenInUse || locationStatus == .authorizedAlways
    }

    var isNotificationGranted: Bool {
        notificationStatus == .authorized || notificationStatus == .provisional || notificationStatus == .ephemeral
    }

    func requestLocationPermission(completion: @escaping () -> Void) {
        let status = locationManager.authorizationStatus
        locationStatus = status

        switch status {
        case .notDetermined:
            locationCompletion = completion
            locationManager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse, .authorizedAlways:
            locationManager.requestLocation()
            completion()
        default:
            completion()
        }
    }

    func requestNotificationPermission(completion: @escaping () -> Void) {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound]) { [weak self] _, _ in
            Task { @MainActor in
                await self?.refreshNotificationStatus()
                completion()
            }
        }
    }

    func refreshNotificationStatus() async {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        notificationStatus = settings.authorizationStatus
    }
}

extension PermissionsManager: CLLocationManagerDelegate {
    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor in
            self.locationStatus = status
            if status == .authorizedWhenInUse || status == .authorizedAlways {
                self.locationManager.requestLocation()
            }
            if status != .notDetermined, let done = self.locationCompletion {
                self.locationCompletion = nil
                done()
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let coord = locations.last?.coordinate else { return }
        Task { @MainActor in
            self.userCoordinate = coord
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        // Fallback coordinates remain active if GPS is unavailable in simulator
    }
}

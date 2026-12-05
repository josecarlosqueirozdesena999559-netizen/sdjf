import Foundation
import CoreLocation
import UserNotifications
import Combine
import AudioToolbox
import AVFoundation
import UIKit

@MainActor
final class PermissionsManager: NSObject, ObservableObject {
    @Published var locationStatus: CLAuthorizationStatus
    @Published var userCoordinate: CLLocationCoordinate2D?
    @Published var notificationStatus: UNAuthorizationStatus = .notDetermined
    @Published var didRequestGoOfflineFromNotification: Bool = false

    private let locationManager = CLLocationManager()
    private var locationCompletion: (() -> Void)?
    private var alertSoundTimer: Timer?
    @Published var isRingingRideAlert: Bool = false

    private let onlineCategoryId = "GIRO_DRIVER_ONLINE_CAT"
    private let rideCategoryId = "GIRO_INCOMING_RIDE_CAT"
    private let onlineNotificationId = "giro_driver_online_status"
    private let askedLocationKey = "giro_permission_location_asked_v1"
    private let askedNotificationKey = "giro_permission_notification_asked_v1"
    private let grantedLocationKey = "giro_permission_location_granted_v1"
    private let grantedNotificationKey = "giro_permission_notification_granted_v1"
    private var isTrackingDriver = false

    override init() {
        self.locationStatus = locationManager.authorizationStatus
        UserDefaults.standard.removeObject(forKey: "giro_cached_lat_v1")
        UserDefaults.standard.removeObject(forKey: "giro_cached_lng_v1")
        super.init()
        locationManager.delegate = self
        locationManager.desiredAccuracy = kCLLocationAccuracyBest
        registerNotificationCategories()

        if locationStatus == .authorizedWhenInUse || locationStatus == .authorizedAlways {
            UserDefaults.standard.set(true, forKey: askedLocationKey)
            UserDefaults.standard.set(true, forKey: grantedLocationKey)
            locationManager.requestLocation()
        } else if locationStatus != .notDetermined {
            UserDefaults.standard.set(true, forKey: askedLocationKey)
            UserDefaults.standard.set(false, forKey: grantedLocationKey)
        }

        Task {
            await refreshNotificationStatus()
        }
    }

    private func registerNotificationCategories() {
        let openAction = UNNotificationAction(
            identifier: "OPEN_GIRO",
            title: "Abrir GIRO",
            options: [.foreground]
        )
        let offlineAction = UNNotificationAction(
            identifier: "GO_OFFLINE",
            title: "Ficar offline",
            options: [.destructive]
        )
        let onlineCat = UNNotificationCategory(
            identifier: onlineCategoryId,
            actions: [openAction, offlineAction],
            intentIdentifiers: [],
            options: []
        )

        let acceptAction = UNNotificationAction(
            identifier: "ACCEPT_RIDE",
            title: "Ver entrega",
            options: [.foreground]
        )
        let rideCat = UNNotificationCategory(
            identifier: rideCategoryId,
            actions: [acceptAction],
            intentIdentifiers: [],
            options: []
        )

        UNUserNotificationCenter.current().setNotificationCategories([onlineCat, rideCat])
    }

    func notifyDriverOnlineInBackground() {
        let content = UNMutableNotificationContent()
        content.title = "Você está online no GIRO"
        content.body = "Aguardando chamadas de entregas próximas. Toque para voltar ao mapa."
        content.sound = nil
        content.categoryIdentifier = onlineCategoryId
        content.interruptionLevel = .active

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)
        let request = UNNotificationRequest(identifier: onlineNotificationId, content: content, trigger: trigger)
        UNUserNotificationCenter.current().add(request)
    }

    func scheduleIncomingRideAlert(storeName: String, fareText: String, distanceText: String, delaySeconds: TimeInterval = 1) {
        let content = UNMutableNotificationContent()
        content.title = "Nova entrega · \(fareText)"
        content.body = "\(storeName) (\(distanceText)). Toque para abrir o GIRO e aceitar."
        content.sound = .default
        content.categoryIdentifier = rideCategoryId
        content.interruptionLevel = .timeSensitive

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(0.5, delaySeconds), repeats: false)
        let request = UNNotificationRequest(identifier: "giro_ride_\(UUID().uuidString)", content: content, trigger: trigger)
        UNUserNotificationCenter.current().add(request)
    }

    func startDriverTracking() {
        guard isLocationGranted, !isTrackingDriver else { return }
        isTrackingDriver = true
        locationManager.desiredAccuracy = kCLLocationAccuracyBestForNavigation
        locationManager.distanceFilter = 4
        if let modes = Bundle.main.object(forInfoDictionaryKey: "UIBackgroundModes") as? [String],
           modes.contains("location") {
            locationManager.allowsBackgroundLocationUpdates = true
            locationManager.pausesLocationUpdatesAutomatically = false
        }
        locationManager.startUpdatingLocation()
    }

    func stopDriverTracking() {
        guard isTrackingDriver else { return }
        isTrackingDriver = false
        locationManager.allowsBackgroundLocationUpdates = false
        locationManager.desiredAccuracy = kCLLocationAccuracyBest
        locationManager.stopUpdatingLocation()
    }

    func clearDriverOnlineNotifications() {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [onlineNotificationId])
        center.removeDeliveredNotifications(withIdentifiers: [onlineNotificationId])
    }

    // Repeating alert tone + haptic vibration until driver accepts or declines
    func startRideAlertSound() {
        stopRideAlertSound()
        let audioSession = AVAudioSession.sharedInstance()
        try? audioSession.setCategory(.playback, mode: .default, options: [.duckOthers])
        try? audioSession.setActive(true)
        isRingingRideAlert = true
        playSingleAlertPulse()

        alertSoundTimer = Timer.scheduledTimer(withTimeInterval: 1.8, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self, self.isRingingRideAlert else { return }
                self.playSingleAlertPulse()
            }
        }
    }

    func stopRideAlertSound() {
        isRingingRideAlert = false
        alertSoundTimer?.invalidate()
        alertSoundTimer = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    private func playSingleAlertPulse() {
        AudioServicesPlaySystemSound(1005)
        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(.warning)
    }

    var isLocationGranted: Bool {
        locationStatus == .authorizedWhenInUse || locationStatus == .authorizedAlways
    }

    var isNotificationGranted: Bool {
        notificationStatus == .authorized || notificationStatus == .provisional || notificationStatus == .ephemeral
    }

    var hasAskedLocationPermission: Bool {
        UserDefaults.standard.bool(forKey: askedLocationKey) || locationStatus != .notDetermined
    }

    var hasAskedNotificationPermission: Bool {
        UserDefaults.standard.bool(forKey: askedNotificationKey) || notificationStatus != .notDetermined
    }

    func markLocationPermissionAsked(granted: Bool? = nil) {
        UserDefaults.standard.set(true, forKey: askedLocationKey)
        if let granted {
            UserDefaults.standard.set(granted, forKey: grantedLocationKey)
        }
    }

    func markNotificationPermissionAsked(granted: Bool? = nil) {
        UserDefaults.standard.set(true, forKey: askedNotificationKey)
        if let granted {
            UserDefaults.standard.set(granted, forKey: grantedNotificationKey)
        }
    }

    func requestLocationPermission(completion: @escaping () -> Void) {
        let status = locationManager.authorizationStatus
        locationStatus = status

        switch status {
        case .notDetermined:
            markLocationPermissionAsked()
            locationCompletion = completion
            locationManager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse, .authorizedAlways:
            markLocationPermissionAsked(granted: true)
            locationManager.requestLocation()
            completion()
        default:
            markLocationPermissionAsked(granted: false)
            completion()
        }
    }

    func requestNotificationPermission(completion: @escaping () -> Void) {
        markNotificationPermissionAsked()
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound]) { [weak self] granted, _ in
            Task { @MainActor in
                self?.markNotificationPermissionAsked(granted: granted)
                await self?.refreshNotificationStatus()
                completion()
            }
        }
    }

    func refreshNotificationStatus() async {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        notificationStatus = settings.authorizationStatus
        if settings.authorizationStatus != .notDetermined {
            markNotificationPermissionAsked(granted: isNotificationGranted)
        }
    }

    func fetchCurrentAddress(completion: @escaping (String?) -> Void) {
        let status = locationManager.authorizationStatus
        if status == .notDetermined {
            locationCompletion = { [weak self] in
                self?.reverseGeocodeStoredCoordinate(completion: completion)
            }
            locationManager.requestWhenInUseAuthorization()
            return
        }
        if status == .authorizedWhenInUse || status == .authorizedAlways {
            if userCoordinate != nil {
                reverseGeocodeStoredCoordinate(completion: completion)
            } else {
                locationManager.requestLocation()
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) { [weak self] in
                    self?.reverseGeocodeStoredCoordinate(completion: completion)
                }
            }
        } else {
            completion(nil)
        }
    }

    private func reverseGeocodeStoredCoordinate(completion: @escaping (String?) -> Void) {
        guard let coord = userCoordinate else {
            completion(nil)
            return
        }
        let loc = CLLocation(latitude: coord.latitude, longitude: coord.longitude)
        CLGeocoder().reverseGeocodeLocation(loc) { placemarks, _ in
            guard let place = placemarks?.first else {
                DispatchQueue.main.async { completion(nil) }
                return
            }
            var parts: [String] = []
            if let street = place.thoroughfare {
                if let number = place.subThoroughfare, !number.isEmpty {
                    parts.append("\(street), \(number)")
                } else {
                    parts.append(street)
                }
            }
            if let district = place.subLocality, !district.isEmpty {
                parts.append(district)
            }
            if let city = place.locality, !city.isEmpty {
                parts.append(city)
            }
            let result = parts.isEmpty ? nil : parts.joined(separator: " — ")
            DispatchQueue.main.async { completion(result) }
        }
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

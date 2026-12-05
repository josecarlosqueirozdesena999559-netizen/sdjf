import Foundation
import UIKit
import CoreLocation
import Security

struct GiroAddressSuggestion: Identifiable, Equatable {
    let label: String
    let lat: Double
    let lng: Double
    var id: String { label }
    var coordinate: CLLocationCoordinate2D { CLLocationCoordinate2D(latitude: lat, longitude: lng) }
}

struct GiroRideOfferDTO: Decodable, Identifiable, Equatable {
    let deliveryId: String
    let code: String?
    let storeName: String
    let clientName: String
    let clientWhatsapp: String?
    let pickupAddr: String
    let dropoffAddr: String
    let pickup: [Double]
    let dropoff: [Double]
    let km: Double
    let value: Double
    let payment: String
    let status: String
    let driver: GiroBackendDriverDTO?

    var id: String { deliveryId }

    var pickupCoordinate: CLLocationCoordinate2D? {
        guard pickup.count >= 2 else { return nil }
        return CLLocationCoordinate2D(latitude: pickup[1], longitude: pickup[0])
    }

    var dropoffCoordinate: CLLocationCoordinate2D? {
        guard dropoff.count >= 2 else { return nil }
        return CLLocationCoordinate2D(latitude: dropoff[1], longitude: dropoff[0])
    }
}

struct GiroBackendDriverDTO: Decodable, Equatable {
    let name: String?
    let bikeModel: String?
    let rating: String?
    let ratingCount: Int?
}

struct GiroBackendUserDTO: Decodable {
    let id: Int
    let role: String
    let full_name: String?
    let store_name: String?
    let store_address: String?
    let cpf: String?
    let contact: String?
    let email: String?
    let bike_type: String?
    let bike_color: String?
    let verification_status: String?
    let rejection_reason: String?
    let blocked_until: String?
    let rating: Double?
}

enum GiroBackendRegistrationResult {
    case synced(GiroBackendUserDTO)
    case rejectedByServer(String)
    case offlineOrUnconfigured
}

@MainActor
final class GiroBackendService {
    static let shared = GiroBackendService()

    private let session: URLSession
    private let tokenService = "com.giro.backend-session"

    private var accessToken: String? {
        get {
            let query: [String: Any] = [
                kSecClass as String: kSecClassGenericPassword,
                kSecAttrService as String: tokenService,
                kSecAttrAccount as String: "access-token",
                kSecReturnData as String: true,
                kSecMatchLimit as String: kSecMatchLimitOne
            ]
            var item: CFTypeRef?
            guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess,
                  let data = item as? Data else { return nil }
            return String(data: data, encoding: .utf8)
        }
        set {
            let query: [String: Any] = [
                kSecClass as String: kSecClassGenericPassword,
                kSecAttrService as String: tokenService,
                kSecAttrAccount as String: "access-token"
            ]
            SecItemDelete(query as CFDictionary)
            guard let value = newValue, let data = value.data(using: .utf8) else { return }
            var item = query
            item[kSecValueData as String] = data
            item[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
            SecItemAdd(item as CFDictionary, nil)
        }
    }

    private init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 25
        config.timeoutIntervalForResource = 45
        self.session = URLSession(configuration: config)
    }

    var baseURL: URL? {
        if let raw = Bundle.main.object(forInfoDictionaryKey: "GIRO_API_BASE_URL") as? String {
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty, !trimmed.contains("$("), let url = URL(string: trimmed) {
                return url
            }
        }
        #if targetEnvironment(simulator)
        return URL(string: "http://localhost:3081")
        #else
        return URL(string: "https://api.giroentregas.online")
        #endif
    }

    func registerAccount(_ account: GiroLocalAccount) async -> GiroBackendRegistrationResult {
        guard let base = baseURL else {
            return .offlineOrUnconfigured
        }

        let endpoint = base.appendingPathComponent("api/auth/register")
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        var payload: [String: Any] = [
            "role": account.role == .cyclist ? "driver" : "store",
            "fullName": account.name,
            "cpf": account.document,
            "email": account.contact.lowercased(),
            "contact": account.contact,
            "password": account.password,
            "transportType": "Bicicleta",
            "lgpdConsent": true
        ]

        if let storeName = account.storeName {
            payload["storeName"] = storeName
        }
        if let storeAddress = account.storeAddress {
            payload["storeAddress"] = storeAddress
        }
        if let bikeType = account.bikeType {
            payload["bikeType"] = bikeType
        }
        if let bikeColor = account.bikeColor {
            payload["bikeColor"] = bikeColor
        }
        if let facialData = account.facialPhotoData {
            payload["facialPhotoBase64"] = "data:image/jpeg;base64,\(facialData.base64EncodedString())"
        }
        if let bikeData = account.bikePhotoData {
            payload["transportPhotoBase64"] = "data:image/png;base64,\(bikeData.base64EncodedString())"
        }

        do {
            request.httpBody = try JSONSerialization.data(withJSONObject: payload)
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse else {
                return .offlineOrUnconfigured
            }

            if (200...299).contains(http.statusCode) {
                struct RegisterResponse: Decodable {
                    let token: String
                    let user: GiroBackendUserDTO
                }
                if let decoded = try? JSONDecoder().decode(RegisterResponse.self, from: data) {
                    accessToken = decoded.token
                    return .synced(decoded.user)
                }
                return .offlineOrUnconfigured
            }

            if let errObj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let message = errObj["error"] as? String {
                return .rejectedByServer(message)
            }
            return .offlineOrUnconfigured
        } catch {
            return .offlineOrUnconfigured
        }
    }

    func fetchVerificationStatus(userId: Int?, contact: String) async -> GiroBackendUserDTO? {
        guard let base = baseURL else { return nil }
        var request = URLRequest(url: base.appendingPathComponent("api/auth/status"))
        request.httpMethod = "GET"
        addAuthorization(to: &request)

        do {
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
                return nil
            }
            struct StatusResponse: Decodable {
                let user: GiroBackendUserDTO
            }
            return try? JSONDecoder().decode(StatusResponse.self, from: data).user
        } catch {
            return nil
        }
    }

    func validateField(type: String, value: String, role: String) async -> String? {
        guard let base = baseURL else { return "Servidor indisponÃ­vel. ValidaÃ§Ã£o nÃ£o realizada." }
        let endpoint = base.appendingPathComponent("api/auth/validate")
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let payload: [String: Any] = [
            "type": type,
            "value": value,
            "role": role
        ]

        do {
            request.httpBody = try JSONSerialization.data(withJSONObject: payload)
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse else { return "Resposta invÃ¡lida do servidor. ValidaÃ§Ã£o nÃ£o realizada." }
            if (200...299).contains(http.statusCode) {
                return nil
            }
            if let errObj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let message = errObj["error"] as? String {
                return message
            }
            return "NÃ£o foi possÃ­vel validar no servidor. Tente novamente."
        } catch {
            return "Sem conexÃ£o com o servidor. ValidaÃ§Ã£o nÃ£o realizada."
        }
    }

    func loginAccount(contact: String, password: String) async -> GiroBackendUserDTO? {
        guard let base = baseURL else { return nil }
        let endpoint = base.appendingPathComponent("api/auth/login")
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let payload: [String: Any] = [
            "contact": contact,
            "email": contact.lowercased(),
            "password": password
        ]

        do {
            request.httpBody = try JSONSerialization.data(withJSONObject: payload)
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
                return nil
            }
            struct LoginResponse: Decodable {
                let token: String
                let user: GiroBackendUserDTO
            }
            guard let decoded = try? JSONDecoder().decode(LoginResponse.self, from: data) else { return nil }
            accessToken = decoded.token
            return decoded.user
        } catch {
            return nil
        }
    }

    // MARK: - Driver Real-Time Dispatch

    @discardableResult
    func setDriverOnline(
        driverId: String,
        name: String,
        bikeModel: String,
        lat: Double,
        lng: Double
    ) async -> Bool {
        let payload: [String: Any] = [
            "driverId": driverId,
            "name": name,
            "bikeModel": bikeModel,
            "lat": lat,
            "lng": lng
        ]
        guard let (data, status) = await postJSON(path: "api/driver/online", payload: payload),
              (200...299).contains(status) else {
            return false
        }
        return (try? JSONSerialization.jsonObject(with: data) as? [String: Any])?["ok"] as? Bool ?? true
    }

    func setDriverOffline(driverId: String) async {
        _ = await postJSON(path: "api/driver/offline", payload: ["driverId": driverId])
    }

    func pollRideOffer(driverId: String, lat: Double?, lng: Double?) async -> GiroRideOfferDTO? {
        guard let base = baseURL else { return nil }
        var components = URLComponents(
            url: base.appendingPathComponent("api/driver/poll-offer"),
            resolvingAgainstBaseURL: false
        )
        var queryItems = [URLQueryItem(name: "driverId", value: driverId)]
        if let lat, let lng {
            queryItems.append(URLQueryItem(name: "lat", value: String(lat)))
            queryItems.append(URLQueryItem(name: "lng", value: String(lng)))
        }
        components?.queryItems = queryItems
        guard let url = components?.url else { return nil }

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = 10
        if let token = accessToken {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }

        do {
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
                return nil
            }
            struct PollResponse: Decodable {
                let offer: GiroRideOfferDTO?
            }
            return try? JSONDecoder().decode(PollResponse.self, from: data).offer
        } catch {
            return nil
        }
    }

    func acceptRideOffer(driverId: String, deliveryId: String) async -> Bool {
        guard let (_, status) = await postJSON(
            path: "api/driver/accept-delivery",
            payload: ["driverId": driverId, "deliveryId": deliveryId]
        ) else {
            return false
        }
        return (200...299).contains(status)
    }

    func declineRideOffer(driverId: String, deliveryId: String) async {
        _ = await postJSON(
            path: "api/driver/decline-delivery",
            payload: ["driverId": driverId, "deliveryId": deliveryId]
        )
    }

    func suggestAddresses(_ query: String) async -> [GiroAddressSuggestion] {
        guard let base = baseURL, var components = URLComponents(url: base.appendingPathComponent("api/address/suggestions"), resolvingAgainstBaseURL: false) else { return [] }
        components.queryItems = [URLQueryItem(name: "q", value: query)]
        guard let url = components.url else { return [] }
        do {
            let (data, response) = try await session.data(from: url)
            guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode),
                  let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let rows = root["suggestions"] as? [[String: Any]] else { return [] }
            return rows.compactMap { row in
                guard let label = row["label"] as? String,
                      let lat = row["lat"] as? Double,
                      let lng = row["lng"] as? Double else { return nil }
                return GiroAddressSuggestion(label: label, lat: lat, lng: lng)
            }
        } catch { return [] }
    }

    func createStoreDelivery(clientName: String, clientWhatsapp: String, dropoffAddr: String, payment: String, pickupCoordinate: CLLocationCoordinate2D, dropoffCoordinate: CLLocationCoordinate2D? = nil) async -> GiroRideOfferDTO? {
        var payload: [String: Any] = [
            "clientName": clientName, "clientWhatsapp": clientWhatsapp,
            "dropoffAddr": dropoffAddr, "payment": payment,
            "pickup": [pickupCoordinate.longitude, pickupCoordinate.latitude]
        ]
        if let dropoffCoordinate { payload["dropoff"] = [dropoffCoordinate.longitude, dropoffCoordinate.latitude] }
        guard let (data, status) = await postJSON(path: "api/store/deliveries", payload: payload),
              (200...299).contains(status),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let deliveryData = try? JSONSerialization.data(withJSONObject: root["delivery"] ?? [:]) else { return nil }
        return try? JSONDecoder().decode(GiroRideOfferDTO.self, from: deliveryData)
    }

    func fetchStoreDelivery(deliveryId: String) async -> GiroRideOfferDTO? {
        guard let base = baseURL,
              let encoded = deliveryId.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) else { return nil }
        var request = URLRequest(url: base.appendingPathComponent("api/store/deliveries/\(encoded)"))
        request.httpMethod = "GET"
        addAuthorization(to: &request)
        do {
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode),
                  let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let deliveryData = try? JSONSerialization.data(withJSONObject: root["delivery"] ?? [:]) else { return nil }
            return try? JSONDecoder().decode(GiroRideOfferDTO.self, from: deliveryData)
        } catch { return nil }
    }

    func cancelStoreDelivery(deliveryId: String) async {
        _ = await postJSON(path: "api/store/deliveries/\(deliveryId)/cancel", payload: [:])
    }

    func fetchMyDeliveries() async -> [GiroRideOfferDTO] {
        guard let base = baseURL else { return [] }
        var request = URLRequest(url: base.appendingPathComponent("api/deliveries/mine"))
        request.httpMethod = "GET"
        addAuthorization(to: &request)
        do {
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode),
                  let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let rawList = root["deliveries"] as? [[String: Any]] else { return [] }
            return rawList.compactMap { item in
                guard let row = try? JSONSerialization.data(withJSONObject: item) else { return nil }
                return try? JSONDecoder().decode(GiroRideOfferDTO.self, from: row)
            }
        } catch { return [] }
    }

    func updateProfile(name: String, storeName: String?, storeAddress: String?, bikeModel: String?) async -> GiroBackendUserDTO? {
        guard let base = baseURL else { return nil }
        var request = URLRequest(url: base.appendingPathComponent("api/profile"))
        request.httpMethod = "PATCH"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        addAuthorization(to: &request)
        let payload: [String: Any] = ["name": name, "storeName": storeName ?? "", "storeAddress": storeAddress ?? "", "bikeModel": bikeModel ?? ""]
        do {
            request.httpBody = try JSONSerialization.data(withJSONObject: payload)
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else { return nil }
            struct ProfileResponse: Decodable { let user: GiroBackendUserDTO }
            return try? JSONDecoder().decode(ProfileResponse.self, from: data).user
        } catch { return nil }
    }

    func changePassword(current: String, next: String) async -> String? {
        guard let (data, status) = await postJSON(path: "api/auth/change-password", payload: ["currentPassword": current, "newPassword": next]) else {
            return "Server unavailable. Password was not changed."
        }
        if (200...299).contains(status) { return nil }
        return (try? JSONSerialization.jsonObject(with: data) as? [String: Any])?["error"] as? String ?? "Password update failed."
    }

    func rateDelivery(deliveryId: String, stars: Int, note: String = "") async -> Bool {
        guard let (_, status) = await postJSON(path: "api/ratings", payload: ["deliveryId": deliveryId, "stars": stars, "note": note]) else { return false }
        return (200...299).contains(status)
    }

    func deleteAccount() async -> Bool {
        guard let base = baseURL else { return false }
        var request = URLRequest(url: base.appendingPathComponent("api/lgpd/me"))
        request.httpMethod = "DELETE"
        addAuthorization(to: &request)
        do {
            let (_, response) = try await session.data(for: request)
            return (response as? HTTPURLResponse).map { (200...299).contains($0.statusCode) } ?? false
        } catch { return false }
    }

    func updateDeliveryStage(deliveryId: String, status: String, code: String? = nil) async -> String? {
        var payload: [String: Any] = [
            "deliveryId": deliveryId,
            "status": status
        ]
        if let code, !code.isEmpty {
            payload["code"] = code
        }
        guard let (data, httpStatus) = await postJSON(path: "api/driver/delivery-status", payload: payload) else {
            return "Não foi possível conectar ao servidor."
        }
        if (200...299).contains(httpStatus) {
            return nil
        }
        if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let error = json["error"] as? String {
            return error
        }
        return "Erro ao atualizar corrida."
    }

    private func postJSON(path: String, payload: [String: Any]) async -> (Data, Int)? {
        guard let base = baseURL else { return nil }
        var request = URLRequest(url: base.appendingPathComponent(path))
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.timeoutInterval = 12
        addAuthorization(to: &request)

        do {
            request.httpBody = try JSONSerialization.data(withJSONObject: payload)
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse else { return nil }
            return (data, http.statusCode)
        } catch {
            return nil
        }
    }

    func logout() { accessToken = nil }

    private func addAuthorization(to request: inout URLRequest) {
        if let accessToken, !accessToken.isEmpty {
            request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        }
    }
}

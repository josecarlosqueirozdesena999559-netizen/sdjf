import Foundation
import UIKit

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
        return URL(string: "http://localhost:3080")
        #else
        return URL(string: "https://messaging-socks-thin-grammar.trycloudflare.com")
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
                    let user: GiroBackendUserDTO
                }
                if let decoded = try? JSONDecoder().decode(RegisterResponse.self, from: data) {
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
        var components = URLComponents(url: base.appendingPathComponent("api/auth/status"), resolvingAgainstBaseURL: false)
        var items: [URLQueryItem] = []
        if let userId {
            items.append(URLQueryItem(name: "userId", value: String(userId)))
        }
        if !contact.isEmpty {
            items.append(URLQueryItem(name: "contact", value: contact))
        }
        components?.queryItems = items

        guard let url = components?.url else { return nil }
        var request = URLRequest(url: url)
        request.httpMethod = "GET"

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
        guard let base = baseURL else { return nil }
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
            guard let http = response as? HTTPURLResponse else { return nil }
            if (200...299).contains(http.statusCode) {
                return nil
            }
            if let errObj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let message = errObj["error"] as? String {
                return message
            }
            return nil
        } catch {
            return nil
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
                let user: GiroBackendUserDTO
            }
            return try? JSONDecoder().decode(LoginResponse.self, from: data).user
        } catch {
            return nil
        }
    }
}

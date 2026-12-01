import Foundation

enum GiroAccountRole: String, Codable, CaseIterable, Identifiable {
    case cyclist
    case store

    var id: String { rawValue }

    var title: String {
        switch self {
        case .cyclist: return "Ciclista"
        case .store: return "Loja ou comércio"
        }
    }

    var subtitle: String {
        switch self {
        case .cyclist: return "Faça entregas locais de bike com 100% do valor"
        case .store: return "Chame ciclistas para entregar pedidos da sua loja"
        }
    }

    var systemImage: String {
        switch self {
        case .cyclist: return "bicycle"
        case .store: return "storefront.fill"
        }
    }
}

enum GiroAuthRoute: Equatable {
    case welcome
    case loginContact
    case loginPassword
    case registerRole
    case registerStoreName
    case registerName
    case registerDocument
    case registerStoreAddress
    case registerContact
    case registerPassword
    case permissionLocation(isNewAccount: Bool)
    case permissionNotifications(isNewAccount: Bool)
    case authDone(isNewAccount: Bool)
}

struct GiroLocalAccount: Codable, Identifiable {
    let id: UUID
    let role: GiroAccountRole
    let name: String
    let storeName: String?
    let document: String
    let storeAddress: String?
    let contact: String
    let password: String
    let createdAt: Date
}

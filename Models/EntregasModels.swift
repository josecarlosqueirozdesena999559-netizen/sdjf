import Foundation
import CoreLocation

enum AppFlowStep: Equatable {
    case loginEmail
    case loginPassword
    case registerRole
    case registerName
    case registerCPF
    case registerTransport
    case registerFacialPhoto
    case registerTransportPhoto
    case registerPassword
    case acceptTerms
    case pushPermission
    case communityCode
    case welcomeSplash
    case main
}

enum HomeTopMode: String, CaseIterable {
    case merchants = "Lojistas"
    case drivers = "Motoristas"

    var icon: String {
        switch self {
        case .merchants: return "storefront"
        case .drivers: return "bicycle"
        }
    }
}

enum AccountRole: String, CaseIterable {
    case user = "Usuário"
    case driver = "Entregador"

    var icon: String {
        switch self {
        case .user: return "person"
        case .driver: return "bicycle"
        }
    }
}

enum TransportType: String, CaseIterable {
    case bicycle = "Bicicleta"
    case moto = "Moto"

    var icon: String {
        switch self {
        case .bicycle: return "bicycle"
        case .moto: return "motorcycle"
        }
    }
}

enum MainTab: Int, CaseIterable {
    case home = 0
    case options = 1
    case activity = 2
    case account = 3

    var title: String {
        switch self {
        case .home: return "Página ini..."
        case .options: return "Opções"
        case .activity: return "Atividade"
        case .account: return "Conta"
        }
    }

    var icon: String {
        switch self {
        case .home: return "house.fill"
        case .options: return "square.grid.2x2"
        case .activity: return "doc.text"
        case .account: return "person"
        }
    }
}

enum TrackingStage: Equatable {
    case recipientInfo
    case quote
    case searchingDriver
    case driverAssigned
    case onTheWay
    case awaitingCodeConfirmation
    case delivered
}

struct PartnerStore: Identifiable {
    let id = UUID()
    let name: String
    let category: String
    let address: String
    let etaText: String
    let icon: String
    let coordinate: CLLocationCoordinate2D
}

struct NearbyDriverPin: Identifiable {
    let id: Int
    let name: String
    let transport: TransportType
    let coordinate: CLLocationCoordinate2D
    let h3Index: String
    let plateCode: String
    let isAvailable: Bool
}

struct DeliveryTier: Identifiable, Equatable {
    let id: String
    let name: String
    let transport: TransportType
    let etaMinutes: Int
    let arrivalClock: String
    let distanceKm: Double
    let capacityLabel: String
    let price: Double
    let fuelCost: Double
    let isMostEconomical: Bool
    let icon: String
    let description: String

    var formattedPrice: String {
        String(format: "R$ %.2f", price).replacingOccurrences(of: ".", with: ",")
    }

    var formattedKm: String {
        String(format: "%.1f km", distanceKm).replacingOccurrences(of: ".", with: ",")
    }
}

struct AddressSuggestion: Identifiable, Equatable {
    let id = UUID()
    let title: String
    let subtitle: String
    let coordinate: CLLocationCoordinate2D
    let distanceKm: Double
    let isUnavailableArea: Bool

    static func == (lhs: AddressSuggestion, rhs: AddressSuggestion) -> Bool {
        lhs.id == rhs.id
    }
}

struct DeliveryOrder: Identifiable {
    let id = UUID()
    let destinationTitle: String
    let originTitle: String
    let tierName: String
    let priceText: String
    let dateText: String
    let statusText: String
}

struct DriverJobOffer: Identifiable {
    let id = UUID()
    let customerName: String
    let originAddress: String
    let destinationAddress: String
    let distanceText: String
    let earningText: String
    let itemLabel: String
    var accepted: Bool = false
}

enum PaymentOption: String, CaseIterable {
    case applePay = "Apple Pay"
    case pix = "Pix Instantâneo"
    case card = "Cartão •••• 4821"
}

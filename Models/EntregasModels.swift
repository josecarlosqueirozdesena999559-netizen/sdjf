import Foundation
import CoreLocation

enum AppFlowStep: Equatable {
    case login
    case confirmInfo
    case acceptTerms
    case pushPermission
    case communityCode
    case welcomeSplash
    case main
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

enum ServiceMode: String, CaseIterable {
    case deliveries = "EntregasLeve"
    case markets = "Mercados"

    var icon: String {
        switch self {
        case .deliveries: return "box.truck"
        case .markets: return "bag"
        }
    }
}

struct DeliveryTier: Identifiable, Equatable {
    let id: String
    let name: String
    let etaMinutes: Int
    let arrivalClock: String
    let capacityLabel: String
    let price: Double
    let icon: String
    let description: String

    var formattedPrice: String {
        String(format: "R$ %.2f", price).replacingOccurrences(of: ".", with: ",")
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

enum PaymentOption: String, CaseIterable {
    case applePay = "Apple Pay"
    case pix = "Pix Instantâneo"
    case card = "Cartão •••• 4821"
}

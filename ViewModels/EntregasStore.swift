import Foundation
import SwiftUI
import MapKit

@MainActor
final class EntregasStore: ObservableObject {
    @Published var flowStep: AppFlowStep = .login
    @Published var selectedTab: MainTab = .home
    @Published var serviceMode: ServiceMode = .deliveries

    // Dados do usuário (telas 1, 2, 3)
    @Published var phoneText: String = ""
    @Published var firstName: String = ""
    @Published var lastName: String = ""
    @Published var agreedTerms: Bool = false

    // Navegação / Modais principais
    @Published var showPlanDeliverySheet: Bool = false
    @Published var showQuoteMapScreen: Bool = false
    @Published var showCommunityModal: Bool = false
    @Published var showInboxSheet: Bool = false

    // Endereços e Cotação (telas 8, 9, 10)
    @Published var originAddress: String = "Av. Jose Milton De Morais, 329 - Vila..."
    @Published var destinationQuery: String = ""
    @Published var selectedDestination: AddressSuggestion? = nil
    @Published var selectedTierId: String = "leve_moto"
    @Published var selectedPayment: PaymentOption = .applePay
    @Published var scheduleOption: String = "Enviar agora"
    @Published var recipientOption: String = "Para mim"
    @Published var routeUnavailable: Bool = false
    @Published var activeOrderConfirmed: Bool = false
    @Published var toastMessage: String? = nil

    @Published var orders: [DeliveryOrder] = [
        DeliveryOrder(
            destinationTitle: "Newland Washington Soares",
            originTitle: "Rua João Regino, 973 - Parque",
            tierName: "Leve Moto",
            priceText: "R$ 9,94",
            dateText: "Hoje · 20:13",
            statusText: "Concluída"
        ),
        DeliveryOrder(
            destinationTitle: "Centro Logístico Pereiro",
            originTitle: "Av. Jose Milton De Morais, 329",
            tierName: "Leve Express",
            priceText: "R$ 14,50",
            dateText: "Ontem · 16:40",
            statusText: "Entregue"
        )
    ]

    let quickDestinations: [AddressSuggestion] = [
        AddressSuggestion(
            title: "Newland Washington Soares",
            subtitle: "Rua João Regino, 973 - Parque",
            coordinate: CLLocationCoordinate2D(latitude: -3.7765, longitude: -38.4810),
            distanceKm: 2.8,
            isUnavailableArea: false
        ),
        AddressSuggestion(
            title: "Shopping Iguatemi Bosque",
            subtitle: "Av. Washington Soares, 85 - Edson Queiroz",
            coordinate: CLLocationCoordinate2D(latitude: -3.7568, longitude: -38.4893),
            distanceKm: 4.1,
            isUnavailableArea: false
        ),
        AddressSuggestion(
            title: "Bom Preço Supermercado",
            subtitle: "Rua Garcia Fortunato Moreira, 120",
            coordinate: CLLocationCoordinate2D(latitude: -3.7682, longitude: -38.4940),
            distanceKm: 1.9,
            isUnavailableArea: false
        ),
        AddressSuggestion(
            title: "Zona Rural / Sem cobertura",
            subtitle: "Estrada Distrital Km 24 - Área fora de rota",
            coordinate: CLLocationCoordinate2D(latitude: -3.8120, longitude: -38.5450),
            distanceKm: 18.0,
            isUnavailableArea: true
        )
    ]

    let originCoordinate = CLLocationCoordinate2D(latitude: -3.7915, longitude: -38.4860)

    var availableTiers: [DeliveryTier] {
        let baseKm = selectedDestination?.distanceKm ?? 2.8
        let p1 = max(7.90, 5.50 + baseKm * 1.58)
        let p2 = max(11.90, 8.20 + baseKm * 2.25)
        let p3 = max(19.90, 14.00 + baseKm * 3.40)
        return [
            DeliveryTier(
                id: "leve_moto",
                name: "Leve Moto",
                etaMinutes: 4,
                arrivalClock: "20:28",
                capacityLabel: "10kg",
                price: p1,
                icon: "box.truck.fill",
                description: "Documentos, encomendas e pacotes leves"
            ),
            DeliveryTier(
                id: "leve_express",
                name: "Leve Express",
                etaMinutes: 6,
                arrivalClock: "20:32",
                capacityLabel: "25kg",
                price: p2,
                icon: "shippingbox.fill",
                description: "Entrega prioritária porta a porta"
            ),
            DeliveryTier(
                id: "leve_bau",
                name: "Leve Baú",
                etaMinutes: 11,
                arrivalClock: "20:40",
                capacityLabel: "80kg",
                price: p3,
                icon: "truck.box.fill",
                description: "Caixas grandes e compras de mercado"
            )
        ]
    }

    var selectedTier: DeliveryTier {
        availableTiers.first(where: { $0.id == selectedTierId }) ?? availableTiers[0]
    }

    var filteredSuggestions: [AddressSuggestion] {
        let q = destinationQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        if q.isEmpty { return quickDestinations }
        let matches = quickDestinations.filter {
            $0.title.localizedCaseInsensitiveContains(q) || $0.subtitle.localizedCaseInsensitiveContains(q)
        }
        if !matches.isEmpty { return matches }
        return [
            AddressSuggestion(
                title: q,
                subtitle: "Endereço pesquisado · Região Metropolitana",
                coordinate: CLLocationCoordinate2D(latitude: -3.7765, longitude: -38.4810),
                distanceKm: 3.4,
                isUnavailableArea: q.localizedCaseInsensitiveContains("indispon") || q.localizedCaseInsensitiveContains("rural")
            )
        ]
    }

    func selectDestinationAndOpenQuote(_ suggestion: AddressSuggestion) {
        selectedDestination = suggestion
        routeUnavailable = suggestion.isUnavailableArea
        activeOrderConfirmed = false
        showPlanDeliverySheet = false
        showQuoteMapScreen = true
    }

    func confirmDeliveryOrder() {
        guard let dest = selectedDestination else { return }
        let tier = selectedTier
        let newOrder = DeliveryOrder(
            destinationTitle: dest.title,
            originTitle: originAddress,
            tierName: tier.name,
            priceText: tier.formattedPrice,
            dateText: "Agora",
            statusText: "Entregador a caminho"
        )
        orders.insert(newOrder, at: 0)
        activeOrderConfirmed = true
        showToast("Entrega \(tier.name) solicitada com sucesso!")
    }

    func advanceFromWelcomeSplash() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) { [weak self] in
            guard let self, self.flowStep == .welcomeSplash else { return }
            withAnimation(.easeInOut(duration: 0.25)) {
                self.flowStep = .main
            }
        }
    }

    func showToast(_ message: String) {
        toastMessage = message
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.6) { [weak self] in
            if self?.toastMessage == message {
                self?.toastMessage = nil
            }
        }
    }

    func resetToLogin() {
        showQuoteMapScreen = false
        showPlanDeliverySheet = false
        agreedTerms = false
        flowStep = .login
    }
}

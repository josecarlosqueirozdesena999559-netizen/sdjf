import Foundation
import SwiftUI
import MapKit

@MainActor
final class EntregasStore: ObservableObject {
    @Published var flowStep: AppFlowStep = .loginEmail
    @Published var selectedTab: MainTab = .home
    @Published var serviceMode: ServiceMode = .deliveries

    // Autenticação apenas por e-mail + senha
    @Published var emailText: String = ""
    @Published var passwordText: String = ""

    // Cadastro passo a passo (Usuário ou Entregador)
    @Published var accountRole: AccountRole = .user
    @Published var fullName: String = ""
    @Published var cpfText: String = ""
    @Published var transportType: TransportType = .bicycle
    @Published var facialPhotoData: Data? = nil
    @Published var transportPhotoData: Data? = nil
    @Published var agreedTerms: Bool = false

    // Navegação / Modais principais
    @Published var showPlanDeliverySheet: Bool = false
    @Published var showQuoteMapScreen: Bool = false
    @Published var showCommunityModal: Bool = false
    @Published var showInboxSheet: Bool = false

    // Endereços e Cotação
    @Published var originAddress: String = "Av. Jose Milton De Morais, 329 - Vila..."
    @Published var destinationQuery: String = ""
    @Published var selectedDestination: AddressSuggestion? = nil
    @Published var selectedTierId: String = "leve_bike"
    @Published var selectedPayment: PaymentOption = .applePay
    @Published var scheduleOption: String = "Enviar agora"
    @Published var recipientOption: String = "Para mim"
    @Published var routeUnavailable: Bool = false
    @Published var activeOrderConfirmed: Bool = false
    @Published var driverOnline: Bool = true
    @Published var toastMessage: String? = nil

    @Published var driverJobs: [DriverJobOffer] = [
        DriverJobOffer(
            customerName: "Ana Paula",
            originAddress: "Av. Jose Milton De Morais, 329",
            destinationAddress: "Newland Washington Soares",
            distanceText: "2,8 km · Bicicleta",
            earningText: "R$ 9,94",
            itemLabel: "Pacote leve (2 kg)"
        ),
        DriverJobOffer(
            customerName: "Carlos Eduardo",
            originAddress: "Rua João Regino, 973",
            destinationAddress: "Shopping Iguatemi Bosque",
            distanceText: "4,1 km · Moto",
            earningText: "R$ 14,50",
            itemLabel: "Envelope lacrado"
        )
    ]

    @Published var orders: [DeliveryOrder] = [
        DeliveryOrder(
            destinationTitle: "Newland Washington Soares",
            originTitle: "Rua João Regino, 973 - Parque",
            tierName: "Leve Bike",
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
        let p3 = max(16.90, 11.50 + baseKm * 2.95)
        return [
            DeliveryTier(
                id: "leve_bike",
                name: "Leve Bike",
                etaMinutes: 4,
                arrivalClock: "20:28",
                capacityLabel: "8kg",
                price: p1,
                icon: "bicycle",
                description: "Entregas rápidas de bicicleta na sua região"
            ),
            DeliveryTier(
                id: "leve_express",
                name: "Leve Moto",
                etaMinutes: 6,
                arrivalClock: "20:32",
                capacityLabel: "20kg",
                price: p2,
                icon: "motorcycle",
                description: "Entrega prioritária porta a porta"
            ),
            DeliveryTier(
                id: "leve_pacotes",
                name: "Leve Pacotes",
                etaMinutes: 10,
                arrivalClock: "20:38",
                capacityLabel: "30kg",
                price: p3,
                icon: "shippingbox.fill",
                description: "Caixas e compras de mercado"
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

    func formatCPF(_ raw: String) -> String {
        let digits = String(raw.filter(\.isNumber).prefix(11))
        var out = ""
        for (idx, ch) in digits.enumerated() {
            if idx == 3 || idx == 6 { out.append(".") }
            if idx == 9 { out.append("-") }
            out.append(ch)
        }
        return out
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

    func acceptDriverJob(_ id: UUID) {
        guard let idx = driverJobs.firstIndex(where: { $0.id == id }) else { return }
        driverJobs[idx].accepted = true
        let job = driverJobs[idx]
        orders.insert(
            DeliveryOrder(
                destinationTitle: job.destinationAddress,
                originTitle: job.originAddress,
                tierName: transportType.rawValue,
                priceText: job.earningText,
                dateText: "Agora",
                statusText: "Em entrega"
            ),
            at: 0
        )
        showToast("Corrida aceita! Siga para a coleta.")
    }

    func advanceFromWelcomeSplash() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { [weak self] in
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
        flowStep = .loginEmail
    }
}

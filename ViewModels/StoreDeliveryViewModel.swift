import SwiftUI
import UIKit
import CoreLocation

enum StoreDeliveryPhase: Equatable {
    case idle
    case composing
    case searching
    case comingToStore
    case arrivedAtStore
    case outForDelivery
    case delivered
}

enum StoreDeliveryStatus: String, Codable, Sendable {
    case emRota = "em_rota"
    case entregue = "entregue"

    var label: String {
        switch self {
        case .emRota: return "Em rota"
        case .entregue: return "Entregue"
        }
    }
}

struct StoreDeliveryRecord: Identifiable, Codable, Sendable {
    let id: UUID
    let code: String
    let clientName: String
    let clientWhatsapp: String
    let address: String
    let payment: String
    let value: Double
    let distanceKm: Double
    let riderName: String
    let dateText: String
    var status: StoreDeliveryStatus
}

@MainActor
final class StoreDeliveryViewModel: ObservableObject {
    @Published var phase: StoreDeliveryPhase = .idle
    @Published var deliveries: [StoreDeliveryRecord] = []

    // Compose fields
    @Published var clientName: String = ""
    @Published var clientWhatsapp: String = ""
    @Published var dropoffAddress: String = ""
    @Published var addressSuggestions: [GiroAddressSuggestion] = []
    @Published var dispatchError: String?
    var selectedDropoffCoordinate: CLLocationCoordinate2D?
    private var addressSuggestionTask: Task<Void, Never>?
    @Published var paymentMethod: String = "Pix"

    // Active delivery tracking
    @Published var activeDelivery: StoreDeliveryRecord?
    @Published var remainingMetersToStore: Int = 350
    @Published var riderAverageRating: Double = 0
    @Published var riderRatingsCount: Int = 0
    @Published var didRateActiveRider: Bool = false
    @Published var acceptedDriverBikeImage: UIImage?
    @Published var acceptedDriverBikeModel: String = ""

    private let deliveriesKey = "giro_store_deliveries_v1"
    private let riderScoresKey = "giro_store_rider_scores_v1"
    private var lifecycleTask: Task<Void, Never>?

    init() {
        UserDefaults.standard.removeObject(forKey: "giro_store_deliveries_v1")
        UserDefaults.standard.removeObject(forKey: "giro_store_rider_scores_v1")
        Task { await refreshFromServer() }
    }

    var liveDeliveries: [StoreDeliveryRecord] {
        deliveries.filter { $0.status == .emRota }
    }

    var completedDeliveries: [StoreDeliveryRecord] {
        deliveries.filter { $0.status == .entregue }
    }

    func openCompose() {
        withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) {
            phase = .composing
        }
    }

    func cancelCompose() {
        GiroKeyboard.dismiss()
        withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) {
            phase = .idle
        }
    }

    func updateDropoffAddress(_ value: String) {
        dropoffAddress = value
        selectedDropoffCoordinate = nil
        addressSuggestionTask?.cancel()
        let query = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard query.count >= 3 else { addressSuggestions = []; return }
        addressSuggestionTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 350_000_000)
            guard !Task.isCancelled else { return }
            let values = await GiroBackendService.shared.suggestAddresses(query)
            guard !Task.isCancelled else { return }
            self?.addressSuggestions = values
        }
    }

    func selectDropoffAddress(_ value: GiroAddressSuggestion) {
        addressSuggestionTask?.cancel()
        addressSuggestions = []
        dropoffAddress = value.label
        selectedDropoffCoordinate = value.coordinate
    }

    func callCyclist(voice: VoiceNavigator, pickupCoordinate: CLLocationCoordinate2D?) {
        let cleanClient = clientName.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanAddress = dropoffAddress.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanClient.isEmpty, !cleanAddress.isEmpty else { return }
        guard let pickupCoordinate else { dispatchError = "Ative a localizacao precisa da loja para chamar o ciclista."; return }
        dispatchError = nil
        GiroKeyboard.dismiss()
        lifecycleTask?.cancel()
        withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) { phase = .searching }
        lifecycleTask = Task {
            guard let offer = await GiroBackendService.shared.createStoreDelivery(
                clientName: cleanClient, clientWhatsapp: clientWhatsapp.filter(\.isNumber),
                dropoffAddr: cleanAddress, payment: paymentMethod,
                pickupCoordinate: pickupCoordinate,
                dropoffCoordinate: selectedDropoffCoordinate
            ) else {
                dispatchError = "Nao foi possivel criar a entrega no servidor. Confira a conexao da loja."
                phase = .composing
                return
            }
            dispatchError = nil
            selectedDropoffCoordinate = offer.dropoffCoordinate ?? selectedDropoffCoordinate
            let record = Self.record(from: offer)
            activeDelivery = record
            didRateActiveRider = false
            deliveries.insert(record, at: 0)
            saveDeliveries()
            await pollActiveDelivery(voice: voice)
        }
    }

    private func pollActiveDelivery(voice: VoiceNavigator) async {
        guard let id = activeDelivery?.id.uuidString else { return }
        var pollFailures = 0
        while !Task.isCancelled {
            guard let remote = await GiroBackendService.shared.fetchStoreDelivery(deliveryId: id) else {
                pollFailures += 1
                if pollFailures >= 4 { dispatchError = "Sem resposta do servidor; confira a conexao da loja." }
                try? await Task.sleep(nanoseconds: 2_000_000_000)
                continue
            }
            pollFailures = 0
            dispatchError = nil
            let record = Self.record(from: remote)
            activeDelivery = record
            if remote.status != "searching" {
                riderRatingsCount = remote.driver?.ratingCount ?? 0
                acceptedDriverBikeModel = remote.driver?.bikeModel ?? ""
                riderAverageRating = Double((remote.driver?.rating ?? "").replacingOccurrences(of: ",", with: ".")) ?? 0
            }
            await MainActor.run {
                if let idx = deliveries.firstIndex(where: { $0.id == record.id }) { deliveries[idx] = record }
            }
            switch remote.status {
            case "accepted": phase = .comingToStore
            case "arrived": phase = .arrivedAtStore
            case "out_for_delivery": phase = .outForDelivery
            case "delivered": phase = .delivered
            default: phase = .searching
            }
            if ["delivered", "cancelled_by_user", "cancelled_by_driver"].contains(remote.status) { break }
            try? await Task.sleep(nanoseconds: 2_000_000_000)
        }
    }

    private static func record(from offer: GiroRideOfferDTO) -> StoreDeliveryRecord {
        StoreDeliveryRecord(
            id: UUID(uuidString: offer.deliveryId) ?? UUID(), code: offer.code ?? "",
            clientName: offer.clientName, clientWhatsapp: offer.clientWhatsapp ?? "",
            address: offer.dropoffAddr, payment: offer.payment, value: offer.value,
            distanceKm: offer.km, riderName: offer.driver?.name ?? "", dateText: Date().formatted(date: .abbreviated, time: .shortened),
            status: offer.status == "delivered" ? .entregue : .emRota
        )
    }

    func refreshFromServer() async {
        let remote = await GiroBackendService.shared.fetchMyDeliveries()
        deliveries = remote.map(Self.record(from:))
    }

    func cancelSearch() {
        lifecycleTask?.cancel()
        if let id = activeDelivery?.id.uuidString { Task { await GiroBackendService.shared.cancelStoreDelivery(deliveryId: id) } }
        activeDelivery = nil
        withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) { phase = .composing }
    }

    func confirmArrivedNow(voice: VoiceNavigator) {
        guard let id = activeDelivery?.id.uuidString else { return }
        Task { _ = await GiroBackendService.shared.updateDeliveryStage(deliveryId: id, status: "arrived") }
    }

    func startDeliveryToCustomer(voice: VoiceNavigator) {
        guard let id = activeDelivery?.id.uuidString else { return }
        Task { _ = await GiroBackendService.shared.updateDeliveryStage(deliveryId: id, status: "started") }
    }

    func completeActiveDelivery(voice: VoiceNavigator) {
        guard let active = activeDelivery else { return }
        Task {
            _ = await GiroBackendService.shared.updateDeliveryStage(deliveryId: active.id.uuidString, status: "completed", code: active.code)
            await refreshFromServer()
        }
    }

    func rateActiveRider(stars: Int) {
        guard let id = activeDelivery?.id.uuidString else { return }
        Task {
            didRateActiveRider = await GiroBackendService.shared.rateDelivery(deliveryId: id, stars: stars)
            await refreshFromServer()
        }
    }

    func resetForNewDelivery() {
        lifecycleTask?.cancel()
        activeDelivery = nil
        clientName = ""
        clientWhatsapp = ""
        dropoffAddress = ""
        didRateActiveRider = false
        withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) {
            phase = .idle
        }
    }

    func whatsappURL(for delivery: StoreDeliveryRecord) -> URL? {
        let digits = delivery.clientWhatsapp.filter(\.isNumber)
        guard digits.count >= 10 else { return nil }
        let phone = digits.hasPrefix("55") ? digits : "55\(digits)"
        let msg = "Olá \(delivery.clientName)! Sua entrega está a caminho de bike pelo GIRO. Informe o código \(delivery.code) ao ciclista ao receber."
        guard let encoded = msg.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) else { return nil }
        return URL(string: "https://wa.me/\(phone)?text=\(encoded)")
    }

    // MARK: - Persistence
    private func loadDeliveries() { deliveries = [] }

    private func saveDeliveries() { UserDefaults.standard.removeObject(forKey: deliveriesKey) }

    private func loadRiderScores() -> [Int] { [] }

    private func loadRiderRatings() { riderAverageRating = 0; riderRatingsCount = 0 }

    private func applyRiderScores(_ scores: [Int]) { riderRatingsCount = 0; riderAverageRating = 0 }
}

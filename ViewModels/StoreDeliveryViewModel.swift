import SwiftUI
import UIKit

enum StoreDeliveryPhase: Equatable {
    case idle
    case composing
    case searching
    case comingToStore
    case arrivedAtStore
    case outForDelivery
    case delivered
}

enum StoreDeliveryStatus: String, Codable {
    case emRota = "em_rota"
    case entregue = "entregue"

    var label: String {
        switch self {
        case .emRota: return "Em rota"
        case .entregue: return "Entregue"
        }
    }
}

struct StoreDeliveryRecord: Identifiable, Codable {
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
    @Published var paymentMethod: String = "Pix"

    // Active delivery tracking
    @Published var activeDelivery: StoreDeliveryRecord?
    @Published var remainingMetersToStore: Int = 350
    @Published var riderAverageRating: Double = 4.9
    @Published var riderRatingsCount: Int = 5
    @Published var didRateActiveRider: Bool = false
    @Published var acceptedDriverBikeImage: UIImage?
    @Published var acceptedDriverBikeModel: String = "Bicicleta urbana"

    private let deliveriesKey = "giro_store_deliveries_v1"
    private let riderScoresKey = "giro_store_rider_scores_v1"
    private var lifecycleTask: Task<Void, Never>?

    init() {
        loadDeliveries()
        loadRiderRatings()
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

    func callCyclist(voice: VoiceNavigator) {
        let cleanClient = clientName.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanAddress = dropoffAddress.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanClient.isEmpty, !cleanAddress.isEmpty else { return }

        GiroKeyboard.dismiss()
        lifecycleTask?.cancel()

        let numericCode = String(Int.random(in: 1000...9999))
        let cleanPhone = clientWhatsapp.filter(\.isNumber)
        let nowFormatter = DateFormatter()
        nowFormatter.dateFormat = "HH:mm"

        let newDelivery = StoreDeliveryRecord(
            id: UUID(),
            code: numericCode,
            clientName: cleanClient,
            clientWhatsapp: cleanPhone,
            address: cleanAddress,
            payment: paymentMethod,
            value: 6.00,
            distanceKm: 1.3,
            riderName: "Mateus Silva",
            dateText: "Hoje · \(nowFormatter.string(from: Date()))",
            status: .emRota
        )

        activeDelivery = newDelivery
        didRateActiveRider = false
        remainingMetersToStore = 350
        acceptedDriverBikeModel = UserDefaults.standard.string(forKey: "giro_driver_bike_model_v1") ?? "Bicicleta urbana"
        if let pngData = UserDefaults.standard.data(forKey: "giro_driver_bike_photo_png_v1"),
           let cutout = UIImage(data: pngData) {
            acceptedDriverBikeImage = cutout
        } else {
            acceptedDriverBikeImage = nil
        }

        withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) {
            phase = .searching
        }

        lifecycleTask = Task {
            try? await Task.sleep(nanoseconds: 2_600_000_000)
            guard !Task.isCancelled else { return }

            deliveries.insert(newDelivery, at: 0)
            saveDeliveries()

            withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) {
                phase = .comingToStore
            }
            voice.speak("Seu motorista aceitou a corrida e está a 350 metros de você.")

            try? await Task.sleep(nanoseconds: 3_500_000_000)
            guard !Task.isCancelled else { return }
            remainingMetersToStore = 120
            voice.speak("Seu motorista está a 120 metros de você.")

            try? await Task.sleep(nanoseconds: 3_500_000_000)
            guard !Task.isCancelled else { return }
            remainingMetersToStore = 0
            withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) {
                phase = .arrivedAtStore
            }
            voice.speak("Seu motorista acabou de chegar na loja.")
        }
    }

    func cancelSearch() {
        lifecycleTask?.cancel()
        activeDelivery = nil
        withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) {
            phase = .composing
        }
    }

    func confirmArrivedNow(voice: VoiceNavigator) {
        lifecycleTask?.cancel()
        remainingMetersToStore = 0
        withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) {
            phase = .arrivedAtStore
        }
        voice.speak("Seu motorista acabou de chegar na loja.")
    }

    func startDeliveryToCustomer(voice: VoiceNavigator) {
        lifecycleTask?.cancel()
        withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) {
            phase = .outForDelivery
        }
        voice.speak("Entrega iniciada. Seu motorista saiu para o endereço da cliente.")

        lifecycleTask = Task {
            try? await Task.sleep(nanoseconds: 7_500_000_000)
            guard !Task.isCancelled else { return }
            completeActiveDelivery(voice: voice)
        }
    }

    func completeActiveDelivery(voice: VoiceNavigator) {
        lifecycleTask?.cancel()
        if let active = activeDelivery,
           let idx = deliveries.firstIndex(where: { $0.id == active.id }) {
            deliveries[idx].status = .entregue
            activeDelivery = deliveries[idx]
            saveDeliveries()
        }

        withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) {
            phase = .delivered
        }
        let client = activeDelivery?.clientName ?? "a cliente"
        voice.speak("Sua encomenda foi entregue para \(client).")
    }

    func rateActiveRider(stars: Int) {
        var scores = loadRiderScores()
        scores.append(max(1, min(5, stars)))
        UserDefaults.standard.set(scores, forKey: riderScoresKey)
        applyRiderScores(scores)
        didRateActiveRider = true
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
    private func loadDeliveries() {
        if let data = UserDefaults.standard.data(forKey: deliveriesKey),
           let decoded = try? JSONDecoder().decode([StoreDeliveryRecord].self, from: data) {
            deliveries = decoded
            return
        }
        deliveries = [
            StoreDeliveryRecord(
                id: UUID(),
                code: "2040",
                clientName: "Camila Rodrigues",
                clientWhatsapp: "88997412205",
                address: "Rua Cosme Carlos do Nascimento, 88",
                payment: "Pix",
                value: 6.00,
                distanceKm: 1.4,
                riderName: "Mateus Silva",
                dateText: "Hoje · 16:40",
                status: .entregue
            )
        ]
    }

    private func saveDeliveries() {
        if let encoded = try? JSONEncoder().encode(deliveries) {
            UserDefaults.standard.set(encoded, forKey: deliveriesKey)
        }
    }

    private func loadRiderScores() -> [Int] {
        let saved = UserDefaults.standard.array(forKey: riderScoresKey) as? [Int]
        return (saved?.isEmpty == false) ? saved! : [5, 5, 5, 4, 5]
    }

    private func loadRiderRatings() {
        applyRiderScores(loadRiderScores())
    }

    private func applyRiderScores(_ scores: [Int]) {
        let sum = scores.reduce(0, +)
        riderRatingsCount = scores.count
        riderAverageRating = scores.isEmpty ? 5.0 : Double(sum) / Double(scores.count)
    }
}

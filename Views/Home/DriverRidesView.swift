import SwiftUI

enum DriverRideStatus: String, Codable {
    case completed
    case cancelledByUser
    case cancelledByDriver

    var label: String {
        switch self {
        case .completed: return "Concluída"
        case .cancelledByUser: return "Cancelada pelo cliente"
        case .cancelledByDriver: return "Cancelada por você"
        }
    }

    var isCancelled: Bool {
        self != .completed
    }
}

struct DriverRideRecord: Identifiable, Codable {
    let id: UUID
    let code: String
    let storeName: String
    let pickupAddress: String
    let clientName: String
    let dropoffAddress: String
    let distanceKm: Double
    let value: Double
    let payment: String
    let dateText: String
    let status: DriverRideStatus
}

enum DriverRideFilter: String, CaseIterable {
    case all = "Todas"
    case completed = "Concluídas"
    case cancelled = "Canceladas"
}

struct DriverRidesView: View {
    @State private var filter: DriverRideFilter = .all
    @State private var selectedRide: DriverRideRecord?

    // Only rides completed or cancelled after driver accepted/confirmed
    private let rides: [DriverRideRecord] = [
        DriverRideRecord(
            id: UUID(),
            code: "4829",
            storeName: "Padaria Central",
            pickupAddress: "Av. Paulista, 1374",
            clientName: "Fernanda Oliveira",
            dropoffAddress: "Rua Coronel Porto, 140",
            distanceKm: 1.2,
            value: 5.50,
            payment: "Pix",
            dateText: "Hoje · 18:15",
            status: .completed
        ),
        DriverRideRecord(
            id: UUID(),
            code: "7314",
            storeName: "Farmácia Vida",
            pickupAddress: "Rua São Vicente, 298",
            clientName: "Camila Rodrigues",
            dropoffAddress: "Av. Central, 320",
            distanceKm: 1.8,
            value: 6.50,
            payment: "Dinheiro",
            dateText: "Hoje · 16:40",
            status: .completed
        ),
        DriverRideRecord(
            id: UUID(),
            code: "9205",
            storeName: "Café da Praça",
            pickupAddress: "Praça da Matriz, 44",
            clientName: "Rafael Mendes",
            dropoffAddress: "Rua São Judas Tadeu, 210",
            distanceKm: 0.9,
            value: 0.00,
            payment: "Pix",
            dateText: "Hoje · 14:10",
            status: .cancelledByUser
        ),
        DriverRideRecord(
            id: UUID(),
            code: "6180",
            storeName: "Mercado Bom Preço",
            pickupAddress: "Rua Cosme Carlos, 88",
            clientName: "Lucas Andrade",
            dropoffAddress: "Rua Padre Cícero, 512",
            distanceKm: 2.1,
            value: 0.00,
            payment: "Pix",
            dateText: "Ontem · 19:05",
            status: .cancelledByDriver
        )
    ]

    private var filteredRides: [DriverRideRecord] {
        switch filter {
        case .all:
            return rides
        case .completed:
            return rides.filter { $0.status == .completed }
        case .cancelled:
            return rides.filter { $0.status.isCancelled }
        }
    }

    private var totalEarned: Double {
        rides.filter { $0.status == .completed }.reduce(0) { $0 + $1.value }
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 26) {
                // Header
                VStack(alignment: .leading, spacing: 6) {
                    Text("Corridas")
                        .font(.giro(30, weight: .heavy))
                        .tracking(-0.7)
                        .foregroundStyle(GiroColors.textPrimary)

                    Text("Total recebido: \(formatBRL(totalEarned))")
                        .font(.giro(15, weight: .semibold))
                        .foregroundStyle(GiroColors.accent)
                }
                .padding(.top, 14)

                // Clean Text-Only Filter Bar (Zero Boxes / Pills / Lines)
                HStack(spacing: 22) {
                    ForEach(DriverRideFilter.allCases, id: \.self) { item in
                        Button {
                            withAnimation(.easeOut(duration: 0.18)) {
                                filter = item
                            }
                        } label: {
                            Text(item.rawValue)
                                .font(.giro(14.5, weight: filter == item ? .bold : .medium))
                                .foregroundStyle(filter == item ? GiroColors.accent : GiroColors.textSecondary)
                        }
                    }
                    Spacer()
                }

                // Clean Open List (Zero Lines, Zero Squares, Zero Rectangles)
                if filteredRides.isEmpty {
                    Text("Nenhuma corrida encontrada.")
                        .font(.giro(15, weight: .regular))
                        .foregroundStyle(GiroColors.textSecondary)
                        .padding(.top, 24)
                } else {
                    VStack(alignment: .leading, spacing: 24) {
                        ForEach(filteredRides) { ride in
                            Button {
                                selectedRide = ride
                            } label: {
                                HStack(alignment: .top, spacing: 14) {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text("\(ride.storeName) → \(ride.clientName)")
                                            .font(.giro(16, weight: .bold))
                                            .foregroundStyle(GiroColors.textPrimary)
                                            .multilineTextAlignment(.leading)

                                        Text(ride.dropoffAddress)
                                            .font(.giro(13.5, weight: .regular))
                                            .foregroundStyle(GiroColors.textSecondary)
                                            .lineLimit(1)

                                        HStack(spacing: 8) {
                                            Text(ride.status.label)
                                                .font(.giro(12.5, weight: .semibold))
                                                .foregroundStyle(ride.status.isCancelled ? GiroColors.danger : GiroColors.accent)

                                            Text("·")
                                                .foregroundStyle(GiroColors.textSecondary)

                                            Text(ride.dateText)
                                                .font(.giro(12.5, weight: .regular))
                                                .foregroundStyle(GiroColors.textSecondary)
                                        }
                                        .padding(.top, 2)
                                    }

                                    Spacer()

                                    VStack(alignment: .trailing, spacing: 4) {
                                        Text(ride.status.isCancelled ? "R$ 0,00" : "+ \(formatBRL(ride.value))")
                                            .font(.giro(16, weight: .heavy))
                                            .foregroundStyle(ride.status.isCancelled ? GiroColors.textSecondary : GiroColors.accent)

                                        Text(ride.payment)
                                            .font(.giro(12, weight: .medium))
                                            .foregroundStyle(GiroColors.textSecondary)
                                    }
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(GiroScaleButtonStyle())
                        }
                    }
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 32)
        }
        .background(GiroColors.background.ignoresSafeArea())
        .sheet(item: $selectedRide) { ride in
            DriverRideDetailSheet(ride: ride)
                .preferredColorScheme(.dark)
        }
    }

    private func formatBRL(_ value: Double) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.locale = Locale(identifier: "pt_BR")
        return formatter.string(from: NSNumber(value: value)) ?? "R$ 0,00"
    }
}

// MARK: - Clean Ride Info Detail Sheet (No Boxes / No Lines)
private struct DriverRideDetailSheet: View {
    @Environment(\.dismiss) private var dismiss
    let ride: DriverRideRecord

    var body: some View {
        VStack(alignment: .leading, spacing: 26) {
            HStack {
                GiroBackButton {
                    dismiss()
                }
                Spacer()
            }
            .padding(.top, 12)

            VStack(alignment: .leading, spacing: 6) {
                Text(ride.status.label)
                    .font(.giro(13.5, weight: .bold))
                    .foregroundStyle(ride.status.isCancelled ? GiroColors.danger : GiroColors.accent)

                Text(ride.status.isCancelled ? "R$ 0,00" : formatBRL(ride.value))
                    .font(.giro(34, weight: .heavy))
                    .tracking(-0.8)
                    .foregroundStyle(ride.status.isCancelled ? GiroColors.textSecondary : GiroColors.accent)

                Text("\(ride.dateText) · \(String(format: "%.1f", ride.distanceKm).replacingOccurrences(of: ".", with: ",")) km · \(ride.payment)")
                    .font(.giro(14, weight: .medium))
                    .foregroundStyle(GiroColors.textSecondary)
            }

            VStack(alignment: .leading, spacing: 20) {
                detailRow(label: "Retirada", title: ride.storeName, subtitle: ride.pickupAddress)
                detailRow(label: "Entrega", title: ride.clientName, subtitle: ride.dropoffAddress)
                detailRow(label: "Código da entrega", title: ride.code, subtitle: ride.status.isCancelled ? "Corrida cancelada após confirmação" : "Entrega confirmada com código")
            }

            Spacer()
        }
        .padding(.horizontal, 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(GiroColors.background.ignoresSafeArea())
    }

    private func detailRow(label: String, title: String, subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label)
                .font(.giro(12, weight: .semibold))
                .foregroundStyle(GiroColors.textSecondary)
            Text(title)
                .font(.giro(17, weight: .bold))
                .foregroundStyle(GiroColors.textPrimary)
            Text(subtitle)
                .font(.giro(14, weight: .regular))
                .foregroundStyle(GiroColors.textSecondary)
        }
    }

    private func formatBRL(_ value: Double) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.locale = Locale(identifier: "pt_BR")
        return formatter.string(from: NSNumber(value: value)) ?? "R$ 0,00"
    }
}

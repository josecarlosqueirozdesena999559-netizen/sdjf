import SwiftUI

enum StoreDeliveryFilterTab: String, CaseIterable {
    case emRota = "Em rota"
    case entregues = "Entregues"
}

struct StoreDeliveriesView: View {
    @ObservedObject var storeVM: StoreDeliveryViewModel
    let onTrackOnMap: () -> Void

    @State private var selectedFilter: StoreDeliveryFilterTab = .emRota
    @State private var selectedDelivery: StoreDeliveryRecord?

    private var displayedDeliveries: [StoreDeliveryRecord] {
        switch selectedFilter {
        case .emRota: return storeVM.liveDeliveries
        case .entregues: return storeVM.completedDeliveries
        }
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 26) {
                // Header
                VStack(alignment: .leading, spacing: 6) {
                    Text("Entregas")
                        .font(.giro(30, weight: .heavy))
                        .tracking(-0.7)
                        .foregroundStyle(GiroColors.textPrimary)

                    Text("\(storeVM.liveDeliveries.count) em rota · \(storeVM.completedDeliveries.count) entregues")
                        .font(.giro(14.5, weight: .semibold))
                        .foregroundStyle(GiroColors.textSecondary)
                }
                .padding(.top, 14)

                // Clean Text-Only Tabs (Separated: Em rota / Entregues, Zero Boxes/Lines)
                HStack(spacing: 24) {
                    ForEach(StoreDeliveryFilterTab.allCases, id: \.self) { tab in
                        Button {
                            withAnimation(.easeOut(duration: 0.18)) {
                                selectedFilter = tab
                            }
                        } label: {
                            let count = tab == .emRota ? storeVM.liveDeliveries.count : storeVM.completedDeliveries.count
                            Text("\(tab.rawValue) (\(count))")
                                .font(.giro(15, weight: selectedFilter == tab ? .bold : .medium))
                                .foregroundStyle(selectedFilter == tab ? GiroColors.accent : GiroColors.textSecondary)
                        }
                    }
                    Spacer()
                }

                // Clean Open List (Zero Lines, Zero Squares, Zero Rectangles)
                if displayedDeliveries.isEmpty {
                    Text(
                        selectedFilter == .emRota
                            ? "Nenhuma entrega em rota no momento."
                            : "Nenhuma entrega concluída ainda."
                    )
                    .font(.giro(15, weight: .regular))
                    .foregroundStyle(GiroColors.textSecondary)
                    .padding(.top, 20)
                } else {
                    VStack(alignment: .leading, spacing: 24) {
                        ForEach(displayedDeliveries) { item in
                            Button {
                                selectedDelivery = item
                            } label: {
                                HStack(alignment: .top, spacing: 14) {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(item.clientName)
                                            .font(.giro(16.5, weight: .bold))
                                            .foregroundStyle(GiroColors.textPrimary)

                                        Text(item.address)
                                            .font(.giro(13.5, weight: .regular))
                                            .foregroundStyle(GiroColors.textSecondary)
                                            .lineLimit(1)

                                        HStack(spacing: 8) {
                                            Text(item.status.label)
                                                .font(.giro(12.5, weight: .semibold))
                                                .foregroundStyle(item.status == .emRota ? Color(hex: 0xFFB84D) : GiroColors.accent)

                                            Text("·")
                                                .foregroundStyle(GiroColors.textSecondary)

                                            Text("Cód. \(item.code)")
                                                .font(.giro(12.5, weight: .semibold))
                                                .foregroundStyle(GiroColors.textSecondary)

                                            Text("·")
                                                .foregroundStyle(GiroColors.textSecondary)

                                            Text(item.dateText)
                                                .font(.giro(12.5, weight: .regular))
                                                .foregroundStyle(GiroColors.textSecondary)
                                        }
                                        .padding(.top, 2)
                                    }

                                    Spacer()

                                    VStack(alignment: .trailing, spacing: 4) {
                                        Text(formatBRL(item.value))
                                            .font(.giro(16, weight: .heavy))
                                            .foregroundStyle(GiroColors.accent)

                                        Text(item.payment)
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
            .padding(.bottom, 36)
        }
        .background(GiroColors.background.ignoresSafeArea())
        .sheet(item: $selectedDelivery) { delivery in
            StoreDeliveryDetailSheet(
                delivery: delivery,
                whatsappURL: storeVM.whatsappURL(for: delivery),
                onTrackOnMap: {
                    selectedDelivery = nil
                    onTrackOnMap()
                }
            )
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

private struct StoreDeliveryDetailSheet: View {
    @Environment(\.dismiss) private var dismiss
    let delivery: StoreDeliveryRecord
    let whatsappURL: URL?
    let onTrackOnMap: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            HStack {
                GiroBackButton { dismiss() }
                Spacer()
            }
            .padding(.top, 12)

            VStack(alignment: .leading, spacing: 6) {
                Text(delivery.status.label)
                    .font(.giro(13.5, weight: .bold))
                    .foregroundStyle(delivery.status == .emRota ? Color(hex: 0xFFB84D) : GiroColors.accent)

                Text(delivery.clientName)
                    .font(.giro(28, weight: .heavy))
                    .tracking(-0.6)
                    .foregroundStyle(GiroColors.textPrimary)

                Text("\(delivery.dateText) · \(delivery.payment)")
                    .font(.giro(14, weight: .medium))
                    .foregroundStyle(GiroColors.textSecondary)
            }

            VStack(alignment: .leading, spacing: 18) {
                infoBlock(label: "Endereço de entrega", value: delivery.address)
                infoBlock(label: "Ciclista", value: delivery.riderName)
                infoBlock(label: "Código de confirmação", value: delivery.code)
            }

            if let whatsappURL {
                Link(destination: whatsappURL) {
                    HStack(spacing: 8) {
                        Image(systemName: "message.fill")
                            .font(.system(size: 15, weight: .semibold))
                        Text("Enviar código no WhatsApp")
                            .font(.giro(15, weight: .semibold))
                    }
                    .foregroundStyle(GiroColors.textPrimary)
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(GiroColors.borderStrong, lineWidth: 1)
                    )
                }
            }

            Spacer()

            if delivery.status == .emRota {
                GiroPrimaryButton(title: "Acompanhar no mapa", systemImage: nil) {
                    onTrackOnMap()
                }
                .padding(.bottom, 14)
            }
        }
        .padding(.horizontal, 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(GiroColors.background.ignoresSafeArea())
    }

    private func infoBlock(label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label)
                .font(.giro(12, weight: .semibold))
                .foregroundStyle(GiroColors.textSecondary)
            Text(value)
                .font(.giro(16.5, weight: .bold))
                .foregroundStyle(GiroColors.textPrimary)
        }
    }
}

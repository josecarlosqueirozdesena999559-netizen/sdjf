import SwiftUI
import MapKit

// MARK: - Tela 8: Planeje sua próxima entrega
struct PlanDeliverySheetView: View {
    @EnvironmentObject var store: EntregasStore
    @Environment(\.dismiss) private var dismiss
    @FocusState private var destFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Header
            HStack(spacing: 14) {
                Button { dismiss() } label: {
                    Image(systemName: "arrow.left")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundColor(ELColors.ink)
                }
                Text("Planeje sua próxima entrega")
                    .font(.el(20, weight: .bold))
                    .foregroundColor(ELColors.ink)
                Spacer()
            }
            .padding(.horizontal, 20)
            .padding(.top, 18)
            .padding(.bottom, 14)

            // Pills: Enviar agora | Para mim
            HStack(spacing: 10) {
                Menu {
                    Button("Enviar agora") { store.scheduleOption = "Enviar agora" }
                    Button("Agendar para hoje") { store.scheduleOption = "Agendar para hoje" }
                } label: {
                    pillSelector(icon: "clock.fill", label: store.scheduleOption)
                }

                Menu {
                    Button("Para mim") { store.recipientOption = "Para mim" }
                    Button("Para outro contato") { store.recipientOption = "Outro contato" }
                } label: {
                    pillSelector(icon: "person.fill", label: store.recipientOption)
                }
                Spacer()
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 14)

            // Caixa dupla Origem + Destino com linha conectora
            HStack(spacing: 12) {
                HStack(spacing: 12) {
                    VStack(spacing: 0) {
                        Circle()
                            .stroke(ELColors.graphite900, lineWidth: 3)
                            .frame(width: 10, height: 10)
                        Rectangle()
                            .fill(ELColors.graphite900)
                            .frame(width: 2, height: 28)
                        RoundedRectangle(cornerRadius: 2)
                            .stroke(ELColors.graphite900, lineWidth: 3)
                            .frame(width: 10, height: 10)
                    }
                    .padding(.leading, 14)

                    VStack(spacing: 0) {
                        TextField("Origem", text: $store.originAddress)
                            .font(.el(14, weight: .regular))
                            .foregroundColor(ELColors.ink)
                            .frame(height: 42)

                        Divider().background(ELColors.line)

                        TextField("Para onde?", text: $store.destinationQuery)
                            .font(.el(15, weight: .medium))
                            .foregroundColor(ELColors.ink)
                            .frame(height: 42)
                            .focused($destFocused)
                    }
                    .padding(.trailing, 10)
                }
                .background(ELColors.surface)
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(ELColors.graphite900, lineWidth: 1.5)
                )

                Button {
                    store.showToast("Parada adicional pronta para inserir.")
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundColor(ELColors.ink)
                        .frame(width: 40, height: 40)
                        .background(ELColors.surfaceSoft)
                        .clipShape(Circle())
                }
            }
            .padding(.horizontal, 20)

            // Atalhos horizontais (Adicionar casa, trabalho, locais)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 18) {
                    shortcutChip(icon: "house", label: "Adicionar casa") {
                        store.selectDestinationAndOpenQuote(store.quickDestinations[0])
                    }
                    shortcutChip(icon: "briefcase", label: "Adicionar trabalho") {
                        store.selectDestinationAndOpenQuote(store.quickDestinations[1])
                    }
                    shortcutChip(icon: "star", label: "Locais salvos") {
                        store.selectDestinationAndOpenQuote(store.quickDestinations[2])
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 16)
            }

            Divider().background(ELColors.lineSoft)

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) {
                    // Ações de mapa/cidade do modelo
                    actionRow(icon: "globe", title: "Pesquisar em uma cidade diferente") {
                        store.selectDestinationAndOpenQuote(store.quickDestinations[3])
                    }
                    Divider().background(ELColors.lineSoft).padding(.leading, 64)
                    actionRow(icon: "mappin.and.ellipse", title: "Defina a localização no mapa") {
                        store.selectDestinationAndOpenQuote(store.quickDestinations[0])
                    }
                    Divider().background(ELColors.lineSoft)

                    ForEach(store.filteredSuggestions) { suggestion in
                        Button {
                            store.selectDestinationAndOpenQuote(suggestion)
                        } label: {
                            HStack(spacing: 14) {
                                Image(systemName: suggestion.isUnavailableArea ? "exclamationmark.triangle" : "mappin.circle.fill")
                                    .font(.system(size: 18))
                                    .foregroundColor(suggestion.isUnavailableArea ? ELColors.danger : ELColors.graphite900)
                                    .frame(width: 36, height: 36)
                                    .background(ELColors.surfaceSoft)
                                    .clipShape(Circle())

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(suggestion.title)
                                        .font(.el(15, weight: .semibold))
                                        .foregroundColor(ELColors.ink)
                                    Text(suggestion.subtitle)
                                        .font(.el(12.5, weight: .regular))
                                        .foregroundColor(ELColors.muted)
                                        .lineLimit(1)
                                }
                                Spacer()
                            }
                            .padding(.horizontal, 20)
                            .padding(.vertical, 13)
                        }
                        Divider().background(ELColors.lineSoft).padding(.leading, 70)
                    }
                }
            }
        }
        .background(ELColors.surface)
        .onAppear {
            destFocused = true
        }
    }

    private func pillSelector(icon: String, label: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 12, weight: .semibold))
            Text(label)
                .font(.el(13, weight: .semibold))
            Image(systemName: "chevron.down")
                .font(.system(size: 10, weight: .semibold))
        }
        .foregroundColor(ELColors.ink)
        .padding(.horizontal, 14)
        .frame(height: 36)
        .background(ELColors.surfaceSoft)
        .clipShape(Capsule())
    }

    private func shortcutChip(icon: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 14, weight: .medium))
                Text(label)
                    .font(.el(13.5, weight: .semibold))
            }
            .foregroundColor(ELColors.ink)
        }
    }

    private func actionRow(icon: String, title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: icon)
                    .font(.system(size: 17))
                    .foregroundColor(ELColors.ink)
                    .frame(width: 36, height: 36)
                    .background(ELColors.surfaceSoft)
                    .clipShape(Circle())
                Text(title)
                    .font(.el(15, weight: .medium))
                    .foregroundColor(ELColors.ink)
                Spacer()
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 13)
        }
    }
}

// MARK: - Telas 9 e 10: Mapa + Escolher uma entrega (ou Nenhuma entrega disponível)
struct QuoteMapScreen: View {
    @EnvironmentObject var store: EntregasStore
    @Environment(\.dismiss) private var dismiss
    @State private var cameraPosition: MapCameraPosition = .automatic

    var body: some View {
        ZStack(alignment: .bottom) {
            // Mapa real MapKit cobrindo toda a área superior
            Map(position: $cameraPosition) {
                Marker("Origem", coordinate: store.originCoordinate)
                    .tint(ELColors.graphite900)

                if let dest = store.selectedDestination {
                    Marker(dest.title, coordinate: dest.coordinate)
                        .tint(ELColors.danger)

                    if !store.routeUnavailable {
                        MapPolyline(coordinates: [
                            store.originCoordinate,
                            CLLocationCoordinate2D(
                                latitude: (store.originCoordinate.latitude + dest.coordinate.latitude) / 2 + 0.002,
                                longitude: (store.originCoordinate.longitude + dest.coordinate.longitude) / 2 - 0.003
                            ),
                            dest.coordinate
                        ])
                        .stroke(ELColors.graphite950, lineWidth: 4.5)
                    }
                }
            }
            .mapStyle(.standard(elevation: .flat, emphasis: .muted))
            .ignoresSafeArea()

            // Topbar flutuante: Botão voltar + pílula do endereço (fiel ao modelo)
            VStack {
                HStack(spacing: 10) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "arrow.left")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundColor(ELColors.ink)
                            .frame(width: 44, height: 44)
                            .background(ELColors.surface)
                            .clipShape(Circle())
                            .shadow(color: ELColors.graphite950.opacity(0.14), radius: 8, y: 3)
                    }

                    Button {
                        dismiss()
                        store.showPlanDeliverySheet = true
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 5) {
                                Circle().fill(ELColors.graphite800).frame(width: 7, height: 7)
                                Text(store.originAddress)
                                    .font(.el(11.5, weight: .regular))
                                    .foregroundColor(ELColors.muted)
                                    .lineLimit(1)
                            }
                            Text(store.selectedDestination?.title ?? "Destino selecionado")
                                .font(.el(13.5, weight: .bold))
                                .foregroundColor(ELColors.ink)
                                .lineLimit(1)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(ELColors.surface)
                        .clipShape(Capsule())
                        .shadow(color: ELColors.graphite950.opacity(0.12), radius: 8, y: 3)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)

                Spacer()
            }

            // Bottom Sheet (fiel às telas 9 e 10)
            if store.routeUnavailable {
                unavailableBottomSheet
            } else {
                chooseDeliveryBottomSheet
            }
        }
        .onAppear {
            updateCamera()
        }
    }

    private func updateCamera() {
        let dest = store.selectedDestination?.coordinate ?? store.originCoordinate
        let midLat = (store.originCoordinate.latitude + dest.latitude) / 2 - 0.008
        let midLon = (store.originCoordinate.longitude + dest.longitude) / 2
        let span = MKCoordinateSpan(latitudeDelta: 0.036, longitudeDelta: 0.036)
        cameraPosition = .region(MKCoordinateRegion(center: CLLocationCoordinate2D(latitude: midLat, longitude: midLon), span: span))
    }

    // Tela 9: Escolher uma entrega
    private var chooseDeliveryBottomSheet: some View {
        VStack(spacing: 14) {
            Capsule()
                .fill(ELColors.line)
                .frame(width: 42, height: 4)
                .padding(.top, 10)

            Text(store.activeOrderConfirmed ? "Entregador a caminho" : "Escolher uma entrega")
                .font(.el(19, weight: .bold))
                .foregroundColor(ELColors.ink)

            Divider().background(ELColors.lineSoft)

            VStack(spacing: 10) {
                ForEach(store.availableTiers) { tier in
                    let isSelected = store.selectedTierId == tier.id
                    Button {
                        store.selectedTierId = tier.id
                    } label: {
                        HStack(spacing: 14) {
                            Image(systemName: tier.icon)
                                .font(.system(size: 24, weight: .medium))
                                .foregroundColor(ELColors.graphite900)
                                .frame(width: 54, height: 46)
                                .background(ELColors.surfaceSoft)
                                .clipShape(RoundedRectangle(cornerRadius: 10))

                            VStack(alignment: .leading, spacing: 3) {
                                HStack(spacing: 6) {
                                    Text(tier.name)
                                        .font(.el(16, weight: .bold))
                                        .foregroundColor(ELColors.ink)
                                    Image(systemName: "shippingbox")
                                        .font(.system(size: 11))
                                        .foregroundColor(ELColors.muted)
                                    Text(tier.capacityLabel)
                                        .font(.el(12, weight: .medium))
                                        .foregroundColor(ELColors.muted)
                                }
                                Text("\(tier.arrivalClock) · \(tier.etaMinutes) min")
                                    .font(.el(13, weight: .regular))
                                    .foregroundColor(ELColors.muted)
                            }

                            Spacer()

                            Text(tier.formattedPrice)
                                .font(.el(16, weight: .bold))
                                .foregroundColor(ELColors.ink)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 12)
                        .background(ELColors.surface)
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14)
                                .stroke(isSelected ? ELColors.graphite900 : ELColors.line, lineWidth: isSelected ? 2 : 1)
                        )
                    }
                }
            }
            .padding(.horizontal, 16)

            // Forma de pagamento (Apple Pay / Pix)
            Menu {
                ForEach(PaymentOption.allCases, id: \.rawValue) { opt in
                    Button(opt.rawValue) { store.selectedPayment = opt }
                }
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: store.selectedPayment == .applePay ? "applelogo" : "qrcode")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(ELColors.ink)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(ELColors.surfaceSoft)
                        .clipShape(RoundedRectangle(cornerRadius: 6))

                    Text(store.selectedPayment.rawValue)
                        .font(.el(14.5, weight: .medium))
                        .foregroundColor(ELColors.ink)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(ELColors.muted)
                }
                .padding(.horizontal, 14)
                .frame(height: 46)
                .background(ELColors.surface)
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(ELColors.lineSoft, lineWidth: 1))
                .padding(.horizontal, 16)
            }

            // Botão principal + Agendar
            HStack(spacing: 10) {
                Button {
                    if store.activeOrderConfirmed {
                        dismiss()
                        store.selectedTab = .activity
                    } else {
                        store.confirmDeliveryOrder()
                    }
                } label: {
                    Text(store.activeOrderConfirmed ? "Acompanhar em Atividade" : "Escolha \(store.selectedTier.name)")
                        .font(.el(16, weight: .semibold))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .background(ELColors.graphite900)
                        .clipShape(Capsule())
                }

                Button {
                    store.showToast("Entrega agendada para hoje.")
                } label: {
                    Image(systemName: "calendar")
                        .font(.system(size: 18, weight: .medium))
                        .foregroundColor(ELColors.ink)
                        .frame(width: 52, height: 52)
                        .background(ELColors.surfaceSoft)
                        .clipShape(Circle())
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 18)
        }
        .background(ELColors.surface)
        .clipShape(RoundedRectangle(cornerRadius: 22))
        .shadow(color: ELColors.graphite950.opacity(0.16), radius: 18, y: -4)
    }

    // Tela 10: Nenhuma entrega disponível (fiel ao modelo)
    private var unavailableBottomSheet: some View {
        VStack(spacing: 18) {
            Capsule()
                .fill(ELColors.line)
                .frame(width: 42, height: 4)
                .padding(.top, 10)

            Spacer().frame(height: 24)

            ZStack {
                Circle()
                    .fill(ELColors.graphite950)
                    .frame(width: 68, height: 68)
                    .overlay(
                        Circle()
                            .stroke(ELColors.danger, lineWidth: 4)
                    )
                Text("!")
                    .font(.el(30, weight: .bold))
                    .foregroundColor(.white)
            }

            Text("Nenhuma entrega disponível")
                .font(.el(17, weight: .semibold))
                .foregroundColor(ELColors.ink)

            Text("Esta região ainda está fora da área de cobertura do EntregasLeve.")
                .font(.el(13, weight: .regular))
                .foregroundColor(ELColors.muted)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 28)

            Spacer().frame(height: 16)

            Button {
                dismiss()
                store.showPlanDeliverySheet = true
            } label: {
                Text("Alterar endereço")
                    .font(.el(15, weight: .semibold))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background(ELColors.graphite900)
                    .clipShape(Capsule())
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 22)
        }
        .frame(maxWidth: .infinity)
        .background(ELColors.surface)
        .clipShape(RoundedRectangle(cornerRadius: 22))
        .shadow(color: ELColors.graphite950.opacity(0.16), radius: 18, y: -4)
    }
}

import SwiftUI
import MapKit

// MARK: - Tela de Destino: Onde você está -> Para onde vai
struct PlanDeliverySheetView: View {
    @EnvironmentObject var store: EntregasStore
    @Environment(\.dismiss) private var dismiss
    @FocusState private var destFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 14) {
                Button { dismiss() } label: {
                    Image(systemName: "arrow.left")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundColor(ELColors.ink)
                }
                Text("Definir entrega")
                    .font(.el(20, weight: .bold))
                    .foregroundColor(ELColors.ink)
                Spacer()
            }
            .padding(.horizontal, 20)
            .padding(.top, 18)
            .padding(.bottom, 14)

            // Seletor Bike ou Moto
            HStack(spacing: 10) {
                ForEach(TransportType.allCases, id: \.rawValue) { item in
                    let active = store.selectedTransportChoice == item
                    Button {
                        store.selectedTransportChoice = item
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: item.icon)
                                .font(.system(size: 13, weight: .semibold))
                            Text(item.rawValue)
                                .font(.el(13, weight: .semibold))
                        }
                        .foregroundColor(active ? .white : ELColors.ink)
                        .padding(.horizontal, 14)
                        .frame(height: 36)
                        .background(active ? ELColors.graphite900 : ELColors.surfaceSoft)
                        .clipShape(Capsule())
                    }
                }
                Spacer()
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 14)

            // Caixa Origem ("Onde você está") + Destino ("Para onde vai")
            HStack(spacing: 12) {
                VStack(spacing: 0) {
                    Circle()
                        .stroke(ELColors.graphite900, lineWidth: 3)
                        .frame(width: 10, height: 10)
                    Rectangle()
                        .fill(ELColors.graphite900)
                        .frame(width: 2, height: 34)
                    RoundedRectangle(cornerRadius: 2)
                        .stroke(ELColors.graphite900, lineWidth: 3)
                        .frame(width: 10, height: 10)
                }
                .padding(.leading, 14)

                VStack(spacing: 0) {
                    TextField("Onde você está (nome da rua)", text: $store.currentStreetName)
                        .font(.el(14, weight: .regular))
                        .foregroundColor(ELColors.ink)
                        .frame(height: 44)

                    Divider().background(ELColors.line)

                    TextField("Para onde vai?", text: $store.destinationQuery)
                        .font(.el(15, weight: .semibold))
                        .foregroundColor(ELColors.ink)
                        .frame(height: 44)
                        .focused($destFocused)
                }
                .padding(.trailing, 12)
            }
            .background(ELColors.surface)
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(ELColors.graphite900, lineWidth: 1.5)
            )
            .padding(.horizontal, 20)
            .padding(.bottom, 14)

            Divider().background(ELColors.lineSoft)

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(store.filteredSuggestions) { suggestion in
                        Button {
                            store.selectDestinationAndOpenQuote(suggestion)
                        } label: {
                            HStack(spacing: 14) {
                                Image(systemName: suggestion.isUnavailableArea ? "exclamationmark.triangle" : "mappin.and.ellipse")
                                    .font(.system(size: 17))
                                    .foregroundColor(ELColors.ink)
                                    .frame(width: 38, height: 38)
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
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundColor(ELColors.mutedLight)
                            }
                            .padding(.horizontal, 20)
                            .padding(.vertical, 13)
                        }
                        Divider().background(ELColors.lineSoft).padding(.leading, 72)
                    }
                }
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .background(ELColors.surface)
        .onAppear {
            destFocused = true
        }
    }
}

// MARK: - Mapa Uber-style com Zoom, Cotação (valores/km/horário), Procurando e Rastreio
struct QuoteMapScreen: View {
    @EnvironmentObject var store: EntregasStore
    @Environment(\.dismiss) private var dismiss
    @State private var currentRegion: MKCoordinateRegion = MKCoordinateRegion(
        center: CLLocationCoordinate2D(latitude: -3.7840, longitude: -38.4835),
        span: MKCoordinateSpan(latitudeDelta: 0.032, longitudeDelta: 0.032)
    )
    @State private var cameraPosition: MapCameraPosition = .automatic
    @State private var searchPulse = false

    var body: some View {
        ZStack(alignment: .bottom) {
            // Mapa com zoom controlável
            Map(position: $cameraPosition) {
                Marker("Coleta", coordinate: store.originCoordinate)
                    .tint(ELColors.graphite900)

                if let dest = store.selectedDestination {
                    Marker(dest.title, coordinate: dest.coordinate)
                        .tint(ELColors.graphite950)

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

                // Ícones de motos e bicicletas disponíveis no mapa (grade H3)
                if store.trackingStage == .recipientInfo || store.trackingStage == .quote || store.trackingStage == .searchingDriver {
                    ForEach(store.nearbyDrivers.filter(\.isAvailable)) { driver in
                        Annotation(driver.transport.rawValue, coordinate: driver.coordinate) {
                            ZStack {
                                Circle()
                                    .fill(ELColors.surface)
                                    .frame(width: 34, height: 34)
                                    .overlay(Circle().stroke(ELColors.graphite950, lineWidth: 1.5))
                                    .shadow(color: ELColors.graphite950.opacity(0.16), radius: 5, y: 2)
                                Image(systemName: driver.transport.icon)
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundColor(ELColors.graphite950)
                            }
                        }
                    }
                }

                // Pino do entregador se movendo em tempo real durante o rastreio
                if store.trackingStage == .driverAssigned || store.trackingStage == .onTheWay || store.trackingStage == .delivered {
                    Annotation(store.assignedDriverName, coordinate: store.currentDriverCoordinate) {
                        ZStack {
                            Circle()
                                .fill(ELColors.graphite950)
                                .frame(width: 38, height: 38)
                                .shadow(color: ELColors.graphite950.opacity(0.25), radius: 6, y: 2)
                            Image(systemName: store.selectedTransportChoice.icon)
                                .font(.system(size: 16, weight: .bold))
                                .foregroundColor(.white)
                        }
                    }
                }
            }
            .mapStyle(.standard(elevation: .flat, emphasis: .muted))
            .ignoresSafeArea()

            // Topbar flutuante + controles de Zoom estilo Uber (+ / - / centralizar)
            VStack {
                HStack(spacing: 10) {
                    Button {
                        store.cancelSearchingDriver()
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
                        if store.trackingStage == .quote {
                            dismiss()
                            store.showPlanDeliverySheet = true
                        }
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 5) {
                                Image(systemName: "mappin.and.ellipse")
                                    .font(.system(size: 10, weight: .semibold))
                                    .foregroundColor(ELColors.ink)
                                Text(store.currentStreetName)
                                    .font(.el(11.5, weight: .regular))
                                    .foregroundColor(ELColors.muted)
                                    .lineLimit(1)
                            }
                            Text(store.selectedDestination?.title ?? "Destino")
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

                // Controles de Zoom à direita
                HStack {
                    Spacer()
                    VStack(spacing: 8) {
                        Button { applyZoom(factor: 0.6) } label: {
                            Image(systemName: "plus")
                                .font(.system(size: 16, weight: .bold))
                                .foregroundColor(ELColors.ink)
                                .frame(width: 40, height: 40)
                                .background(ELColors.surface)
                                .clipShape(Circle())
                                .shadow(color: ELColors.graphite950.opacity(0.14), radius: 6, y: 2)
                        }

                        Button { applyZoom(factor: 1.6) } label: {
                            Image(systemName: "minus")
                                .font(.system(size: 16, weight: .bold))
                                .foregroundColor(ELColors.ink)
                                .frame(width: 40, height: 40)
                                .background(ELColors.surface)
                                .clipShape(Circle())
                                .shadow(color: ELColors.graphite950.opacity(0.14), radius: 6, y: 2)
                        }

                        Button { resetCamera() } label: {
                            Image(systemName: "location.fill")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundColor(ELColors.ink)
                                .frame(width: 40, height: 40)
                                .background(ELColors.surface)
                                .clipShape(Circle())
                                .shadow(color: ELColors.graphite950.opacity(0.14), radius: 6, y: 2)
                        }
                    }
                    .padding(.trailing, 16)
                    .padding(.top, 12)
                }

                Spacer()
            }

            // Bottom Sheet conforme o estágio (responsivo para iPhone e iPad)
            Group {
                if store.routeUnavailable {
                    unavailableBottomSheet
                } else {
                    switch store.trackingStage {
                    case .recipientInfo:
                        recipientInfoBottomSheet
                    case .quote:
                        chooseDeliveryBottomSheet
                    case .searchingDriver:
                        searchingDriverBottomSheet
                    case .driverAssigned, .onTheWay:
                        liveTrackingBottomSheet
                    case .awaitingCodeConfirmation, .delivered:
                        awaitingCodeBottomSheet
                    }
                }
            }
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
        }
        .onAppear {
            resetCamera()
        }
        .onChange(of: store.trackingStage) { _, newStage in
            if newStage == .searchingDriver {
                // Zoom suave automático no mapa enquanto procura entregador (estilo Uber)
                withAnimation(.easeInOut(duration: 0.9)) {
                    cameraPosition = .region(
                        MKCoordinateRegion(
                            center: store.originCoordinate,
                            span: MKCoordinateSpan(latitudeDelta: 0.015, longitudeDelta: 0.015)
                        )
                    )
                }
            }
        }
        .onChange(of: store.driverProgress) { _, _ in
            if store.trackingStage == .driverAssigned || store.trackingStage == .onTheWay {
                let center = store.currentDriverCoordinate
                currentRegion = MKCoordinateRegion(
                    center: CLLocationCoordinate2D(latitude: center.latitude - 0.004, longitude: center.longitude),
                    span: MKCoordinateSpan(latitudeDelta: 0.018, longitudeDelta: 0.018)
                )
                withAnimation(.easeInOut(duration: 0.35)) {
                    cameraPosition = .region(currentRegion)
                }
            }
        }
    }

    private func applyZoom(factor: Double) {
        let newLat = min(0.25, max(0.004, currentRegion.span.latitudeDelta * factor))
        let newLon = min(0.25, max(0.004, currentRegion.span.longitudeDelta * factor))
        currentRegion.span = MKCoordinateSpan(latitudeDelta: newLat, longitudeDelta: newLon)
        withAnimation(.easeInOut(duration: 0.25)) {
            cameraPosition = .region(currentRegion)
        }
    }

    private func resetCamera() {
        let dest = store.selectedDestination?.coordinate ?? store.originCoordinate
        let midLat = (store.originCoordinate.latitude + dest.latitude) / 2 - 0.008
        let midLon = (store.originCoordinate.longitude + dest.longitude) / 2
        currentRegion = MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: midLat, longitude: midLon),
            span: MKCoordinateSpan(latitudeDelta: 0.036, longitudeDelta: 0.036)
        )
        withAnimation(.easeInOut(duration: 0.3)) {
            cameraPosition = .region(currentRegion)
        }
    }

    // Estágio 0 (antes de Bike/Moto): Preencher Nome do Cliente + Código gerado pelo sistema
    private var recipientInfoBottomSheet: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Spacer()
                Capsule()
                    .fill(ELColors.line)
                    .frame(width: 42, height: 4)
                Spacer()
            }
            .padding(.top, 10)

            VStack(alignment: .leading, spacing: 4) {
                Text("Dados do cliente recebedor")
                    .font(.el(19, weight: .bold))
                    .foregroundColor(ELColors.ink)
                Text("Preencha quem vai receber e anote o código de confirmação.")
                    .font(.el(13, weight: .regular))
                    .foregroundColor(ELColors.muted)
            }
            .padding(.horizontal, 18)

            VStack(alignment: .leading, spacing: 6) {
                Text("Nome completo do cliente")
                    .font(.el(13, weight: .semibold))
                    .foregroundColor(ELColors.ink)

                TextField("Digite o nome de quem vai receber", text: $store.recipientName)
                    .font(.el(15.5, weight: .regular))
                    .foregroundColor(ELColors.ink)
                    .padding(.horizontal, 14)
                    .frame(height: 50)
                    .background(ELColors.canvas)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(ELColors.graphite950, lineWidth: 1.5))
            }
            .padding(.horizontal, 18)

            // Código de entrega gerado automaticamente pelo sistema
            HStack(spacing: 12) {
                Image(systemName: "lock.shield")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundColor(ELColors.ink)
                    .frame(width: 42, height: 42)
                    .background(ELColors.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 10))

                VStack(alignment: .leading, spacing: 2) {
                    Text("Código de confirmação gerado")
                        .font(.el(12.5, weight: .medium))
                        .foregroundColor(ELColors.muted)
                    Text("Informe este código ao entregador somente na entrega")
                        .font(.el(11.5, weight: .regular))
                        .foregroundColor(ELColors.mutedLight)
                }

                Spacer()

                Text(store.confirmationCode)
                    .font(.el(20, weight: .bold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(ELColors.graphite950)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
            }
            .padding(12)
            .background(ELColors.surfaceSoft)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(ELColors.line, lineWidth: 1))
            .padding(.horizontal, 18)

            Button {
                store.confirmRecipientAndContinue()
            } label: {
                HStack {
                    Text("Escolher Bike ou Moto")
                        .font(.el(16, weight: .bold))
                    Spacer()
                    Image(systemName: "arrow.right")
                        .font(.system(size: 16, weight: .semibold))
                }
                .foregroundColor(.white)
                .padding(.horizontal, 20)
                .frame(height: 52)
                .background(ELColors.graphite950)
                .clipShape(Capsule())
            }
            .padding(.horizontal, 18)
            .padding(.bottom, 18)
        }
        .background(ELColors.surface)
        .clipShape(RoundedRectangle(cornerRadius: 22))
        .shadow(color: ELColors.graphite950.opacity(0.16), radius: 18, y: -4)
    }

    // Estágio 1: Escolha Bike ou Moto + Valores + KM + Horário de chegada
    private var chooseDeliveryBottomSheet: some View {
        VStack(spacing: 12) {
            Capsule()
                .fill(ELColors.line)
                .frame(width: 42, height: 4)
                .padding(.top, 10)

            HStack {
                Text("Escolher entregador")
                    .font(.el(19, weight: .bold))
                    .foregroundColor(ELColors.ink)
                Spacer()
                Text("\(store.selectedTier.formattedKm) · Chegada \(store.selectedTier.arrivalClock)")
                    .font(.el(12.5, weight: .semibold))
                    .foregroundColor(ELColors.muted)
            }
            .padding(.horizontal, 18)

            HStack(spacing: 6) {
                Image(systemName: "person.fill")
                    .font(.system(size: 11, weight: .semibold))
                Text("Recebedor: \(store.recipientName) · Cód. \(store.confirmationCode)")
                    .font(.el(12, weight: .semibold))
                Spacer()
            }
            .foregroundColor(ELColors.ink)
            .padding(.horizontal, 18)

            HStack(spacing: 6) {
                Image(systemName: "hexagon")
                    .font(.system(size: 11, weight: .semibold))
                Text("H3 \(store.currentH3Index.prefix(7)) · Gasolina R$ \(String(format: "%.2f", store.observedGasolinePrice).replacingOccurrences(of: ".", with: ","))/L")
                    .font(.el(11.5, weight: .medium))
                Spacer()
            }
            .foregroundColor(ELColors.muted)
            .padding(.horizontal, 18)

            Divider().background(ELColors.lineSoft)

            VStack(spacing: 10) {
                ForEach(store.availableTiers) { tier in
                    let isSelected = store.selectedTransportChoice == tier.transport
                    Button {
                        store.selectedTransportChoice = tier.transport
                    } label: {
                        HStack(spacing: 14) {
                            Image(systemName: tier.icon)
                                .font(.system(size: 22, weight: .semibold))
                                .foregroundColor(isSelected ? .white : ELColors.ink)
                                .frame(width: 52, height: 46)
                                .background(isSelected ? ELColors.graphite900 : ELColors.surfaceSoft)
                                .clipShape(RoundedRectangle(cornerRadius: 10))

                            VStack(alignment: .leading, spacing: 3) {
                                HStack(spacing: 6) {
                                    Text(tier.name)
                                        .font(.el(16, weight: .bold))
                                        .foregroundColor(ELColors.ink)
                                    if tier.isMostEconomical {
                                        Text("Mais econômico")
                                            .font(.el(10, weight: .bold))
                                            .foregroundColor(.white)
                                            .padding(.horizontal, 7)
                                            .padding(.vertical, 2)
                                            .background(ELColors.graphite950)
                                            .clipShape(Capsule())
                                    }
                                }
                                Text("\(tier.formattedKm) · \(tier.etaMinutes) min · Chega às \(tier.arrivalClock)")
                                    .font(.el(12.5, weight: .regular))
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

            // Forma de pagamento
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
                .frame(height: 44)
                .background(ELColors.surface)
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(ELColors.lineSoft, lineWidth: 1))
                .padding(.horizontal, 16)
            }

            Button {
                store.startSearchingAndTrackingDriver()
            } label: {
                Text("Chamar \(store.selectedTier.name) · \(store.selectedTier.formattedPrice)")
                    .font(.el(16, weight: .bold))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .background(ELColors.graphite950)
                    .clipShape(Capsule())
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 18)
        }
        .background(ELColors.surface)
        .clipShape(RoundedRectangle(cornerRadius: 22))
        .shadow(color: ELColors.graphite950.opacity(0.16), radius: 18, y: -4)
    }

    // Estágio 2: Carregamento estilo Uber real ("Procurando motoristas..." com linhas passando na tela + zoom)
    private var searchingDriverBottomSheet: some View {
        VStack(spacing: 16) {
            Capsule()
                .fill(ELColors.line)
                .frame(width: 42, height: 4)
                .padding(.top, 10)

            // Linhas passando na tela (estilo Uber real)
            UberSweepingLinesLoader()
                .padding(.horizontal, 18)

            ZStack {
                Circle()
                    .stroke(ELColors.line, lineWidth: 2)
                    .frame(width: 78, height: 78)
                    .scaleEffect(searchPulse ? 1.32 : 0.85)
                    .opacity(searchPulse ? 0.1 : 0.75)
                    .animation(.easeOut(duration: 1.0).repeatForever(autoreverses: false), value: searchPulse)

                Circle()
                    .fill(ELColors.graphite950)
                    .frame(width: 54, height: 54)

                Image(systemName: store.selectedTransportChoice.icon)
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundColor(.white)
            }
            .onAppear { searchPulse = true }

            Text("Procurando motoristas...")
                .font(.el(19, weight: .bold))
                .foregroundColor(ELColors.ink)

            Text("Buscando \(store.selectedTransportChoice.rawValue.lowercased()) mais econômico na sua região · \(store.selectedTier.formattedKm)")
                .font(.el(13.5, weight: .regular))
                .foregroundColor(ELColors.muted)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24)

            Button {
                store.cancelSearchingDriver()
            } label: {
                Text("Cancelar busca")
                    .font(.el(14.5, weight: .semibold))
                    .foregroundColor(ELColors.ink)
                    .frame(maxWidth: .infinity)
                    .frame(height: 48)
                    .background(ELColors.surfaceSoft)
                    .clipShape(Capsule())
                    .overlay(Capsule().stroke(ELColors.line, lineWidth: 1))
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 20)
        }
        .frame(maxWidth: .infinity)
        .background(ELColors.surface)
        .clipShape(RoundedRectangle(cornerRadius: 22))
        .shadow(color: ELColors.graphite950.opacity(0.16), radius: 18, y: -4)
    }

    // Estágio 3: Rastreio em tempo real do entregador
    private var liveTrackingBottomSheet: some View {
        let remainingKm = max(0.0, store.selectedTier.distanceKm * (1.0 - store.driverProgress))
        let remainingKmText = String(format: "%.1f km", remainingKm).replacingOccurrences(of: ".", with: ",")
        let statusTitle: String = {
            switch store.trackingStage {
            case .driverAssigned: return "Entregador indo retirar"
            case .onTheWay: return "A caminho do destino"
            case .delivered: return "Entrega concluída!"
            default: return "Acompanhando entrega"
            }
        }()

        return VStack(spacing: 14) {
            Capsule()
                .fill(ELColors.line)
                .frame(width: 42, height: 4)
                .padding(.top, 10)

            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text(statusTitle)
                        .font(.el(19, weight: .bold))
                        .foregroundColor(ELColors.ink)
                    Text("Previsão: \(store.selectedTier.arrivalClock) · Restam \(remainingKmText)")
                        .font(.el(13, weight: .medium))
                        .foregroundColor(ELColors.muted)
                }
                Spacer()
                Text(store.selectedTier.formattedPrice)
                    .font(.el(16, weight: .bold))
                    .foregroundColor(ELColors.ink)
            }
            .padding(.horizontal, 18)

            // Barra de progresso da entrega
            ProgressView(value: store.driverProgress)
                .tint(ELColors.graphite950)
                .padding(.horizontal, 18)

            // Card do entregador
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(ELColors.graphite950)
                        .frame(width: 48, height: 48)
                    Image(systemName: store.selectedTransportChoice.icon)
                        .font(.system(size: 19, weight: .semibold))
                        .foregroundColor(.white)
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text(store.assignedDriverName)
                        .font(.el(15, weight: .bold))
                        .foregroundColor(ELColors.ink)
                    HStack(spacing: 6) {
                        Image(systemName: "star.fill")
                            .font(.system(size: 11))
                            .foregroundColor(ELColors.ink)
                        Text("\(store.assignedDriverRating) · Código \(store.assignedDriverPlate)")
                            .font(.el(12.5, weight: .regular))
                            .foregroundColor(ELColors.muted)
                    }
                }

                Spacer()

                Text("\(Int(store.driverProgress * 100))%")
                    .font(.el(14, weight: .bold))
                    .foregroundColor(ELColors.ink)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(ELColors.surfaceSoft)
                    .clipShape(Capsule())
            }
            .padding(12)
            .background(ELColors.canvas)
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(ELColors.line, lineWidth: 1))
            .padding(.horizontal, 16)

            Button {
                store.cancelSearchingDriver()
                dismiss()
                store.selectedTab = .activity
            } label: {
                Text("Acompanhar · Código \(store.confirmationCode)")
                    .font(.el(15.5, weight: .bold))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background(ELColors.graphite950)
                    .clipShape(Capsule())
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 18)
        }
        .background(ELColors.surface)
        .clipShape(RoundedRectangle(cornerRadius: 22))
        .shadow(color: ELColors.graphite950.opacity(0.16), radius: 18, y: -4)
    }

    // Estágio 4: Tela dedicada após chegada do entregador para confirmar código de entrega
    private var awaitingCodeBottomSheet: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Spacer()
                Capsule()
                    .fill(ELColors.line)
                    .frame(width: 42, height: 4)
                Spacer()
            }
            .padding(.top, 10)

            if store.trackingStage == .delivered {
                VStack(spacing: 14) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 48))
                        .foregroundColor(ELColors.graphite950)

                    Text("Entrega confirmada!")
                        .font(.el(21, weight: .bold))
                        .foregroundColor(ELColors.ink)

                    Text("Recebedor \(store.recipientName) confirmou o código \(store.confirmationCode) com \(store.assignedDriverName).")
                        .font(.el(13.5, weight: .regular))
                        .foregroundColor(ELColors.muted)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 18)

                    Button {
                        store.cancelSearchingDriver()
                        dismiss()
                        store.selectedTab = .activity
                    } label: {
                        Text("Concluir e ver histórico")
                            .font(.el(16, weight: .bold))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 52)
                            .background(ELColors.graphite950)
                            .clipShape(Capsule())
                    }
                    .padding(.horizontal, 18)
                    .padding(.bottom, 18)
                }
                .frame(maxWidth: .infinity)
            } else {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Entregador chegou no local!")
                        .font(.el(19, weight: .bold))
                        .foregroundColor(ELColors.ink)
                    Text("Confirme o código com \(store.assignedDriverName) para concluir a entrega para \(store.recipientName).")
                        .font(.el(13, weight: .regular))
                        .foregroundColor(ELColors.muted)
                }
                .padding(.horizontal, 18)

                HStack {
                    Text("Código do pedido:")
                        .font(.el(13, weight: .medium))
                        .foregroundColor(ELColors.muted)
                    Spacer()
                    Text(store.confirmationCode)
                        .font(.el(17, weight: .bold))
                        .foregroundColor(ELColors.ink)
                }
                .padding(.horizontal, 14)
                .frame(height: 42)
                .background(ELColors.surfaceSoft)
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .padding(.horizontal, 18)

                TextField("Digite o código de 4 dígitos", text: $store.codeConfirmationInput)
                    .font(.el(18, weight: .bold))
                    .foregroundColor(ELColors.ink)
                    .keyboardType(.numberPad)
                    .multilineTextAlignment(.center)
                    .frame(height: 54)
                    .background(ELColors.canvas)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(ELColors.graphite950, lineWidth: 1.5))
                    .padding(.horizontal, 18)

                Button {
                    store.confirmDeliveryCode()
                } label: {
                    Text("Confirmar entrega")
                        .font(.el(16, weight: .bold))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .background(ELColors.graphite950)
                        .clipShape(Capsule())
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 18)
            }
        }
        .background(ELColors.surface)
        .clipShape(RoundedRectangle(cornerRadius: 22))
        .shadow(color: ELColors.graphite950.opacity(0.16), radius: 18, y: -4)
    }

    // Área fora de cobertura
    private var unavailableBottomSheet: some View {
        VStack(spacing: 18) {
            Capsule()
                .fill(ELColors.line)
                .frame(width: 42, height: 4)
                .padding(.top, 10)

            Spacer().frame(height: 18)

            ZStack {
                Circle()
                    .fill(ELColors.graphite950)
                    .frame(width: 68, height: 68)
                Text("!")
                    .font(.el(30, weight: .bold))
                    .foregroundColor(.white)
            }

            Text("Nenhuma entrega disponível")
                .font(.el(17, weight: .semibold))
                .foregroundColor(ELColors.ink)

            Text("Esta região ainda está fora da área de cobertura do EntregaLeve.")
                .font(.el(13, weight: .regular))
                .foregroundColor(ELColors.muted)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 28)

            Button {
                dismiss()
                store.showPlanDeliverySheet = true
            } label: {
                Text("Alterar endereço")
                    .font(.el(15, weight: .semibold))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background(ELColors.graphite950)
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

// MARK: - Linhas animadas passando na tela (estilo Uber real)
private struct UberSweepingLinesLoader: View {
    @State private var sweep = false

    var body: some View {
        VStack(spacing: 5) {
            sweepingBar(duration: 1.15, height: 3.5)
            sweepingBar(duration: 1.55, height: 2.5)
        }
        .onAppear {
            sweep = true
        }
    }

    private func sweepingBar(duration: Double, height: CGFloat) -> some View {
        GeometryReader { geo in
            let w = geo.size.width
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(ELColors.surfaceActive)
                    .frame(height: height)

                Capsule()
                    .fill(ELColors.graphite950)
                    .frame(width: w * 0.36, height: height)
                    .offset(x: sweep ? w : -w * 0.4)
                    .animation(.easeInOut(duration: duration).repeatForever(autoreverses: false), value: sweep)
            }
        }
        .frame(height: height)
        .clipped()
    }
}

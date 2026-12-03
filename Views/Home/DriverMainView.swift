import SwiftUI

enum DriverTab: String, CaseIterable {
    case inicio = "Início"
    case corridas = "Corridas"
    case perfil = "Perfil"

    var systemImage: String {
        switch self {
        case .inicio: return "map.fill"
        case .corridas: return "clock.badge.checkmark.fill"
        case .perfil: return "person.crop.circle.fill"
        }
    }
}

struct DriverMainView: View {
    @EnvironmentObject private var auth: AuthFlowViewModel
    @EnvironmentObject private var permissions: PermissionsManager
    @EnvironmentObject private var voiceNavigator: VoiceNavigator
    @Environment(\.scenePhase) private var scenePhase

    @State private var selectedTab: DriverTab = .inicio
    @State private var isOnline = false
    @State private var incomingOffer: GiroRideOfferDTO?
    @State private var activeRide: GiroRideOfferDTO?
    @State private var rideStage: String = "accepted"
    @State private var confirmationCodeInput: String = ""
    @State private var rideError: String?
    @State private var isProcessingRideAction = false
    @State private var todayEarnings: Double = 0.0
    @State private var pollTask: Task<Void, Never>?

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                // Keep Mapbox 3D always mounted so switching tabs is instant with zero reload
                driverMapTab
                    .opacity(selectedTab == .inicio ? 1 : 0)
                    .allowsHitTesting(selectedTab == .inicio)

                if selectedTab == .corridas {
                    DriverRidesView()
                } else if selectedTab == .perfil {
                    DriverProfileView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            // Clean Native Bottom Tab Bar (Início, Corridas, Perfil)
            HStack(spacing: 0) {
                ForEach(DriverTab.allCases, id: \.self) { tab in
                    Button {
                        GiroKeyboard.dismiss()
                        selectedTab = tab
                    } label: {
                        VStack(spacing: 4) {
                            Image(systemName: tab.systemImage)
                                .symbolRenderingMode(.hierarchical)
                                .font(.system(size: 21, weight: .medium))
                                .symbolEffect(.bounce, value: selectedTab == tab)
                            Text(tab.rawValue)
                                .font(.giro(11, weight: .semibold))
                        }
                        .foregroundStyle(selectedTab == tab ? GiroColors.accent : GiroColors.textSecondary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 60)
                    }
                }
            }
            .background(Color(hex: 0x0B0E0B))
            .overlay(alignment: .top) {
                Rectangle()
                    .fill(GiroColors.hairline)
                    .frame(height: 1)
            }
        }
        .background(GiroColors.background.ignoresSafeArea())
        .onChange(of: scenePhase) { _, phase in
            if phase == .background && isOnline {
                permissions.notifyDriverOnlineInBackground()
            } else if phase == .active {
                permissions.clearDriverOnlineNotifications()
            }
        }
        .onChange(of: isOnline) { _, online in
            if online {
                startDriverDispatchLoop()
            } else {
                stopDriverDispatchLoop()
                permissions.clearDriverOnlineNotifications()
                permissions.stopRideAlertSound()
                voiceNavigator.stopSpeaking()
            }
        }
        .onDisappear {
            stopDriverDispatchLoop()
            permissions.stopRideAlertSound()
        }
        .onReceive(NotificationCenter.default.publisher(for: .giroDriverGoOffline)) { _ in
            withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                isOnline = false
            }
            permissions.clearDriverOnlineNotifications()
            permissions.stopRideAlertSound()
            voiceNavigator.stopSpeaking()
        }
        .onReceive(NotificationCenter.default.publisher(for: .giroOpenDriverMap)) { _ in
            selectedTab = .inicio
            permissions.clearDriverOnlineNotifications()
        }
    }

    private var driverDispatchId: String {
        if let backendId = auth.authenticatedAccount?.backendUserId {
            return String(backendId)
        }
        if let contact = auth.authenticatedAccount?.contact.trimmingCharacters(in: .whitespacesAndNewlines), !contact.isEmpty {
            return "ios-\(contact.lowercased())"
        }
        return "ios-driver"
    }

    private var formattedEarnings: String {
        String(format: "R$ %.2f", todayEarnings).replacingOccurrences(of: ".", with: ",")
    }

    private func formatCurrency(_ value: Double) -> String {
        String(format: "R$ %.2f", value).replacingOccurrences(of: ".", with: ",")
    }

    private func startDriverDispatchLoop() {
        pollTask?.cancel()
        rideError = nil
        let driverId = driverDispatchId
        let name = auth.authenticatedAccount?.name ?? "Ciclista GIRO"
        let bikeParts = [auth.authenticatedAccount?.bikeType, auth.authenticatedAccount?.bikeColor]
            .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        let bikeModel = bikeParts.isEmpty ? "Bicicleta urbana" : bikeParts.joined(separator: " • ")

        pollTask = Task { @MainActor in
            var tick = 0
            while isOnline, !Task.isCancelled {
                let lat = permissions.userCoordinate?.latitude ?? -6.0462
                let lng = permissions.userCoordinate?.longitude ?? -38.4586

                if tick % 8 == 0 {
                    await GiroBackendService.shared.setDriverOnline(
                        driverId: driverId,
                        name: name,
                        bikeModel: bikeModel,
                        lat: lat,
                        lng: lng
                    )
                }

                if activeRide == nil,
                   let offer = await GiroBackendService.shared.pollRideOffer(
                       driverId: driverId,
                       lat: permissions.userCoordinate?.latitude,
                       lng: permissions.userCoordinate?.longitude
                   ) {
                    if incomingOffer?.deliveryId != offer.deliveryId {
                        withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) {
                            incomingOffer = offer
                        }
                        permissions.startRideAlertSound()
                        voiceNavigator.speak("Nova corrida de \(offer.storeName). Valor \(formatCurrency(offer.value)).")
                    }
                } else if activeRide == nil {
                    if incomingOffer != nil {
                        withAnimation {
                            incomingOffer = nil
                        }
                        permissions.stopRideAlertSound()
                    }
                }

                tick += 1
                try? await Task.sleep(nanoseconds: 2_000_000_000)
            }
        }
    }

    private func stopDriverDispatchLoop() {
        pollTask?.cancel()
        pollTask = nil
        incomingOffer = nil
        let driverId = driverDispatchId
        Task {
            await GiroBackendService.shared.setDriverOffline(driverId: driverId)
        }
    }

    private func acceptOffer(_ offer: GiroRideOfferDTO) {
        guard !isProcessingRideAction else { return }
        isProcessingRideAction = true
        rideError = nil
        permissions.stopRideAlertSound()
        let driverId = driverDispatchId

        Task { @MainActor in
            let accepted = await GiroBackendService.shared.acceptRideOffer(
                driverId: driverId,
                deliveryId: offer.deliveryId
            )
            isProcessingRideAction = false
            if accepted {
                withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) {
                    incomingOffer = nil
                    activeRide = offer
                    rideStage = "accepted"
                    confirmationCodeInput = ""
                }
                voiceNavigator.speak("Corrida aceita. Siga para retirada em \(offer.pickupAddr).")
            } else {
                incomingOffer = nil
                rideError = "Corrida não está mais disponível."
            }
        }
    }

    private func declineOffer(_ offer: GiroRideOfferDTO) {
        permissions.stopRideAlertSound()
        withAnimation {
            incomingOffer = nil
        }
        let driverId = driverDispatchId
        Task {
            await GiroBackendService.shared.declineRideOffer(driverId: driverId, deliveryId: offer.deliveryId)
        }
    }

    private func advanceRide(_ ride: GiroRideOfferDTO, nextStage: String, code: String? = nil) {
        guard !isProcessingRideAction else { return }
        isProcessingRideAction = true
        rideError = nil

        Task { @MainActor in
            let error = await GiroBackendService.shared.updateDeliveryStage(
                deliveryId: ride.deliveryId,
                status: nextStage,
                code: code
            )
            isProcessingRideAction = false
            if let error {
                rideError = error
                return
            }

            if nextStage == "arrived" {
                rideStage = "arrived"
                voiceNavigator.speak("Chegada confirmada na loja.")
            } else if nextStage == "started" {
                rideStage = "started"
                voiceNavigator.speak("Entrega iniciada. Siga até \(ride.dropoffAddr).")
            } else if nextStage == "completed" {
                todayEarnings += ride.value
                withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) {
                    activeRide = nil
                    rideStage = "accepted"
                    confirmationCodeInput = ""
                }
                voiceNavigator.speak("Entrega finalizada. Você ganhou \(formatCurrency(ride.value)).")
            }
        }
    }

    @ViewBuilder
    private func incomingOfferCard(_ offer: GiroRideOfferDTO) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("NOVA CORRIDA")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(Color(red: 0.25, green: 0.90, blue: 0.45))
                    Text(offer.storeName)
                        .font(.headline.weight(.bold))
                        .foregroundStyle(.white)
                }
                Spacer()
                Text(formatCurrency(offer.value))
                    .font(.title3.weight(.heavy))
                    .foregroundStyle(Color(red: 0.25, green: 0.90, blue: 0.45))
            }

            VStack(alignment: .leading, spacing: 6) {
                Label("Retirada: \(offer.pickupAddr)", systemImage: "bag.fill")
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.92))
                    .lineLimit(2)
                Label("Entrega: \(offer.dropoffAddr)", systemImage: "mappin.and.ellipse")
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.78))
                    .lineLimit(2)
                Text("\(String(format: "%.1f", offer.km)) km • \(offer.payment)")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.65))
            }

            if let rideError {
                Text(rideError)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.red)
            }

            HStack(spacing: 10) {
                Button {
                    declineOffer(offer)
                } label: {
                    Text("Recusar")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(Color.white.opacity(0.12), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .disabled(isProcessingRideAction)

                GiroPrimaryButton(title: isProcessingRideAction ? "Aceitando..." : "Aceitar", systemImage: nil) {
                    acceptOffer(offer)
                }
            }
        }
        .padding(18)
        .background(Color(red: 0.09, green: 0.11, blue: 0.09).opacity(0.96), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(Color(red: 0.25, green: 0.90, blue: 0.45).opacity(0.35), lineWidth: 1)
        )
        .padding(.horizontal, 16)
        .padding(.bottom, 16)
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }

    @ViewBuilder
    private func activeRideCard(_ ride: GiroRideOfferDTO) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(rideStage == "accepted" ? "INDO PARA RETIRADA" : (rideStage == "arrived" ? "NA LOJA" : "EM ENTREGA"))
                        .font(.caption.weight(.bold))
                        .foregroundStyle(Color(red: 0.25, green: 0.90, blue: 0.45))
                    Text("\(ride.storeName) • \(ride.clientName)")
                        .font(.headline.weight(.bold))
                        .foregroundStyle(.white)
                }
                Spacer()
                Text(formatCurrency(ride.value))
                    .font(.headline.weight(.bold))
                    .foregroundStyle(.white)
            }

            Text(rideStage == "accepted" ? ride.pickupAddr : ride.dropoffAddr)
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.85))
                .lineLimit(2)

            if ride.storeName.lowercased().contains("teste"), let testCode = ride.code {
                Text("Código da corrida teste: \(testCode)")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.70))
            }

            if rideStage == "started" {
                TextField("Código de 4 dígitos do cliente", text: $confirmationCodeInput)
                    .keyboardType(.numberPad)
                    .padding(12)
                    .background(Color.white.opacity(0.10), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .foregroundStyle(.white)
            }

            if let rideError {
                Text(rideError)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.red)
            }

            if rideStage == "accepted" {
                GiroPrimaryButton(title: isProcessingRideAction ? "Atualizando..." : "Cheguei na loja", systemImage: nil) {
                    advanceRide(ride, nextStage: "arrived")
                }
            } else if rideStage == "arrived" {
                GiroPrimaryButton(title: isProcessingRideAction ? "Atualizando..." : "Iniciar entrega", systemImage: nil) {
                    advanceRide(ride, nextStage: "started")
                }
            } else {
                GiroPrimaryButton(title: isProcessingRideAction ? "Finalizando..." : "Finalizar entrega", systemImage: nil) {
                    advanceRide(ride, nextStage: "completed", code: confirmationCodeInput)
                }
            }
        }
        .padding(18)
        .background(Color(red: 0.09, green: 0.11, blue: 0.09).opacity(0.96), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(Color.white.opacity(0.14), lineWidth: 1)
        )
        .padding(.horizontal, 16)
        .padding(.bottom, 16)
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }

    private var driverMapTab: some View {
        ZStack(alignment: .bottom) {
            GiroMapboxView(
                coordinate: permissions.userCoordinate,
                destinationCoordinate: activeRide != nil
                    ? (rideStage == "accepted" ? activeRide?.pickupCoordinate : activeRide?.dropoffCoordinate)
                    : incomingOffer?.pickupCoordinate,
                interactive: true
            )
            .ignoresSafeArea(edges: .top)

            // Top Floating Bar (Standardized GIRO | Status Pill)
            VStack {
                HStack(spacing: 8) {
                    if isOnline {
                        HStack(spacing: 8) {
                            Image("giro_logo")
                                .resizable()
                                .scaledToFit()
                                .frame(height: 14)

                            Rectangle()
                                .fill(GiroColors.borderStrong)
                                .frame(width: 1, height: 14)

                            Circle()
                                .fill(GiroColors.accent)
                                .frame(width: 8, height: 8)
                                .shadow(color: GiroColors.accent, radius: 4)

                            Text("Online")
                                .font(.giro(13, weight: .bold))
                                .foregroundStyle(GiroColors.textPrimary)
                                .lineLimit(1)
                                .fixedSize(horizontal: true, vertical: false)

                            Button {
                                withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) {
                                    isOnline = false
                                }
                            } label: {
                                Image(systemName: "power")
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundStyle(GiroColors.danger)
                                    .frame(width: 28, height: 28)
                                    .background(GiroColors.danger.opacity(0.14))
                                    .clipShape(Circle())
                            }
                            .accessibilityLabel("Ficar offline")
                        }
                        .padding(.leading, 13)
                        .padding(.trailing, 6)
                        .frame(height: 40)
                        .background(GiroColors.background.opacity(0.90))
                        .clipShape(Capsule())
                        .overlay(
                            Capsule()
                                .stroke(GiroColors.accent.opacity(0.55), lineWidth: 1)
                        )
                    } else {
                        HStack(spacing: 8) {
                            Image("giro_logo")
                                .resizable()
                                .scaledToFit()
                                .frame(height: 14)

                            Rectangle()
                                .fill(GiroColors.borderStrong)
                                .frame(width: 1, height: 14)

                            Circle()
                                .fill(GiroColors.textSecondary)
                                .frame(width: 8, height: 8)

                            Text("Offline")
                                .font(.giro(13, weight: .bold))
                                .foregroundStyle(GiroColors.textSecondary)
                                .lineLimit(1)
                                .fixedSize(horizontal: true, vertical: false)
                        }
                        .padding(.horizontal, 13)
                        .frame(height: 40)
                        .background(GiroColors.background.opacity(0.88))
                        .clipShape(Capsule())
                        .overlay(
                            Capsule()
                                .stroke(GiroColors.borderStrong, lineWidth: 1)
                        )
                    }

                    Spacer()

                    Text(formattedEarnings)
                        .font(.giro(13.5, weight: .heavy))
                        .foregroundStyle(GiroColors.accent)
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                        .padding(.horizontal, 14)
                        .frame(height: 40)
                        .background(GiroColors.background.opacity(0.88))
                        .clipShape(Capsule())
                        .overlay(Capsule().stroke(GiroColors.borderStrong, lineWidth: 1))

                    // Voice Navigation Sound Toggle (Mute / Unmute)
                    Button {
                        voiceNavigator.toggleVoice()
                    } label: {
                        Image(systemName: voiceNavigator.isVoiceEnabled ? "speaker.wave.2.fill" : "speaker.slash.fill")
                            .symbolRenderingMode(.hierarchical)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(voiceNavigator.isVoiceEnabled ? GiroColors.accent : GiroColors.textSecondary)
                            .frame(width: 40, height: 40)
                            .background(GiroColors.background.opacity(0.88))
                            .clipShape(Circle())
                            .overlay(
                                Circle()
                                    .stroke(
                                        voiceNavigator.isVoiceEnabled ? GiroColors.accent.opacity(0.45) : GiroColors.borderStrong,
                                        lineWidth: 1
                                    )
                            )
                    }
                    .accessibilityLabel(voiceNavigator.isVoiceEnabled ? "Desativar narração" : "Ativar narração")
                }
                .padding(.horizontal, 14)
                .padding(.top, 10)

                Spacer()
            }

            if let offer = incomingOffer, activeRide == nil {
                incomingOfferCard(offer)
            } else if let ride = activeRide {
                activeRideCard(ride)
            }

            // Bottom Sheet ONLY when Offline (disappears completely when Online until a ride arrives)
            if !isOnline {
                VStack(alignment: .leading, spacing: 14) {
                    Capsule()
                        .fill(Color.white.opacity(0.18))
                        .frame(width: 38, height: 4)
                        .frame(maxWidth: .infinity)

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Você está offline")
                            .font(.giro(19, weight: .heavy))
                            .foregroundStyle(GiroColors.textPrimary)

                        Text("Fique disponível no mapa para receber chamadas de entregas das lojas.")
                            .font(.giro(13.5, weight: .regular))
                            .foregroundStyle(GiroColors.textSecondary)
                    }

                    GiroPrimaryButton(title: "Ficar disponível", systemImage: nil) {
                        withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) {
                            isOnline = true
                        }
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 10)
                .padding(.bottom, 18)
                .background(Color(hex: 0x0E110E).opacity(0.96))
                .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .stroke(GiroColors.borderStrong, lineWidth: 1)
                )
                .shadow(color: .black.opacity(0.6), radius: 24, y: 8)
                .padding(.horizontal, 12)
                .padding(.bottom, 14)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
    }
}

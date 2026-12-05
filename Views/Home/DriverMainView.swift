import SwiftUI
import UIKit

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
    @State private var backgroundTaskId: UIBackgroundTaskIdentifier = .invalid

    var body: some View {
        VStack(spacing: 0) {
            ZStack(alignment: .bottom) {
                // Keep Mapbox 3D always mounted so switching tabs is instant with zero reload
                driverMapTab
                    .opacity(selectedTab == .inicio ? 1 : 0)
                    .allowsHitTesting(selectedTab == .inicio)

                if selectedTab == .corridas {
                    DriverRidesView()
                } else if selectedTab == .perfil {
                    DriverProfileView()
                }

                // Persistent status banner when on Corridas/Perfil while Online or Active Ride
                if selectedTab != .inicio && (isOnline || activeRide != nil) {
                    VStack {
                        HStack(spacing: 8) {
                            Circle()
                                .fill(GiroColors.accent)
                                .frame(width: 8, height: 8)
                                .shadow(color: GiroColors.accent, radius: 4)

                            Text(activeRide != nil ? "Corrida em andamento · \(activeRide?.storeName ?? "")" : "Você está online · Aguardando corridas")
                                .font(.giro(13, weight: .bold))
                                .foregroundStyle(GiroColors.textPrimary)
                                .lineLimit(1)

                            Spacer()

                            Button {
                                selectedTab = .inicio
                            } label: {
                                Text("Abrir mapa")
                                    .font(.giro(12, weight: .bold))
                                    .foregroundStyle(GiroColors.background)
                                    .padding(.horizontal, 10)
                                    .frame(height: 28)
                                    .background(GiroColors.accent)
                                    .clipShape(Capsule())
                            }
                        }
                        .padding(.horizontal, 14)
                        .frame(height: 44)
                        .background(Color(hex: 0x0E110E).opacity(0.95))
                        .clipShape(Capsule())
                        .overlay(Capsule().stroke(GiroColors.accent.opacity(0.45), lineWidth: 1))
                        .padding(.horizontal, 14)
                        .padding(.top, 10)

                        Spacer()
                    }
                    .allowsHitTesting(true)
                }

                if selectedTab != .inicio, let offer = incomingOffer, activeRide == nil {
                    incomingOfferCard(offer)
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
            if phase == .background && (isOnline || activeRide != nil) {
                permissions.notifyDriverOnlineInBackground()
                beginBackgroundPollingTask()
            } else if phase == .active {
                permissions.clearDriverOnlineNotifications()
                endBackgroundPollingTask()
            }
        }
        .onChange(of: isOnline) { _, online in
            if online {
                permissions.startDriverTracking()
                startDriverDispatchLoop()
            } else {
                Task {
                    await GiroBackendService.shared.setDriverOffline(driverId: driverDispatchId)
                }
                permissions.stopDriverTracking()
                stopDriverDispatchLoop()
                permissions.clearDriverOnlineNotifications()
                permissions.stopRideAlertSound()
                voiceNavigator.stopSpeaking()
                endBackgroundPollingTask()
            }
        }
        .onDisappear {
            permissions.stopDriverTracking()
            stopDriverDispatchLoop()
            permissions.stopRideAlertSound()
            voiceNavigator.stopSpeaking()
            endBackgroundPollingTask()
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
                guard let currentLocation = permissions.userCoordinate else {
                    rideError = "Aguardando a localizacao GPS do ciclista."
                    try? await Task.sleep(nanoseconds: 1_500_000_000)
                    continue
                }
                let lat = currentLocation.latitude
                let lng = currentLocation.longitude

                if tick % 8 == 0 {
                    let confirmed = await GiroBackendService.shared.setDriverOnline(
                        driverId: driverId,
                        name: name,
                        bikeModel: bikeModel,
                        lat: lat,
                        lng: lng
                    )
                    if confirmed {
                        if rideError?.hasPrefix("Não foi possível confirmar") == true { rideError = nil }
                    } else {
                        rideError = "Não foi possível confirmar seu status online no servidor. Entre novamente e tente ficar disponível."
                    }
                }

                if activeRide == nil,
                   let offer = await GiroBackendService.shared.pollRideOffer(
                       driverId: driverId,
                       lat: currentLocation.latitude,
                       lng: currentLocation.longitude
                   ) {
                    if incomingOffer?.deliveryId != offer.deliveryId {
                        withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) {
                            incomingOffer = offer
                        }
                        permissions.scheduleIncomingRideAlert(
                            storeName: offer.storeName,
                            fareText: formatCurrency(offer.value),
                            distanceText: "\(String(format: "%.1f", offer.km)) km",
                            delaySeconds: 0.5
                        )
                        permissions.startRideAlertSound()
                        voiceNavigator.speak("Nova corrida de \(offer.storeName). Valor \(formatCurrency(offer.value)).")
                    }
                } else if activeRide == nil {
                    if incomingOffer != nil {
                        withAnimation {
                            incomingOffer = nil
                        }
                        permissions.stopRideAlertSound()
                        voiceNavigator.stopSpeaking()
                    }
                }

                tick += 1
                try? await Task.sleep(nanoseconds: 2_000_000_000)
            }
        }
    }

    private func beginBackgroundPollingTask() {
        guard backgroundTaskId == .invalid else { return }
        backgroundTaskId = UIApplication.shared.beginBackgroundTask(withName: "GiroDriverDispatch") {
            Task { @MainActor in
                endBackgroundPollingTask()
            }
        }
    }

    private func endBackgroundPollingTask() {
        guard backgroundTaskId != .invalid else { return }
        UIApplication.shared.endBackgroundTask(backgroundTaskId)
        backgroundTaskId = .invalid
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
        voiceNavigator.stopSpeaking()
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
                    selectedTab = .inicio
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
        voiceNavigator.stopSpeaking()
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
    private func rideAddressRow(assetName: String, label: String, address: String, isPrimary: Bool = true) -> some View {
        HStack(alignment: .center, spacing: 10) {
            Image(assetName)
                .resizable()
                .scaledToFit()
                .frame(width: 22, height: 22)
                .padding(6)
                .background(GiroColors.surface)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(GiroColors.hairline, lineWidth: 1)
                )

            VStack(alignment: .leading, spacing: 1) {
                Text(label)
                    .font(.giro(11, weight: .bold))
                    .foregroundStyle(isPrimary ? GiroColors.accent : GiroColors.textSecondary)
                Text(address)
                    .font(.giro(13.5, weight: .semibold))
                    .foregroundStyle(isPrimary ? GiroColors.textPrimary : GiroColors.textSecondary)
                    .lineLimit(2)
            }
        }
    }

    @ViewBuilder
    private func incomingOfferCard(_ offer: GiroRideOfferDTO) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Capsule()
                .fill(Color.white.opacity(0.18))
                .frame(width: 38, height: 4)
                .frame(maxWidth: .infinity)

            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("NOVA CORRIDA")
                        .font(.giro(11.5, weight: .bold))
                        .foregroundStyle(GiroColors.accent)
                    Text(offer.storeName)
                        .font(.giro(19, weight: .heavy))
                        .foregroundStyle(GiroColors.textPrimary)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text(formatCurrency(offer.value))
                        .font(.giro(20, weight: .heavy))
                        .foregroundStyle(GiroColors.accent)
                    Text("\(String(format: "%.1f", offer.km)) km · \(offer.payment)")
                        .font(.giro(12, weight: .semibold))
                        .foregroundStyle(GiroColors.textSecondary)
                }
            }

            VStack(alignment: .leading, spacing: 10) {
                rideAddressRow(assetName: "illo_store", label: "RETIRADA", address: offer.pickupAddr, isPrimary: true)
                rideAddressRow(assetName: "illo_pin", label: "ENTREGA", address: offer.dropoffAddr, isPrimary: false)
            }

            if let rideError {
                Text(rideError)
                    .font(.giro(12.5, weight: .semibold))
                    .foregroundStyle(GiroColors.danger)
            }

            HStack(spacing: 10) {
                GiroSecondaryButton(title: "Recusar") {
                    declineOffer(offer)
                }
                .disabled(isProcessingRideAction)

                GiroPrimaryButton(title: isProcessingRideAction ? "Aceitando..." : "Aceitar", systemImage: nil) {
                    acceptOffer(offer)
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
                .stroke(GiroColors.accent.opacity(0.42), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.6), radius: 24, y: 8)
        .padding(.horizontal, 12)
        .padding(.bottom, 14)
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }

    @ViewBuilder
    private func activeRideCard(_ ride: GiroRideOfferDTO) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Capsule()
                .fill(Color.white.opacity(0.18))
                .frame(width: 38, height: 4)
                .frame(maxWidth: .infinity)

            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(rideStage == "accepted" ? "INDO PARA RETIRADA" : (rideStage == "arrived" ? "NA LOJA" : "EM ENTREGA"))
                        .font(.giro(11.5, weight: .bold))
                        .foregroundStyle(GiroColors.accent)
                    Text("\(ride.storeName) · \(ride.clientName)")
                        .font(.giro(18, weight: .heavy))
                        .foregroundStyle(GiroColors.textPrimary)
                }
                Spacer()
                Text(formatCurrency(ride.value))
                    .font(.giro(17, weight: .heavy))
                    .foregroundStyle(GiroColors.accent)
            }

            rideAddressRow(
                assetName: rideStage == "accepted" ? "illo_store" : "illo_pin",
                label: rideStage == "accepted" ? "RETIRADA" : "ENTREGA",
                address: rideStage == "accepted" ? ride.pickupAddr : ride.dropoffAddr,
                isPrimary: true
            )

            if rideStage == "started" {
                TextField("Código de 4 dígitos do cliente", text: $confirmationCodeInput)
                    .font(.giro(15, weight: .semibold))
                    .keyboardType(.numberPad)
                    .padding(.horizontal, 14)
                    .frame(height: 48)
                    .background(GiroColors.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(GiroColors.hairline, lineWidth: 1))
                    .foregroundStyle(GiroColors.textPrimary)
            }

            if let rideError {
                Text(rideError)
                    .font(.giro(12.5, weight: .semibold))
                    .foregroundStyle(GiroColors.danger)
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

    private var driverMapTab: some View {
        ZStack(alignment: .bottom) {
            GiroMapboxView(
                coordinate: permissions.userCoordinate,
                destinationCoordinate: activeRide != nil
                    ? (rideStage == "accepted" ? activeRide?.pickupCoordinate : activeRide?.dropoffCoordinate)
                    : incomingOffer?.pickupCoordinate,
                interactive: true,
                followDriver: isOnline || activeRide != nil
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

            if isOnline, incomingOffer == nil, activeRide == nil, let rideError {
                Text(rideError)
                    .font(.giro(12, weight: .semibold))
                    .foregroundStyle(GiroColors.danger)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .frame(maxWidth: .infinity)
                    .background(Color(hex: 0x0E110E).opacity(0.96))
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .padding(.horizontal, 14)
                    .padding(.bottom, 14)
                    .frame(maxHeight: .infinity, alignment: .bottom)
            }
        }
    }
}

import SwiftUI
import UIKit

enum StoreTab: String, CaseIterable {
    case inicio = "Início"
    case entregas = "Entregas"
    case perfil = "Perfil"

    var systemImage: String {
        switch self {
        case .inicio: return "map.fill"
        case .entregas: return "shippingbox.fill"
        case .perfil: return "storefront.fill"
        }
    }
}

struct StoreMainView: View {
    @EnvironmentObject private var auth: AuthFlowViewModel
    @EnvironmentObject private var permissions: PermissionsManager
    @EnvironmentObject private var voiceNavigator: VoiceNavigator

    @StateObject private var storeVM = StoreDeliveryViewModel()
    @State private var selectedTab: StoreTab = .inicio
    @State private var selectedRatingStars = 5
    @State private var searchRunnerOffset: CGFloat = -0.5

    private var storeName: String {
        auth.authenticatedAccount?.storeName ?? "Minha Loja"
    }

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                // Keep Mapbox 3D always mounted so switching tabs is instant with zero reload
                storeMapTab
                    .opacity(selectedTab == .inicio ? 1 : 0)
                    .allowsHitTesting(selectedTab == .inicio)

                if selectedTab == .entregas {
                    StoreDeliveriesView(storeVM: storeVM) {
                        selectedTab = .inicio
                    }
                } else if selectedTab == .perfil {
                    StoreProfileView(storeVM: storeVM)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            // Clean Native Bottom Tab Bar (Início, Entregas, Perfil)
            HStack(spacing: 0) {
                ForEach(StoreTab.allCases, id: \.self) { tab in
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
        .task { permissions.startDriverTracking(); await storeVM.refreshFromServer() }
        .onDisappear { permissions.stopDriverTracking() }
    }

    private var activeRouteCoordinate: CLLocationCoordinate2D? {
        guard storeVM.phase != .idle && storeVM.phase != .delivered else { return nil }
        return storeVM.selectedDropoffCoordinate
    }

    private var storeMapTab: some View {
        ZStack(alignment: .bottom) {
            GiroMapboxView(
                coordinate: permissions.userCoordinate,
                destinationCoordinate: activeRouteCoordinate,
                interactive: true,
                isSearching: storeVM.phase == .searching
            )
            .ignoresSafeArea(edges: .top)
            .dismissKeyboardOnTap()

            // Top Floating Bar (Clean: GIRO | Store Name + Sound Toggle)
            VStack {
                HStack(spacing: 8) {
                    HStack(spacing: 8) {
                        Image("giro_logo")
                            .resizable()
                            .scaledToFit()
                            .frame(height: 14)

                        Rectangle()
                            .fill(GiroColors.borderStrong)
                            .frame(width: 1, height: 14)

                        Text(storeName)
                            .font(.giro(13, weight: .bold))
                            .foregroundStyle(GiroColors.textPrimary)
                            .lineLimit(1)
                    }
                    .padding(.horizontal, 13)
                    .frame(height: 40)
                    .background(GiroColors.background.opacity(0.88))
                    .clipShape(Capsule())
                    .overlay(Capsule().stroke(GiroColors.borderStrong, lineWidth: 1))

                    Spacer()

                    // Voice Narration Toggle (Mute / Unmute)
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

            // Floating Uber-style Bottom Sheet
            VStack(alignment: .leading, spacing: 14) {
                Capsule()
                    .fill(Color.white.opacity(0.18))
                    .frame(width: 38, height: 4)
                    .frame(maxWidth: .infinity)

                switch storeVM.phase {
                case .idle:
                    idleSheetContent
                case .composing:
                    composeSheetContent
                case .searching:
                    searchingSheetContent
                case .comingToStore, .arrivedAtStore, .outForDelivery, .delivered:
                    trackingSheetContent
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
        }
    }

    // MARK: - Sheet Stages
    private var idleSheetContent: some View {
        Button {
            storeVM.openCompose()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(GiroColors.accent)

                Text("Para onde vai a entrega?")
                    .font(.giro(16, weight: .bold))
                    .foregroundStyle(GiroColors.textPrimary)

                Spacer()
            }
            .padding(.horizontal, 16)
            .frame(height: 54)
            .background(GiroColors.surface)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(GiroScaleButtonStyle())
    }

    private var composeSheetContent: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                GiroBackButton {
                    storeVM.cancelCompose()
                }
                Text("Nova entrega")
                    .font(.giro(18, weight: .heavy))
                    .foregroundStyle(GiroColors.textPrimary)
            }

            storeComposeField(icon: "person.fill", placeholder: "Nome da cliente", text: $storeVM.clientName)
            storeComposeField(icon: "phone.fill", placeholder: "WhatsApp da cliente", text: $storeVM.clientWhatsapp, keyboard: .phonePad)
            storeComposeField(icon: "mappin.and.ellipse", placeholder: "Endereço da cliente", text: Binding(get: { storeVM.dropoffAddress }, set: { storeVM.updateDropoffAddress($0) }))
            if let dispatchError = storeVM.dispatchError { Text(dispatchError).font(.giro(12, weight: .semibold)).foregroundStyle(GiroColors.danger) }
            if !storeVM.addressSuggestions.isEmpty {
                VStack(spacing: 0) {
                    ForEach(storeVM.addressSuggestions) { address in
                        Button { storeVM.selectDropoffAddress(address) } label: {
                            HStack(spacing: 10) {
                                Image(systemName: "mappin.circle.fill").foregroundStyle(GiroColors.accent)
                                Text(address.label).font(.giro(13, weight: .medium)).foregroundStyle(GiroColors.textPrimary).multilineTextAlignment(.leading)
                                Spacer(minLength: 0)
                            }.frame(maxWidth: .infinity, alignment: .leading).padding(12)
                        }.buttonStyle(.plain)
                        if address != storeVM.addressSuggestions.last { Divider().overlay(GiroColors.textSecondary.opacity(0.16)) }
                    }
                }.background(GiroColors.surface).clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }

            HStack(spacing: 16) {
                ForEach(["Pix", "Dinheiro"], id: \.self) { method in
                    Button {
                        storeVM.paymentMethod = method
                    } label: {
                        Text(method)
                            .font(.giro(14, weight: storeVM.paymentMethod == method ? .bold : .medium))
                            .foregroundStyle(storeVM.paymentMethod == method ? GiroColors.accent : GiroColors.textSecondary)
                    }
                }
                Spacer()
            }
            .padding(.vertical, 4)

            GiroPrimaryButton(
                title: "Chamar ciclista",
                systemImage: nil,
                isDisabled: storeVM.clientName.trimmingCharacters(in: .whitespaces).isEmpty ||
                    storeVM.dropoffAddress.trimmingCharacters(in: .whitespaces).isEmpty
            ) {
                storeVM.callCyclist(voice: voiceNavigator, pickupCoordinate: permissions.userCoordinate)
            }
        }
    }

    private var searchingSheetContent: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Uber-Style Single Running Line (Back and Forth)
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.white.opacity(0.10))
                        .frame(height: 3.5)

                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [.clear, GiroColors.accent, .white, GiroColors.accent, .clear],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: geo.size.width * 0.42, height: 3.5)
                        .offset(x: geo.size.width * searchRunnerOffset)
                }
            }
            .frame(height: 4)
            .clipped()
            .onAppear {
                searchRunnerOffset = -0.1
                withAnimation(.easeInOut(duration: 1.05).repeatForever(autoreverses: true)) {
                    searchRunnerOffset = 0.68
                }
            }

            Text("Procurando ciclista próximo...")
                .font(.giro(18, weight: .heavy))
                .foregroundStyle(GiroColors.textPrimary)

            Text("Enviando corrida para as bikes mais próximas da sua loja.")
            if let dispatchError = storeVM.dispatchError { Text(dispatchError).font(.giro(12, weight: .semibold)).foregroundStyle(GiroColors.danger) }
                .font(.giro(13.5, weight: .regular))
                .foregroundStyle(GiroColors.textSecondary)

            GiroSecondaryButton(title: "Cancelar busca") {
                storeVM.cancelSearch()
            }
        }
    }

    private var trackingSheetContent: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let delivery = storeVM.activeDelivery {
                // Status Header
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(phaseEyebrow)
                            .font(.giro(12, weight: .bold))
                            .foregroundStyle(GiroColors.accent)

                        Text(phaseHeadline(delivery: delivery))
                            .font(.giro(19, weight: .heavy))
                            .foregroundStyle(GiroColors.textPrimary)
                    }

                    Spacer()

                    Text("Cód. \(delivery.code)")
                        .font(.giro(13, weight: .bold))
                        .foregroundStyle(GiroColors.textPrimary)
                }

                // Rider Info + Background-Removed Bicycle Photo (Clean, No Heavy Box)
                HStack(spacing: 12) {
                    Image("illo_user")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 42, height: 42)
                        .clipShape(Circle())

                    VStack(alignment: .leading, spacing: 2) {
                        Text(delivery.riderName)
                            .font(.giro(15.5, weight: .bold))
                            .foregroundStyle(GiroColors.textPrimary)

                        HStack(spacing: 4) {
                            Image(systemName: "star.fill")
                                .font(.system(size: 11))
                                .foregroundStyle(Color(hex: 0xFFC53D))
                            Text(
                                "\(String(format: "%.1f", storeVM.riderAverageRating).replacingOccurrences(of: ".", with: ",")) (\(storeVM.riderRatingsCount)) · \(storeVM.acceptedDriverBikeModel)"
                            )
                            .font(.giro(12.5, weight: .medium))
                            .foregroundStyle(GiroColors.textSecondary)
                            .lineLimit(1)
                        }
                    }

                    Spacer(minLength: 4)

                    Group {
                        if let bikeCutout = storeVM.acceptedDriverBikeImage {
                            Image(uiImage: bikeCutout)
                                .resizable()
                                .scaledToFit()
                        } else {
                            Image("illo_bike")
                                .resizable()
                                .scaledToFit()
                        }
                    }
                    .frame(width: 64, height: 46)

                    if let waURL = storeVM.whatsappURL(for: delivery) {
                        Link(destination: waURL) {
                            Text("WhatsApp")
                                .font(.giro(12.5, weight: .semibold))
                                .foregroundStyle(GiroColors.textPrimary)
                                .padding(.horizontal, 11)
                                .frame(height: 30)
                                .overlay(Capsule().stroke(GiroColors.borderStrong, lineWidth: 1))
                        }
                    }
                }

                // Client destination
                Text("\(delivery.clientName) · \(delivery.address)")
                    .font(.giro(13, weight: .regular))
                    .foregroundStyle(GiroColors.textSecondary)
                    .lineLimit(1)

                // Dynamic Phase Actions
                switch storeVM.phase {
                case .comingToStore:
                    GiroSecondaryButton(title: "Confirmar que o ciclista chegou") {
                        storeVM.confirmArrivedNow(voice: voiceNavigator)
                    }
                case .arrivedAtStore:
                    GiroPrimaryButton(title: "Iniciar entrega", systemImage: nil) {
                        storeVM.startDeliveryToCustomer(voice: voiceNavigator)
                    }
                case .outForDelivery:
                    GiroSecondaryButton(title: "Marcar como entregue") {
                        storeVM.completeActiveDelivery(voice: voiceNavigator)
                    }
                case .delivered:
                    if !storeVM.didRateActiveRider {
                        VStack(spacing: 10) {
                            Text("Avaliar \(delivery.riderName.split(separator: " ").first.map(String.init) ?? "ciclista")")
                                .font(.giro(14, weight: .bold))
                                .foregroundStyle(GiroColors.textPrimary)

                            HStack(spacing: 12) {
                                ForEach(1...5, id: \.self) { star in
                                    Button {
                                        selectedRatingStars = star
                                    } label: {
                                        Image(systemName: star <= selectedRatingStars ? "star.fill" : "star")
                                            .font(.system(size: 26))
                                            .foregroundStyle(star <= selectedRatingStars ? Color(hex: 0xFFC53D) : GiroColors.textSecondary)
                                    }
                                }
                            }

                            GiroPrimaryButton(title: "Enviar avaliação", systemImage: nil) {
                                storeVM.rateActiveRider(stars: selectedRatingStars)
                            }
                        }
                    } else {
                        Text("Avaliação enviada! Obrigado.")
                            .font(.giro(13.5, weight: .bold))
                            .foregroundStyle(GiroColors.accent)
                    }

                    GiroSecondaryButton(title: "Nova entrega") {
                        selectedRatingStars = 5
                        storeVM.resetForNewDelivery()
                    }
                default:
                    EmptyView()
                }
            }
        }
    }

    private var phaseEyebrow: String {
        switch storeVM.phase {
        case .comingToStore: return "Ciclista indo para a loja"
        case .arrivedAtStore: return "Na porta da loja"
        case .outForDelivery: return "Saiu para entrega"
        case .delivered: return "Entrega concluída"
        default: return ""
        }
    }

    private func phaseHeadline(delivery: StoreDeliveryRecord) -> String {
        switch storeVM.phase {
        case .comingToStore:
            return "Está a \(storeVM.remainingMetersToStore) m de você"
        case .arrivedAtStore:
            return "Seu motorista acabou de chegar"
        case .outForDelivery:
            return "A caminho de \(delivery.clientName)"
        case .delivered:
            return "Encomenda entregue!"
        default:
            return ""
        }
    }

    private func storeComposeField(
        icon: String,
        placeholder: String,
        text: Binding<String>,
        keyboard: UIKeyboardType = .default
    ) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(GiroColors.textSecondary)
                .frame(width: 18)

            TextField(
                "",
                text: text,
                prompt: Text(placeholder).foregroundStyle(GiroColors.textSecondary.opacity(0.65))
            )
            .font(.giro(15, weight: .medium))
            .foregroundStyle(GiroColors.textPrimary)
            .tint(GiroColors.accent)
            .keyboardType(keyboard)
        }
        .padding(.vertical, 10)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(GiroColors.hairline)
                .frame(height: 1)
        }
    }
}

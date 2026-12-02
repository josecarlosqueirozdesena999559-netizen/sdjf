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
            if !online {
                permissions.clearDriverOnlineNotifications()
                permissions.stopRideAlertSound()
                voiceNavigator.stopSpeaking()
            }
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

    private var driverMapTab: some View {
        ZStack(alignment: .bottom) {
            GiroMapboxView(
                coordinate: permissions.userCoordinate,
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

                    Text("R$ 0,00")
                        .font(.giro(13.5, weight: .heavy))
                        .foregroundStyle(GiroColors.accent)
                        .padding(.horizontal, 15)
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

                    Button {
                        auth.logout()
                    } label: {
                        Image(systemName: "rectangle.portrait.and.arrow.right")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(GiroColors.textPrimary)
                            .frame(width: 40, height: 40)
                            .background(GiroColors.background.opacity(0.88))
                            .clipShape(Circle())
                            .overlay(Circle().stroke(GiroColors.borderStrong, lineWidth: 1))
                    }
                }
                .padding(.horizontal, 14)
                .padding(.top, 10)

                Spacer()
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

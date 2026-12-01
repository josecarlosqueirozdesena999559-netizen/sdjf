import SwiftUI

enum DriverTab: String, CaseIterable {
    case inicio = "Início"
    case corridas = "Corridas"
    case perfil = "Perfil"
    case ajustes = "Ajustes"

    var systemImage: String {
        switch self {
        case .inicio: return "location.fill"
        case .corridas: return "clock.fill"
        case .perfil: return "person.crop.circle.fill"
        case .ajustes: return "gearshape.fill"
        }
    }
}

struct DriverMainView: View {
    @EnvironmentObject private var auth: AuthFlowViewModel
    @EnvironmentObject private var permissions: PermissionsManager

    @State private var selectedTab: DriverTab = .inicio
    @State private var isOnline = false
    @State private var runnerOffset: CGFloat = -0.5

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                switch selectedTab {
                case .inicio:
                    driverMapTab
                case .corridas, .perfil, .ajustes:
                    GiroColors.background.ignoresSafeArea()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            // Clean Native Bottom Tab Bar (Início, Corridas, Perfil, Ajustes)
            HStack(spacing: 0) {
                ForEach(DriverTab.allCases, id: \.self) { tab in
                    Button {
                        GiroKeyboard.dismiss()
                        selectedTab = tab
                    } label: {
                        VStack(spacing: 4) {
                            Image(systemName: tab.systemImage)
                                .font(.system(size: 20, weight: .semibold))
                            Text(tab.rawValue)
                                .font(.giro(11, weight: .semibold))
                        }
                        .foregroundStyle(selectedTab == tab ? GiroColors.accent : GiroColors.textSecondary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 58)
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
    }

    private var driverMapTab: some View {
        ZStack(alignment: .bottom) {
            GiroMapboxView(
                coordinate: permissions.userCoordinate,
                interactive: true
            )
            .ignoresSafeArea(edges: .top)

            // Top Floating Bar
            VStack {
                HStack(spacing: 10) {
                    Button {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                            isOnline.toggle()
                        }
                    } label: {
                        HStack(spacing: 8) {
                            Circle()
                                .fill(isOnline ? GiroColors.accent : GiroColors.textSecondary)
                                .frame(width: 9, height: 9)
                                .shadow(color: isOnline ? GiroColors.accent : .clear, radius: 5)
                            Text(isOnline ? "Disponível" : "Offline")
                                .font(.giro(13, weight: .bold))
                                .foregroundStyle(GiroColors.textPrimary)
                        }
                        .padding(.horizontal, 15)
                        .frame(height: 40)
                        .background(GiroColors.background.opacity(0.88))
                        .clipShape(Capsule())
                        .overlay(
                            Capsule()
                                .stroke(isOnline ? GiroColors.accent.opacity(0.55) : GiroColors.borderStrong, lineWidth: 1)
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

            // Floating Uber-style Bottom Sheet (Offline -> Ficar disponível -> Aguardando)
            VStack(alignment: .leading, spacing: 14) {
                Capsule()
                    .fill(Color.white.opacity(0.18))
                    .frame(width: 38, height: 4)
                    .frame(maxWidth: .infinity)

                if isOnline {
                    // Single Uber Running Line
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule()
                                .fill(Color.white.opacity(0.10))
                                .frame(height: 3)

                            Capsule()
                                .fill(
                                    LinearGradient(
                                        colors: [.clear, GiroColors.accent, .white, .clear],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                                .frame(width: geo.size.width * 0.42, height: 3)
                                .offset(x: geo.size.width * runnerOffset)
                        }
                    }
                    .frame(height: 3)
                    .clipped()
                    .onAppear {
                        runnerOffset = -0.5
                        withAnimation(.easeInOut(duration: 1.35).repeatForever(autoreverses: false)) {
                            runnerOffset = 1.1
                        }
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Você está disponível")
                            .font(.giro(19, weight: .heavy))
                            .foregroundStyle(GiroColors.textPrimary)

                        Text("Aguardando uma loja chamar entrega na sua região...")
                            .font(.giro(13.5, weight: .regular))
                            .foregroundStyle(GiroColors.textSecondary)
                    }

                    GiroSecondaryButton(title: "Ficar offline") {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                            isOnline = false
                        }
                    }
                } else {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Você está offline")
                            .font(.giro(19, weight: .heavy))
                            .foregroundStyle(GiroColors.textPrimary)

                        Text("Fique disponível no mapa para receber chamadas de entregas das lojas.")
                            .font(.giro(13.5, weight: .regular))
                            .foregroundStyle(GiroColors.textSecondary)
                    }

                    GiroPrimaryButton(title: "Ficar disponível", systemImage: "power") {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                            isOnline = true
                        }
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
        }
    }
}

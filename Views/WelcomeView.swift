import SwiftUI

struct WelcomeView: View {
    @EnvironmentObject private var auth: AuthFlowViewModel
    @EnvironmentObject private var permissions: PermissionsManager

    @State private var contentVisible = false

    var body: some View {
        ZStack(alignment: .bottom) {
            // Mapbox 3D Background (Navigation Night + 3D Buildings)
            GiroMapboxView(
                coordinate: permissions.userCoordinate,
                interactive: false
            )
            .ignoresSafeArea()

            // Clean Dark Fade Overlay
            LinearGradient(
                stops: [
                    .init(color: GiroColors.background.opacity(0.18), location: 0.0),
                    .init(color: GiroColors.background.opacity(0.62), location: 0.46),
                    .init(color: GiroColors.background, location: 0.66),
                    .init(color: GiroColors.background, location: 1.0)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            // Foreground Content
            VStack(alignment: .leading, spacing: 0) {
                // Top Brand Header
                HStack(spacing: 8) {
                    Image(systemName: "bicycle")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(GiroColors.background)
                        .frame(width: 32, height: 32)
                        .background(GiroColors.accent)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                    Text("GIRO")
                        .font(.giro(22, weight: .heavy))
                        .tracking(-0.6)
                        .foregroundStyle(GiroColors.textPrimary)

                    Spacer()
                }
                .padding(.top, 12)

                Spacer()

                // Headline & Actions
                VStack(alignment: .leading, spacing: 12) {
                    Text("Entregas locais\nde bicicleta.")
                        .font(.giro(34, weight: .heavy))
                        .tracking(-0.8)
                        .foregroundStyle(GiroColors.textPrimary)
                        .lineSpacing(2)

                    Text("Lojas solicitam entregas rápidas e ciclistas recebem 100% do valor, sem taxas.")
                        .font(.giro(15, weight: .regular))
                        .foregroundStyle(GiroColors.textSecondary)
                        .lineSpacing(3)
                        .padding(.bottom, 16)

                    VStack(spacing: 12) {
                        GiroPrimaryButton(title: "Entrar", systemImage: "arrow.right") {
                            auth.startLogin()
                        }

                        GiroSecondaryButton(title: "Criar conta") {
                            auth.startRegister()
                        }
                    }
                }
                .opacity(contentVisible ? 1 : 0)
                .offset(y: contentVisible ? 0 : 18)
                .animation(.spring(response: 0.5, dampingFraction: 0.86), value: contentVisible)
                .padding(.bottom, 18)
            }
            .padding(.horizontal, 24)
        }
        .onAppear {
            contentVisible = true
        }
    }
}

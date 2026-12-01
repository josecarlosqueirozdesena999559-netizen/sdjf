import SwiftUI

@main
struct EntregaLeveApp: App {
    @StateObject private var store = EntregasStore()

    var body: some Scene {
        WindowGroup {
            ZStack(alignment: .top) {
                ELColors.surface.ignoresSafeArea()

                Group {
                    switch store.flowStep {
                    case .welcomeLanding:
                        WelcomeLandingView()
                    case .loginEmail:
                        LoginEmailStepView()
                    case .loginPassword:
                        LoginPasswordStepView()
                    case .registerRole:
                        RegisterRoleStepView()
                    case .registerName:
                        RegisterNameStepView()
                    case .registerCPF:
                        RegisterCPFStepView()
                    case .registerTransport:
                        RegisterTransportStepView()
                    case .registerFacialPhoto:
                        RegisterFacialPhotoStepView()
                    case .registerTransportPhoto:
                        RegisterTransportPhotoStepView()
                    case .registerPassword:
                        RegisterPasswordStepView()
                    case .acceptTerms:
                        AcceptTermsView()
                    case .pushPermission:
                        PushPermissionView()
                    case .locationPermission:
                        LocationPermissionStepView()
                    case .welcomeSplash:
                        WelcomeSplashView()
                    case .main:
                        MainTabContainerView()
                    }
                }
                .environmentObject(store)

                if let msg = store.toastMessage {
                    HStack(spacing: 8) {
                        Image(systemName: "info.circle.fill")
                            .foregroundColor(ELColors.canvas)
                        Text(msg)
                            .font(.el(13.5, weight: .semibold))
                            .foregroundColor(.white)
                            .multilineTextAlignment(.center)
                    }
                    .padding(.horizontal, 18)
                    .padding(.vertical, 11)
                    .background(ELColors.graphite950)
                    .clipShape(Capsule())
                    .shadow(color: ELColors.graphite950.opacity(0.28), radius: 12, y: 4)
                    .padding(.horizontal, 20)
                    .padding(.top, 10)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .zIndex(999)
                }
            }
            .preferredColorScheme(.light)
            .background(GlobalKeyboardDismissInstaller())
        }
    }
}

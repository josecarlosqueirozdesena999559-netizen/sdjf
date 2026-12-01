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
                    case .registerEmail:
                        RegisterEmailStepView()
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
                    case .communityCode:
                        CommunityCodeView()
                    case .welcomeSplash:
                        WelcomeSplashView()
                    case .main:
                        MainTabContainerView()
                    }
                }
                .environmentObject(store)

                if let msg = store.toastMessage {
                    HStack(spacing: 8) {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundColor(ELColors.canvas)
                        Text(msg)
                            .font(.el(13, weight: .medium))
                            .foregroundColor(.white)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(ELColors.graphite950)
                    .clipShape(Capsule())
                    .shadow(color: ELColors.graphite950.opacity(0.25), radius: 10, y: 4)
                    .padding(.top, 56)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .zIndex(999)
                }
            }
            .preferredColorScheme(.light)
            .background(GlobalKeyboardDismissInstaller())
        }
    }
}

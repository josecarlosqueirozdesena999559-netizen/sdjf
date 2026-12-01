import SwiftUI

@main
struct GiroApp: App {
    @StateObject private var auth = AuthFlowViewModel()
    @StateObject private var permissions = PermissionsManager()

    var body: some Scene {
        WindowGroup {
            ZStack {
                GiroColors.background.ignoresSafeArea()

                Group {
                    switch auth.route {
                    case .welcome:
                        WelcomeView()
                    case .loginContact:
                        LoginContactStepView()
                    case .loginPassword:
                        LoginPasswordStepView()
                    case .registerRole:
                        RegisterRoleStepView()
                    case .registerStoreName:
                        RegisterStoreNameStepView()
                    case .registerName:
                        RegisterNameStepView()
                    case .registerDocument:
                        RegisterDocumentStepView()
                    case .registerStoreAddress:
                        RegisterStoreAddressStepView()
                    case .registerContact:
                        RegisterContactStepView()
                    case .registerPassword:
                        RegisterPasswordStepView()
                    case .permissionLocation(let isNewAccount):
                        LocationPermissionView(isNewAccount: isNewAccount)
                    case .permissionNotifications(let isNewAccount):
                        NotificationPermissionView(isNewAccount: isNewAccount)
                    case .storeHome:
                        StoreMainView()
                    case .driverHome:
                        DriverMainView()
                    }
                }
                .transition(stepTransition)
                .environmentObject(auth)
                .environmentObject(permissions)
            }
            .preferredColorScheme(.dark)
        }
    }

    private var stepTransition: AnyTransition {
        let insertionEdge: Edge = auth.isMovingForward ? .trailing : .leading
        let removalEdge: Edge = auth.isMovingForward ? .leading : .trailing
        return .asymmetric(
            insertion: .move(edge: insertionEdge).combined(with: .opacity),
            removal: .move(edge: removalEdge).combined(with: .opacity)
        )
    }
}

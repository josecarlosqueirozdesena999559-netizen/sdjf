import SwiftUI
import UIKit
import UserNotifications

extension Notification.Name {
    static let giroDriverGoOffline = Notification.Name("giroDriverGoOffline")
    static let giroOpenDriverMap = Notification.Name("giroOpenDriverMap")
}

final class GiroAppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        return true
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound, .list])
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let actionId = response.actionIdentifier
        DispatchQueue.main.async {
            if actionId == "GO_OFFLINE" {
                NotificationCenter.default.post(name: .giroDriverGoOffline, object: nil)
            } else {
                NotificationCenter.default.post(name: .giroOpenDriverMap, object: nil)
            }
            completionHandler()
        }
    }
}

@main
struct GiroApp: App {
    @UIApplicationDelegateAdaptor(GiroAppDelegate.self) private var appDelegate
    @StateObject private var auth = AuthFlowViewModel()
    @StateObject private var permissions = PermissionsManager()
    @StateObject private var voiceNavigator = VoiceNavigator()
    @State private var showSplash = true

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
                    case .registerBikeType:
                        RegisterBikeTypeStepView()
                    case .registerBikeColor:
                        RegisterBikeColorStepView()
                    case .registerBikePhoto:
                        RegisterBikePhotoStepView()
                    case .registerFacialPhoto:
                        RegisterFacialPhotoStepView()
                    case .registerStoreAddress:
                        RegisterStoreAddressStepView()
                    case .registerContact:
                        RegisterContactStepView()
                    case .registerPassword:
                        RegisterPasswordStepView()
                    case .analysisPending:
                        AnalysisPendingView()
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
                .environmentObject(voiceNavigator)

                if showSplash {
                    GiroSplashOverlay()
                        .transition(.opacity)
                        .zIndex(10)
                }
            }
            .preferredColorScheme(.dark)
            .onAppear {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.85) {
                    withAnimation(.easeOut(duration: 0.35)) {
                        showSplash = false
                    }
                }
            }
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

private struct GiroSplashOverlay: View {
    @State private var logoScale: CGFloat = 0.92
    @State private var logoOpacity: Double = 0.0

    var body: some View {
        ZStack {
            GiroColors.background.ignoresSafeArea()

            Image("giro_logo")
                .resizable()
                .scaledToFit()
                .frame(height: 36)
                .scaleEffect(logoScale)
                .opacity(logoOpacity)
        }
        .onAppear {
            withAnimation(.spring(response: 0.45, dampingFraction: 0.82)) {
                logoScale = 1.0
                logoOpacity = 1.0
            }
        }
    }
}

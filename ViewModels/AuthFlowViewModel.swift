import SwiftUI
import UIKit
import CoreLocation

@MainActor
final class AuthFlowViewModel: ObservableObject {
    @Published var route: GiroAuthRoute = .welcome
    @Published var isMovingForward: Bool = true
    @Published var errorMessage: String?

    // Login fields (1 input per screen)
    @Published var loginContact: String = ""
    @Published var loginPassword: String = ""

    // Register fields (1 input per screen)
    @Published var selectedRole: GiroAccountRole = .cyclist
    @Published var storeName: String = ""
    @Published var fullName: String = ""
    @Published var document: String = ""
    @Published var bikeType: String = ""
    @Published var bikeColor: String = ""
    @Published var bikePhoto: UIImage?
    @Published var facialPhoto: UIImage?
    @Published var storeAddress: String = ""
    @Published var registerContact: String = ""
    @Published var registerPassword: String = ""

    @Published var isSubmittingRegistration: Bool = false
    @Published var isCheckingStatus: Bool = false

    // Authenticated user summary for clean completion state
    @Published var authenticatedAccount: GiroLocalAccount?

    private let accountsKey = "giro_ios_accounts_v1"
    private let activeSessionKey = "giro_active_session_contact_v1"
    private let legacyResetKey = "giro_did_reset_users_v2"
    private let askedLocationKey = "giro_permission_location_asked_v1"
    private let askedNotificationKey = "giro_permission_notification_asked_v1"

    init() {
        let defaults = UserDefaults.standard
        [accountsKey, activeSessionKey, "giro_driver_avatar_jpeg_v1", "giro_driver_bike_photo_png_v1",
         "giro_driver_bike_model_v1", "giro_store_deliveries_v1", "giro_store_rider_scores_v1",
         "giro_cached_lat_v1", "giro_cached_lng_v1"].forEach(defaults.removeObject(forKey:))
        defaults.set(true, forKey: legacyResetKey)
    }

    private func resolvedPostAuthRoute(for account: GiroLocalAccount, isNewAccount: Bool) -> GiroAuthRoute {
        let locStatus = CLLocationManager().authorizationStatus
        let askedLocation = UserDefaults.standard.bool(forKey: askedLocationKey) || locStatus != .notDetermined
        if !askedLocation {
            return .permissionLocation(isNewAccount: isNewAccount)
        }
        let askedNotification = UserDefaults.standard.bool(forKey: askedNotificationKey)
        if !askedNotification {
            return .permissionNotifications(isNewAccount: isNewAccount)
        }
        return account.role == .store ? .storeHome : .driverHome
    }

    // MARK: - Navigation Helpers
    func go(to next: GiroAuthRoute, forward: Bool = true) {
        GiroKeyboard.dismiss()
        errorMessage = nil
        isMovingForward = forward
        withAnimation(.spring(response: 0.36, dampingFraction: 0.86)) {
            route = next
        }
    }

    func startLogin() {
        loginContact = ""
        loginPassword = ""
        go(to: .loginContact, forward: true)
    }

    func startRegister() {
        storeName = ""
        fullName = ""
        document = ""
        bikeType = ""
        bikeColor = ""
        bikePhoto = nil
        facialPhoto = nil
        storeAddress = ""
        registerContact = ""
        registerPassword = ""
        isSubmittingRegistration = false
        go(to: .registerRole, forward: true)
    }

    func chooseRole(_ role: GiroAccountRole) {
        selectedRole = role
        switch role {
        case .cyclist:
            go(to: .registerName, forward: true)
        case .store:
            go(to: .registerStoreName, forward: true)
        }
    }

    func chooseBikeType(_ type: GiroBikeType) {
        bikeType = type.rawValue
        go(to: .registerBikeColor, forward: true)
    }

    func chooseBikeColor(_ option: GiroBikeColorOption) {
        bikeColor = option.name
        go(to: .registerBikePhoto, forward: true)
    }

    func goBack() {
        switch route {
        case .welcome:
            break
        case .loginContact, .registerRole:
            go(to: .welcome, forward: false)
        case .loginPassword:
            go(to: .loginContact, forward: false)
        case .registerStoreName:
            go(to: .registerRole, forward: false)
        case .registerName:
            go(to: selectedRole == .store ? .registerStoreName : .registerRole, forward: false)
        case .registerDocument:
            go(to: .registerName, forward: false)
        case .registerBikeType:
            go(to: .registerDocument, forward: false)
        case .registerBikeColor:
            go(to: .registerBikeType, forward: false)
        case .registerBikePhoto:
            go(to: .registerBikeColor, forward: false)
        case .registerFacialPhoto:
            go(to: .registerBikePhoto, forward: false)
        case .registerStoreAddress:
            go(to: .registerDocument, forward: false)
        case .registerContact:
            go(to: selectedRole == .store ? .registerStoreAddress : .registerFacialPhoto, forward: false)
        case .registerPassword:
            go(to: .registerContact, forward: false)
        case .analysisPending:
            logout()
        case .permissionLocation(let isNew):
            if isNew {
                go(to: selectedRole == .store ? .registerPassword : .analysisPending, forward: false)
            } else {
                go(to: .loginPassword, forward: false)
            }
        case .permissionNotifications(let isNew):
            go(to: .permissionLocation(isNewAccount: isNew), forward: false)
        case .storeHome, .driverHome:
            go(to: .welcome, forward: false)
        }
    }

    func enterAppHome() {
        let role = authenticatedAccount?.role ?? selectedRole
        if role == .cyclist, let acc = authenticatedAccount, acc.verificationStatus != .approved {
            go(to: .analysisPending, forward: false)
            return
        }
        go(to: role == .store ? .storeHome : .driverHome, forward: true)
    }

    func proceedAfterApproval() {
        guard let acc = authenticatedAccount, acc.verificationStatus == .approved else { return }
        selectedRole = acc.role
        go(to: resolvedPostAuthRoute(for: acc, isNewAccount: true), forward: true)
    }

    func logout() {
        GiroBackendService.shared.logout()
        UserDefaults.standard.removeObject(forKey: activeSessionKey)
        authenticatedAccount = nil
        go(to: .welcome, forward: false)
    }

    func updateCurrentName(_ newName: String) {
        guard let current = authenticatedAccount else { return }
        Task {
            guard let dto = await GiroBackendService.shared.updateProfile(name: newName, storeName: nil, storeAddress: nil, bikeModel: nil) else { errorMessage = "Profile could not be saved to server."; return }
            var updated = current
            updated.name = dto.full_name ?? newName
            persistUpdatedAccount(updated)
        }
    }

    func updateDriverProfile(name: String, bikeModel: String) {
        guard let current = authenticatedAccount else { return }
        Task {
            guard let dto = await GiroBackendService.shared.updateProfile(name: name, storeName: nil, storeAddress: nil, bikeModel: bikeModel) else { errorMessage = "Profile could not be saved to server."; return }
            var updated = current
            updated.name = dto.full_name ?? name
            updated.bikeType = bikeModel
            persistUpdatedAccount(updated)
        }
    }

    func updateStoreProfile(storeName: String, ownerName: String, address: String) {
        guard let current = authenticatedAccount else { return }
        Task {
            guard let dto = await GiroBackendService.shared.updateProfile(name: ownerName, storeName: storeName, storeAddress: address, bikeModel: nil) else { errorMessage = "Profile could not be saved to server."; return }
            var updated = current
            updated.name = dto.full_name ?? ownerName
            updated.storeName = dto.store_name ?? storeName
            updated.storeAddress = dto.store_address ?? address
            persistUpdatedAccount(updated)
        }
    }

    func updateCurrentPassword(current: String, next: String) -> String? {
        guard next.count >= 8 else { return "The new password must have at least 8 characters." }
        Task {
            if let error = await GiroBackendService.shared.changePassword(current: current, next: next) { errorMessage = error }
        }
        return nil
    }

    private func persistUpdatedAccount(_ updated: GiroLocalAccount) {
        authenticatedAccount = updated
    }

    func deleteCurrentAccount() {
        Task {
            guard await GiroBackendService.shared.deleteAccount() else { errorMessage = "Account could not be deleted from server."; return }
            logout()
        }
    }

    // MARK: - Step Validations
    func submitLoginContact() {
        let cleaned = loginContact.trimmingCharacters(in: .whitespacesAndNewlines)
        guard cleaned.count >= 4 else {
            errorMessage = "Informe seu e-mail ou telefone."
            return
        }
        loginContact = cleaned
        go(to: .loginPassword, forward: true)
    }

    func submitLoginPassword() {
        guard !loginPassword.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            errorMessage = "Digite sua senha para entrar."
            return
        }

        Task {
            if let dto = await GiroBackendService.shared.loginAccount(contact: loginContact, password: loginPassword) {
                let role: GiroAccountRole = dto.role == "store" ? .store : .cyclist
                let status = GiroVerificationStatus(rawValue: dto.verification_status ?? "aprovado") ?? .approved
                let account = GiroLocalAccount(
                    id: UUID(),
                    role: role,
                    name: dto.full_name ?? "Ciclista GIRO",
                    storeName: dto.store_name,
                    document: dto.cpf ?? "",
                    storeAddress: dto.store_address,
                    contact: dto.contact ?? dto.email ?? loginContact,
                    password: "",
                    createdAt: Date(),
                    bikeType: dto.bike_type,
                    bikeColor: dto.bike_color,
                    verificationStatus: status,
                    rejectionReason: dto.rejection_reason,
                    blockedUntil: parseISODate(dto.blocked_until),
                    backendUserId: dto.id,
                    rating: dto.rating
                )
                loginPassword = ""
                persistUpdatedAccount(account)
                if role == .cyclist && status != .approved {
                    go(to: .analysisPending, forward: true)
                } else {
                    go(to: resolvedPostAuthRoute(for: account, isNewAccount: false), forward: true)
                }
            } else {
                errorMessage = "E-mail/telefone ou senha incorretos."
            }
        }
    }

    func submitStoreName() {
        let cleaned = storeName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard cleaned.count >= 2 else {
            errorMessage = "Informe o nome da sua loja ou comércio."
            return
        }
        storeName = cleaned
        go(to: .registerName, forward: true)
    }

    func submitName() {
        let cleaned = fullName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard cleaned.count >= 3 else {
            errorMessage = "Digite seu nome completo."
            return
        }
        fullName = cleaned
        go(to: .registerDocument, forward: true)
    }

    func formatDocumentInput(_ raw: String) {
        let digits = raw.filter(\.isNumber)
        let maxLen = selectedRole == .store ? 14 : 11
        let limited = String(digits.prefix(maxLen))

        if limited.count <= 11 {
            var formatted = ""
            for (index, ch) in limited.enumerated() {
                if index == 3 || index == 6 { formatted.append(".") }
                if index == 9 { formatted.append("-") }
                formatted.append(ch)
            }
            document = formatted
        } else {
            var formatted = ""
            for (index, ch) in limited.enumerated() {
                if index == 2 || index == 5 { formatted.append(".") }
                if index == 8 { formatted.append("/") }
                if index == 12 { formatted.append("-") }
                formatted.append(ch)
            }
            document = formatted
        }
    }

    func submitDocument() {
        let digits = document.filter(\.isNumber)
        Task {
            let role = selectedRole == .cyclist ? "driver" : "store"
            if let serverErr = await GiroBackendService.shared.validateField(type: "document", value: digits, role: role) {
                errorMessage = serverErr
                return
            }
            go(to: selectedRole == .store ? .registerStoreAddress : .registerBikeType, forward: true)
        }
    }

    func submitBikeColor() {
        let cleaned = bikeColor.trimmingCharacters(in: .whitespacesAndNewlines)
        guard cleaned.count >= 2 else {
            errorMessage = "Informe a cor principal da sua bicicleta."
            return
        }
        bikeColor = cleaned
        go(to: .registerBikePhoto, forward: true)
    }

    func submitBikePhoto() {
        guard bikePhoto != nil else {
            errorMessage = "Tire uma foto da sua bicicleta pela câmera para continuar."
            return
        }
        go(to: .registerFacialPhoto, forward: true)
    }

    func submitFacialPhoto() {
        guard facialPhoto != nil else {
            errorMessage = "Capture a foto do seu rosto pela câmera para continuar."
            return
        }
        go(to: .registerContact, forward: true)
    }

    func submitStoreAddress() {
        let cleaned = storeAddress.trimmingCharacters(in: .whitespacesAndNewlines)
        guard cleaned.count >= 5 else {
            errorMessage = "Informe o endereço completo da loja."
            return
        }
        storeAddress = cleaned
        go(to: .registerContact, forward: true)
    }

    func submitRegisterContact() {
        let cleaned = registerContact.trimmingCharacters(in: .whitespacesAndNewlines)
        let isEmail = Self.isValidEmail(cleaned)
        let phoneDigits = cleaned.filter(\.isNumber)
        let isPhone = phoneDigits.count >= 10 && phoneDigits.count <= 13 && !cleaned.contains("@")

        guard isEmail || isPhone else {
            errorMessage = "Informe um e-mail válido ou telefone com DDD."
            return
        }

        registerContact = cleaned
        let roleValue = selectedRole == .cyclist ? "driver" : "store"
        Task {
            if let serverErr = await GiroBackendService.shared.validateField(type: isEmail ? "email" : "contact", value: cleaned, role: roleValue) {
                errorMessage = serverErr
                return
            }
            go(to: .registerPassword, forward: true)
        }
    }

    // MARK: - Strict Brazilian CPF, CNPJ & Email Validators
    static func isValidEmail(_ value: String) -> Bool {
        let pattern = #"^[A-Z0-9a-z._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,64}$"#
        return value.range(of: pattern, options: .regularExpression) != nil
    }


    func submitRegisterPassword() {
        guard !isSubmittingRegistration else { return }
        guard registerPassword.count >= 8 else {
            errorMessage = "A senha precisa ter pelo menos 8 caracteres."
            return
        }

        if selectedRole == .cyclist {
            guard !bikeType.isEmpty, !bikeColor.isEmpty,
                  let bikeData = bikePhoto?.pngData() ?? bikePhoto?.jpegData(compressionQuality: 0.78),
                  let faceData = facialPhoto?.jpegData(compressionQuality: 0.72) else {
                errorMessage = "Complete os dados da bicicleta e o reconhecimento facial antes de enviar."
                return
            }

            isSubmittingRegistration = true
            let draft = GiroLocalAccount(
                id: UUID(),
                role: .cyclist,
                name: fullName,
                storeName: nil,
                document: document,
                storeAddress: nil,
                contact: registerContact,
                password: registerPassword,
                createdAt: Date(),
                bikeType: bikeType,
                bikeColor: bikeColor,
                bikePhotoData: bikeData,
                facialPhotoData: faceData,
                verificationStatus: .pendingAnalysis
            )

            Task {
                let result = await GiroBackendService.shared.registerAccount(draft)
                isSubmittingRegistration = false

                var finalAccount = draft
                switch result {
                case .rejectedByServer(let serverError):
                    errorMessage = serverError
                    return
                case .synced(let dto):
                    finalAccount.backendUserId = dto.id
                    finalAccount.rating = dto.rating
                    if let rawStatus = dto.verification_status,
                       let parsed = GiroVerificationStatus(rawValue: rawStatus) {
                        finalAccount.verificationStatus = parsed
                    }
                case .offlineOrUnconfigured:
                    errorMessage = "Sem conex?o com o servidor. Cadastro n?o realizado."
                    return
                }

                finalAccount.password = ""
                finalAccount.bikePhotoData = nil
                finalAccount.facialPhotoData = nil
                registerPassword = ""
                persistUpdatedAccount(finalAccount)
                go(to: .analysisPending, forward: true)
            }
            return
        }

        let newAccount = GiroLocalAccount(
            id: UUID(),
            role: .store,
            name: fullName,
            storeName: storeName,
            document: document,
            storeAddress: storeAddress,
            contact: registerContact,
            password: registerPassword,
            createdAt: Date(),
            verificationStatus: .approved
        )

        isSubmittingRegistration = true
        Task {
            let result = await GiroBackendService.shared.registerAccount(newAccount)
            isSubmittingRegistration = false
            var finalAccount = newAccount
            if case .rejectedByServer(let serverError) = result {
                errorMessage = serverError
                return
            } else if case .synced(let dto) = result {
                finalAccount.backendUserId = dto.id
            }
            if case .offlineOrUnconfigured = result { errorMessage = "Sem conex?o com o servidor. Cadastro n?o realizado."; return }
            finalAccount.password = ""
            registerPassword = ""
            persistUpdatedAccount(finalAccount)
            go(to: resolvedPostAuthRoute(for: finalAccount, isNewAccount: true), forward: true)
        }
    }

    func refreshVerificationStatus() async {
        guard var acc = authenticatedAccount else { return }
        isCheckingStatus = true
        defer { isCheckingStatus = false }

        if let dto = await GiroBackendService.shared.fetchVerificationStatus(userId: acc.backendUserId, contact: acc.contact) {
            acc.backendUserId = dto.id
            if let rawStatus = dto.verification_status,
               let parsed = GiroVerificationStatus(rawValue: rawStatus) {
                acc.verificationStatus = parsed
            }
            acc.rejectionReason = dto.rejection_reason
            acc.blockedUntil = parseISODate(dto.blocked_until)
            persistUpdatedAccount(acc)
        } else if acc.backendUserId == nil,
                  case .synced(let dto) = await GiroBackendService.shared.registerAccount(acc) {
            acc.backendUserId = dto.id
            if let rawStatus = dto.verification_status,
               let parsed = GiroVerificationStatus(rawValue: rawStatus) {
                acc.verificationStatus = parsed
            }
            acc.rejectionReason = dto.rejection_reason
            acc.blockedUntil = parseISODate(dto.blocked_until)
            persistUpdatedAccount(acc)
        }
    }

    // MARK: - Progress Indicator
    var registerStepProgress: Double? {
        switch route {
        case .registerRole:
            return selectedRole == .store ? 0.14 : 0.11
        case .registerStoreName:
            return 0.28
        case .registerName:
            return selectedRole == .store ? 0.42 : 0.22
        case .registerDocument:
            return selectedRole == .store ? 0.56 : 0.33
        case .registerBikeType:
            return 0.44
        case .registerBikeColor:
            return 0.55
        case .registerBikePhoto:
            return 0.66
        case .registerFacialPhoto:
            return 0.77
        case .registerStoreAddress:
            return 0.70
        case .registerContact:
            return selectedRole == .store ? 0.84 : 0.88
        case .registerPassword:
            return 1.0
        case .loginContact:
            return 0.5
        case .loginPassword:
            return 1.0
        default:
            return nil
        }
    }

    private func parseISODate(_ raw: String?) -> Date? {
        guard let raw, !raw.isEmpty else { return nil }
        let fmt = ISO8601DateFormatter()
        fmt.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let d = fmt.date(from: raw) { return d }
        fmt.formatOptions = [.withInternetDateTime]
        return fmt.date(from: raw)
    }

    // MARK: - Local Persistence
    private func loadAccounts() -> [GiroLocalAccount] { [] }

    private func saveAccounts(_ accounts: [GiroLocalAccount]) { UserDefaults.standard.removeObject(forKey: accountsKey) }
}

import SwiftUI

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
    @Published var storeAddress: String = ""
    @Published var registerContact: String = ""
    @Published var registerPassword: String = ""

    // Authenticated user summary for clean completion state
    @Published var authenticatedAccount: GiroLocalAccount?

    private let accountsKey = "giro_ios_accounts_v1"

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
        storeAddress = ""
        registerContact = ""
        registerPassword = ""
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
        case .registerStoreAddress:
            go(to: .registerDocument, forward: false)
        case .registerContact:
            go(to: selectedRole == .store ? .registerStoreAddress : .registerDocument, forward: false)
        case .registerPassword:
            go(to: .registerContact, forward: false)
        case .permissionLocation(let isNew):
            go(to: isNew ? .registerPassword : .loginPassword, forward: false)
        case .permissionNotifications(let isNew):
            go(to: .permissionLocation(isNewAccount: isNew), forward: false)
        case .storeHome, .driverHome:
            go(to: .welcome, forward: false)
        }
    }

    func enterAppHome() {
        let role = authenticatedAccount?.role ?? selectedRole
        go(to: role == .store ? .storeHome : .driverHome, forward: true)
    }

    func logout() {
        authenticatedAccount = nil
        go(to: .welcome, forward: false)
    }

    func updateCurrentName(_ newName: String) {
        guard let acc = authenticatedAccount else { return }
        let updated = GiroLocalAccount(
            id: acc.id,
            role: acc.role,
            name: newName,
            storeName: acc.storeName,
            document: acc.document,
            storeAddress: acc.storeAddress,
            contact: acc.contact,
            password: acc.password,
            createdAt: acc.createdAt
        )
        authenticatedAccount = updated
        var accounts = loadAccounts()
        if let idx = accounts.firstIndex(where: { $0.contact.lowercased() == acc.contact.lowercased() }) {
            accounts[idx] = updated
            saveAccounts(accounts)
        }
    }

    func updateStoreProfile(storeName: String, ownerName: String, address: String) {
        guard let acc = authenticatedAccount else { return }
        let updated = GiroLocalAccount(
            id: acc.id,
            role: acc.role,
            name: ownerName.isEmpty ? acc.name : ownerName,
            storeName: storeName.isEmpty ? acc.storeName : storeName,
            document: acc.document,
            storeAddress: address.isEmpty ? acc.storeAddress : address,
            contact: acc.contact,
            password: acc.password,
            createdAt: acc.createdAt
        )
        authenticatedAccount = updated
        var accounts = loadAccounts()
        if let idx = accounts.firstIndex(where: { $0.contact.lowercased() == acc.contact.lowercased() }) {
            accounts[idx] = updated
            saveAccounts(accounts)
        }
    }

    func updateCurrentPassword(current: String, next: String) -> String? {
        guard let acc = authenticatedAccount else { return "Sessão inválida." }
        guard current == acc.password else { return "A senha atual está incorreta." }
        guard next.count >= 8 else { return "A nova senha precisa ter pelo menos 8 caracteres." }

        let updated = GiroLocalAccount(
            id: acc.id,
            role: acc.role,
            name: acc.name,
            storeName: acc.storeName,
            document: acc.document,
            storeAddress: acc.storeAddress,
            contact: acc.contact,
            password: next,
            createdAt: acc.createdAt
        )
        authenticatedAccount = updated
        var accounts = loadAccounts()
        if let idx = accounts.firstIndex(where: { $0.contact.lowercased() == acc.contact.lowercased() }) {
            accounts[idx] = updated
        } else {
            accounts.insert(updated, at: 0)
        }
        saveAccounts(accounts)
        return nil
    }

    func deleteCurrentAccount() {
        if let acc = authenticatedAccount {
            var accounts = loadAccounts()
            accounts.removeAll { $0.contact.lowercased() == acc.contact.lowercased() }
            saveAccounts(accounts)
        }
        authenticatedAccount = nil
        go(to: .welcome, forward: false)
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

        let normalized = loginContact.lowercased()
        let saved = loadAccounts()
        if let match = saved.first(where: { $0.contact.lowercased() == normalized && $0.password == loginPassword }) {
            authenticatedAccount = match
            go(to: .permissionLocation(isNewAccount: false), forward: true)
            return
        }

        // Allow demo login if matching default test credentials
        if (normalized == "ciclista@giro.app" && loginPassword == "ciclista123") ||
            (normalized == "loja@giro.app" && loginPassword == "loja123") {
            let isStore = normalized == "loja@giro.app"
            authenticatedAccount = GiroLocalAccount(
                id: UUID(),
                role: isStore ? .store : .cyclist,
                name: isStore ? "Responsável da Loja" : "Mateus Silva",
                storeName: isStore ? "Minha Loja" : nil,
                document: "000.000.000-00",
                storeAddress: isStore ? "Rua Central, 100" : nil,
                contact: normalized,
                password: loginPassword,
                createdAt: Date()
            )
            go(to: .permissionLocation(isNewAccount: false), forward: true)
            return
        }

        errorMessage = "E-mail/telefone ou senha incorretos."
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
        if selectedRole == .cyclist {
            guard digits.count == 11 else {
                errorMessage = "Informe um CPF válido com 11 números."
                return
            }
            go(to: .registerContact, forward: true)
        } else {
            guard digits.count == 11 || digits.count == 14 else {
                errorMessage = "Informe um CPF (11) ou CNPJ (14) válido."
                return
            }
            go(to: .registerStoreAddress, forward: true)
        }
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
        guard cleaned.count >= 5 else {
            errorMessage = "Informe um telefone ou e-mail válido."
            return
        }
        registerContact = cleaned
        go(to: .registerPassword, forward: true)
    }

    func submitRegisterPassword() {
        guard registerPassword.count >= 8 else {
            errorMessage = "A senha precisa ter pelo menos 8 caracteres."
            return
        }

        let newAccount = GiroLocalAccount(
            id: UUID(),
            role: selectedRole,
            name: fullName,
            storeName: selectedRole == .store ? storeName : nil,
            document: document,
            storeAddress: selectedRole == .store ? storeAddress : nil,
            contact: registerContact,
            password: registerPassword,
            createdAt: Date()
        )

        var accounts = loadAccounts()
        accounts.removeAll { $0.contact.lowercased() == newAccount.contact.lowercased() }
        accounts.insert(newAccount, at: 0)
        saveAccounts(accounts)

        authenticatedAccount = newAccount
        go(to: .permissionLocation(isNewAccount: true), forward: true)
    }

    // MARK: - Progress Indicator
    var registerStepProgress: Double? {
        switch route {
        case .registerRole:
            return 0.14
        case .registerStoreName:
            return 0.28
        case .registerName:
            return selectedRole == .store ? 0.42 : 0.34
        case .registerDocument:
            return selectedRole == .store ? 0.56 : 0.54
        case .registerStoreAddress:
            return 0.70
        case .registerContact:
            return selectedRole == .store ? 0.84 : 0.76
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

    // MARK: - Local Persistence
    private func loadAccounts() -> [GiroLocalAccount] {
        guard let data = UserDefaults.standard.data(forKey: accountsKey),
              let decoded = try? JSONDecoder().decode([GiroLocalAccount].self, from: data) else {
            return []
        }
        return decoded
    }

    private func saveAccounts(_ accounts: [GiroLocalAccount]) {
        if let encoded = try? JSONEncoder().encode(accounts) {
            UserDefaults.standard.set(encoded, forKey: accountsKey)
        }
    }
}

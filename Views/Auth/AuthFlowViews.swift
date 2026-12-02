import SwiftUI

// MARK: - Login Step 1: E-mail ou Telefone
struct LoginContactStepView: View {
    @EnvironmentObject private var auth: AuthFlowViewModel

    var body: some View {
        AuthStepScaffold(
            progress: auth.registerStepProgress,
            title: "Entrar na sua conta",
            subtitle: "Informe seu e-mail ou telefone cadastrado.",
            errorMessage: auth.errorMessage,
            primaryTitle: "Continuar",
            onBack: { auth.goBack() },
            onPrimary: { auth.submitLoginContact() }
        ) {
            GiroSingleTextField(
                placeholder: "E-mail ou telefone",
                text: $auth.loginContact,
                keyboard: .emailAddress,
                contentType: .username,
                autocapitalization: .never,
                onSubmit: { auth.submitLoginContact() }
            )
        }
    }
}

// MARK: - Login Step 2: Senha
struct LoginPasswordStepView: View {
    @EnvironmentObject private var auth: AuthFlowViewModel

    var body: some View {
        AuthStepScaffold(
            progress: auth.registerStepProgress,
            title: "Digite sua senha",
            subtitle: "Entrando como \(auth.loginContact)",
            errorMessage: auth.errorMessage,
            primaryTitle: "Entrar",
            primaryIcon: "arrow.right",
            onBack: { auth.goBack() },
            onPrimary: { auth.submitLoginPassword() }
        ) {
            GiroSingleSecureField(
                placeholder: "Sua senha",
                text: $auth.loginPassword,
                submitLabel: .done,
                onSubmit: { auth.submitLoginPassword() }
            )
        }
    }
}

// MARK: - Register Step 1: Escolher Perfil (Ciclista ou Loja)
struct RegisterRoleStepView: View {
    @EnvironmentObject private var auth: AuthFlowViewModel

    var body: some View {
        AuthStepScaffold(
            progress: auth.registerStepProgress,
            title: "Como você vai usar o GIRO?",
            subtitle: "Escolha o tipo de conta para continuar.",
            errorMessage: auth.errorMessage,
            primaryTitle: nil,
            onBack: { auth.goBack() }
        ) {
            VStack(spacing: 0) {
                ForEach(GiroAccountRole.allCases) { role in
                    Button {
                        auth.chooseRole(role)
                    } label: {
                        HStack(spacing: 16) {
                            Image(role.assetIconName)
                                .resizable()
                                .scaledToFit()
                                .frame(width: 54, height: 54)

                            VStack(alignment: .leading, spacing: 3) {
                                Text(role.title)
                                    .font(.giro(16, weight: .bold))
                                    .foregroundStyle(GiroColors.textPrimary)

                                Text(role.subtitle)
                                    .font(.giro(13.5, weight: .regular))
                                    .foregroundStyle(GiroColors.textSecondary)
                                    .multilineTextAlignment(.leading)
                            }

                            Spacer()

                            Image(systemName: "chevron.right")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(GiroColors.textSecondary)
                        }
                        .padding(.vertical, 18)
                        .overlay(alignment: .bottom) {
                            Rectangle()
                                .fill(GiroColors.hairline)
                                .frame(height: 1)
                        }
                    }
                    .buttonStyle(GiroScaleButtonStyle())
                }
            }
        }
    }
}

// MARK: - Register Step (Loja): Nome da Loja
struct RegisterStoreNameStepView: View {
    @EnvironmentObject private var auth: AuthFlowViewModel

    var body: some View {
        AuthStepScaffold(
            progress: auth.registerStepProgress,
            title: "Qual o nome da sua loja?",
            subtitle: "Como seu comércio aparece para os ciclistas.",
            errorMessage: auth.errorMessage,
            primaryTitle: "Continuar",
            onBack: { auth.goBack() },
            onPrimary: { auth.submitStoreName() }
        ) {
            GiroSingleTextField(
                placeholder: "Ex.: Padaria Central",
                text: $auth.storeName,
                contentType: .organizationName,
                autocapitalization: .words,
                onSubmit: { auth.submitStoreName() }
            )
        }
    }
}

// MARK: - Register Step: Nome Completo / Responsável
struct RegisterNameStepView: View {
    @EnvironmentObject private var auth: AuthFlowViewModel

    var body: some View {
        AuthStepScaffold(
            progress: auth.registerStepProgress,
            title: auth.selectedRole == .store ? "Quem é o responsável?" : "Qual é o seu nome?",
            subtitle: "Informe seu nome completo.",
            errorMessage: auth.errorMessage,
            primaryTitle: "Continuar",
            onBack: { auth.goBack() },
            onPrimary: { auth.submitName() }
        ) {
            GiroSingleTextField(
                placeholder: "Nome completo",
                text: $auth.fullName,
                contentType: .name,
                autocapitalization: .words,
                onSubmit: { auth.submitName() }
            )
        }
    }
}

// MARK: - Register Step: CPF / CNPJ
struct RegisterDocumentStepView: View {
    @EnvironmentObject private var auth: AuthFlowViewModel

    var body: some View {
        AuthStepScaffold(
            progress: auth.registerStepProgress,
            title: auth.selectedRole == .store ? "CPF ou CNPJ" : "Qual é o seu CPF?",
            subtitle: "Usado apenas para validação segura do cadastro.",
            errorMessage: auth.errorMessage,
            primaryTitle: "Continuar",
            onBack: { auth.goBack() },
            onPrimary: { auth.submitDocument() }
        ) {
            GiroSingleTextField(
                placeholder: auth.selectedRole == .store ? "000.000.000-00" : "000.000.000-00",
                text: Binding(
                    get: { auth.document },
                    set: { auth.formatDocumentInput($0) }
                ),
                keyboard: .numberPad,
                autocapitalization: .never,
                onSubmit: { auth.submitDocument() }
            )
        }
    }
}

// MARK: - Register Step (Ciclista): Tipo da Bicicleta
struct RegisterBikeTypeStepView: View {
    @EnvironmentObject private var auth: AuthFlowViewModel

    var body: some View {
        AuthStepScaffold(
            progress: auth.registerStepProgress,
            title: "Qual o tipo da sua bike?",
            subtitle: "Escolha o modelo que você usa nas entregas.",
            errorMessage: auth.errorMessage,
            primaryTitle: nil,
            onBack: { auth.goBack() }
        ) {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 0) {
                    ForEach(GiroBikeType.allCases) { type in
                        let isSelected = auth.bikeType == type.rawValue
                        Button {
                            auth.chooseBikeType(type)
                        } label: {
                            HStack(spacing: 16) {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(type.rawValue)
                                        .font(.giro(16, weight: .bold))
                                        .foregroundStyle(isSelected ? GiroColors.accent : GiroColors.textPrimary)

                                    Text(type.subtitle)
                                        .font(.giro(13.5, weight: .regular))
                                        .foregroundStyle(GiroColors.textSecondary)
                                        .multilineTextAlignment(.leading)
                                }

                                Spacer()

                                Image(systemName: isSelected ? "checkmark" : "chevron.right")
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundStyle(isSelected ? GiroColors.accent : GiroColors.textSecondary)
                            }
                            .padding(.vertical, 16)
                            .overlay(alignment: .bottom) {
                                Rectangle()
                                    .fill(GiroColors.hairline)
                                    .frame(height: 1)
                            }
                        }
                        .buttonStyle(GiroScaleButtonStyle())
                    }
                }
            }
        }
    }
}

// MARK: - Register Step (Ciclista): Cor da Bicicleta (Seleção direta)
struct RegisterBikeColorStepView: View {
    @EnvironmentObject private var auth: AuthFlowViewModel

    private let columns = [
        GridItem(.flexible(), spacing: 10),
        GridItem(.flexible(), spacing: 10)
    ]

    var body: some View {
        AuthStepScaffold(
            progress: auth.registerStepProgress,
            title: "Qual a cor da bicicleta?",
            subtitle: "Selecione a cor principal para identificação.",
            errorMessage: auth.errorMessage,
            primaryTitle: nil,
            onBack: { auth.goBack() }
        ) {
            ScrollView(showsIndicators: false) {
                LazyVGrid(columns: columns, alignment: .leading, spacing: 10) {
                    ForEach(GiroBikeColorOption.presets) { preset in
                        let isSelected = auth.bikeColor.trimmingCharacters(in: .whitespacesAndNewlines)
                            .caseInsensitiveCompare(preset.name) == .orderedSame
                        Button {
                            auth.chooseBikeColor(preset)
                        } label: {
                            HStack(spacing: 10) {
                                Circle()
                                    .fill(Color(hex: preset.hex))
                                    .frame(width: 16, height: 16)
                                    .overlay(
                                        Circle()
                                            .stroke(Color.white.opacity(0.28), lineWidth: 1)
                                    )

                                Text(preset.name)
                                    .font(.giro(14.5, weight: .bold))
                                    .foregroundStyle(isSelected ? GiroColors.accent : GiroColors.textPrimary)

                                Spacer(minLength: 4)

                                if isSelected {
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 12, weight: .bold))
                                        .foregroundStyle(GiroColors.accent)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 14)
                            .background(GiroColors.surface)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .stroke(isSelected ? GiroColors.accent : GiroColors.hairline, lineWidth: isSelected ? 1.5 : 1)
                            )
                        }
                        .buttonStyle(GiroScaleButtonStyle())
                    }
                }
            }
        }
    }
}

// MARK: - Register Step (Ciclista): Foto da Bicicleta (Câmera)
struct RegisterBikePhotoStepView: View {
    @EnvironmentObject private var auth: AuthFlowViewModel

    var body: some View {
        AuthStepScaffold(
            progress: auth.registerStepProgress,
            title: "Foto da sua bicicleta",
            subtitle: "Use a câmera agora para mostrar sua bike inteira.",
            errorMessage: auth.errorMessage,
            primaryTitle: "Continuar",
            onBack: { auth.goBack() },
            onPrimary: { auth.submitBikePhoto() }
        ) {
            GiroBikeCameraStage(capturedImage: $auth.bikePhoto)
        }
    }
}

// MARK: - Register Step (Ciclista): Reconhecimento Facial (Estilo Banco)
struct RegisterFacialPhotoStepView: View {
    @EnvironmentObject private var auth: AuthFlowViewModel

    var body: some View {
        AuthStepScaffold(
            progress: auth.registerStepProgress,
            title: "Reconhecimento facial",
            subtitle: "Centralize seu rosto no oval em um local iluminado.",
            errorMessage: auth.errorMessage,
            primaryTitle: "Continuar",
            onBack: { auth.goBack() },
            onPrimary: { auth.submitFacialPhoto() }
        ) {
            GiroFacialCaptureStage(capturedImage: $auth.facialPhoto)
        }
    }
}

// MARK: - Register Step (Loja): Endereço da Loja (Puxa automaticamente pelo GPS)
struct RegisterStoreAddressStepView: View {
    @EnvironmentObject private var auth: AuthFlowViewModel
    @EnvironmentObject private var permissions: PermissionsManager
    @State private var isLocating = false

    var body: some View {
        AuthStepScaffold(
            progress: auth.registerStepProgress,
            title: "Onde fica a loja?",
            subtitle: isLocating ? "Buscando sua localização atual..." : "Endereço de retirada para os ciclistas.",
            errorMessage: auth.errorMessage,
            primaryTitle: "Continuar",
            onBack: { auth.goBack() },
            onPrimary: { auth.submitStoreAddress() }
        ) {
            VStack(alignment: .leading, spacing: 12) {
                GiroSingleTextField(
                    placeholder: "Rua, número e bairro",
                    text: $auth.storeAddress,
                    contentType: .fullStreetAddress,
                    autocapitalization: .words,
                    onSubmit: { auth.submitStoreAddress() }
                )

                Button {
                    autoFillLocation()
                } label: {
                    HStack(spacing: 6) {
                        if isLocating {
                            ProgressView()
                                .scaleEffect(0.8)
                                .tint(GiroColors.accent)
                        } else {
                            Image(systemName: "location.fill")
                                .font(.system(size: 13, weight: .semibold))
                        }
                        Text(isLocating ? "Localizando loja..." : "Usar minha localização atual")
                            .font(.giro(13.5, weight: .semibold))
                    }
                    .foregroundStyle(GiroColors.accent)
                }
            }
        }
        .onAppear {
            if auth.storeAddress.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                autoFillLocation()
            }
        }
    }

    private func autoFillLocation() {
        isLocating = true
        permissions.fetchCurrentAddress { address in
            isLocating = false
            if let address, !address.isEmpty {
                auth.storeAddress = address
            }
        }
    }
}

// MARK: - Register Step: Telefone ou E-mail
struct RegisterContactStepView: View {
    @EnvironmentObject private var auth: AuthFlowViewModel

    var body: some View {
        AuthStepScaffold(
            progress: auth.registerStepProgress,
            title: "Seu e-mail ou telefone",
            subtitle: "Você vai usar este contato para entrar no app.",
            errorMessage: auth.errorMessage,
            primaryTitle: "Continuar",
            onBack: { auth.goBack() },
            onPrimary: { auth.submitRegisterContact() }
        ) {
            GiroSingleTextField(
                placeholder: "E-mail ou WhatsApp",
                text: $auth.registerContact,
                keyboard: .emailAddress,
                contentType: .emailAddress,
                autocapitalization: .never,
                onSubmit: { auth.submitRegisterContact() }
            )
        }
    }
}

// MARK: - Register Step: Senha
struct RegisterPasswordStepView: View {
    @EnvironmentObject private var auth: AuthFlowViewModel

    private var isCyclist: Bool { auth.selectedRole == .cyclist }

    var body: some View {
        AuthStepScaffold(
            progress: auth.registerStepProgress,
            title: "Crie uma senha",
            subtitle: "Use pelo menos 8 caracteres para proteger sua conta.",
            errorMessage: auth.errorMessage,
            primaryTitle: auth.isSubmittingRegistration
                ? "Enviando..."
                : (isCyclist ? "Enviar para análise" : "Criar conta"),
            primaryIcon: isCyclist ? "paperplane.fill" : "checkmark",
            isPrimaryDisabled: auth.isSubmittingRegistration,
            onBack: { auth.goBack() },
            onPrimary: { auth.submitRegisterPassword() }
        ) {
            GiroSingleSecureField(
                placeholder: "Mínimo 8 caracteres",
                text: $auth.registerPassword,
                submitLabel: .done,
                onSubmit: { auth.submitRegisterPassword() }
            )
        }
    }
}

// MARK: - Cyclist Verification Analysis Screen (Until Admin Approves)
struct AnalysisPendingView: View {
    @EnvironmentObject private var auth: AuthFlowViewModel

    private var account: GiroLocalAccount? { auth.authenticatedAccount }
    private var status: GiroVerificationStatus { account?.verificationStatus ?? .pendingAnalysis }

    private var bikeSummaryText: String {
        let type = account?.bikeType ?? "Bicicleta"
        let color = account?.bikeColor ?? ""
        return color.isEmpty ? type : "\(type) · \(color)"
    }

    private var blockedDateText: String {
        guard let until = account?.blockedUntil else { return "90 dias" }
        let fmt = DateFormatter()
        fmt.locale = Locale(identifier: "pt_BR")
        fmt.dateStyle = .short
        return fmt.string(from: until)
    }

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {
                // Clean Top Bar: GIRO Logo + Status Pill
                HStack {
                    Image("giro_logo")
                        .resizable()
                        .scaledToFit()
                        .frame(height: 22)

                    Spacer(minLength: 8)

                    HStack(spacing: 6) {
                        Circle()
                            .fill(statusColor)
                            .frame(width: 7, height: 7)
                        Text(status.label)
                            .font(.giro(12.5, weight: .bold))
                            .foregroundStyle(statusColor)
                            .lineLimit(1)
                    }
                    .padding(.horizontal, 11)
                    .padding(.vertical, 6)
                    .background(GiroColors.surface)
                    .clipShape(Capsule())
                    .overlay(Capsule().stroke(statusColor.opacity(0.45), lineWidth: 1))
                }
                .padding(.top, 10)
                .padding(.bottom, 26)

                // Hero Header
                VStack(alignment: .leading, spacing: 14) {
                    Image(status == .approved ? "illo_shield" : (status == .rejected ? "illo_shield" : "illo_camera"))
                        .resizable()
                        .scaledToFit()
                        .frame(width: 68, height: 68)

                    Text(heroTitle)
                        .font(.giro(28, weight: .heavy))
                        .tracking(-0.6)
                        .foregroundStyle(GiroColors.textPrimary)

                    Text(heroSubtitle)
                        .font(.giro(15, weight: .regular))
                        .foregroundStyle(GiroColors.textSecondary)
                        .lineSpacing(3)
                }
                .padding(.bottom, 26)

                // Clean Checklist Rows (Zero Boxes, Hairline Dividers)
                VStack(spacing: 0) {
                    checklistRow(
                        assetIcon: "illo_user",
                        title: "Dados e bicicleta",
                        subtitle: "\(account?.name ?? "Ciclista") · \(bikeSummaryText)"
                    )

                    checklistRow(
                        assetIcon: "illo_camera",
                        title: "Reconhecimento facial e foto da bike",
                        subtitle: "Imagens capturadas ao vivo pela câmera"
                    )

                    checklistRow(
                        assetIcon: "illo_shield",
                        title: thirdRowTitle,
                        subtitle: thirdRowSubtitle,
                        highlightColor: status == .approved ? GiroColors.accent : (status == .rejected ? GiroColors.danger : nil)
                    )
                }
                .padding(.bottom, 24)
            }
            .padding(.horizontal, 24)
        }
        .safeAreaInset(edge: .bottom) {
            // Bottom Actions
            VStack(spacing: 10) {
                if status == .approved {
                    GiroPrimaryButton(title: "Continuar para o app", systemImage: "arrow.right") {
                        auth.proceedAfterApproval()
                    }
                } else if status == .pendingAnalysis {
                    GiroPrimaryButton(
                        title: auth.isCheckingStatus ? "Verificando..." : "Atualizar status",
                        systemImage: "arrow.clockwise",
                        isDisabled: auth.isCheckingStatus
                    ) {
                        Task { await auth.refreshVerificationStatus() }
                    }
                } else {
                    GiroSecondaryButton(title: "Entrar com outra conta") {
                        auth.logout()
                    }
                }

                if status != .rejected {
                    Button {
                        auth.logout()
                    } label: {
                        Text("Entrar com outra conta")
                            .font(.giro(14.5, weight: .semibold))
                            .foregroundStyle(GiroColors.textSecondary)
                            .frame(maxWidth: .infinity)
                            .frame(height: 44)
                    }
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, 10)
            .padding(.bottom, 12)
            .background(GiroColors.background.opacity(0.96))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(GiroColors.background.ignoresSafeArea())
        .task {
            while !Task.isCancelled,
                  (auth.authenticatedAccount?.verificationStatus ?? .pendingAnalysis) == .pendingAnalysis {
                await auth.refreshVerificationStatus()
                try? await Task.sleep(nanoseconds: 12_000_000_000)
            }
        }
    }

    private var statusColor: Color {
        switch status {
        case .pendingAnalysis: return GiroColors.accent
        case .approved: return GiroColors.accent
        case .rejected: return GiroColors.danger
        }
    }

    private var heroTitle: String {
        switch status {
        case .pendingAnalysis: return "Cadastro em análise"
        case .approved: return "Cadastro aprovado!"
        case .rejected: return "Cadastro reprovado"
        }
    }

    private var heroSubtitle: String {
        switch status {
        case .pendingAnalysis:
            return "Recebemos seus documentos, dados da bicicleta e reconhecimento facial. O acesso às entregas será liberado após a aprovação do admin."
        case .approved:
            return "Seus documentos e reconhecimento facial foram verificados pelo admin. Agora você já pode ficar online e fazer entregas."
        case .rejected:
            let reason = account?.rejectionReason ?? "Documentos ou fotos não aprovados na verificação."
            return "Motivo: \(reason) O CPF informado ficará retido por 90 dias (até \(blockedDateText))."
        }
    }

    private var thirdRowTitle: String {
        switch status {
        case .pendingAnalysis: return "Aguardando aprovação do admin"
        case .approved: return "Documentos aprovados"
        case .rejected: return "CPF retido por 90 dias"
        }
    }

    private var thirdRowSubtitle: String {
        switch status {
        case .pendingAnalysis: return "Você poderá acessar o mapa assim que o admin liberar"
        case .approved: return "Conta liberada para entregas de bike"
        case .rejected: return "Novo cadastro liberado somente após \(blockedDateText)"
        }
    }

    private func checklistRow(
        assetIcon: String,
        title: String,
        subtitle: String,
        highlightColor: Color? = nil
    ) -> some View {
        HStack(spacing: 14) {
            Image(assetIcon)
                .resizable()
                .scaledToFit()
                .frame(width: 40, height: 40)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.giro(15.5, weight: .bold))
                    .foregroundStyle(highlightColor ?? GiroColors.textPrimary)

                Text(subtitle)
                    .font(.giro(13, weight: .regular))
                    .foregroundStyle(GiroColors.textSecondary)
                    .lineLimit(2)
            }

            Spacer()
        }
        .padding(.vertical, 15)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(GiroColors.hairline)
                .frame(height: 1)
        }
    }
}

// MARK: - Permission Step 1: Localização (Textos específicos para Ciclista vs Lojista)
struct LocationPermissionView: View {
    @EnvironmentObject private var auth: AuthFlowViewModel
    @EnvironmentObject private var permissions: PermissionsManager
    let isNewAccount: Bool

    private var isStore: Bool {
        (auth.authenticatedAccount?.role ?? auth.selectedRole) == .store
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            GiroBackButton {
                auth.goBack()
            }
            .padding(.top, 8)

            Spacer()

            VStack(alignment: .leading, spacing: 18) {
                Image("illo_pin")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 112, height: 112)

                Text(isStore ? "Localização da sua loja" : "Ative sua localização")
                    .font(.giro(28, weight: .heavy))
                    .tracking(-0.6)
                    .foregroundStyle(GiroColors.textPrimary)

                Text(
                    isStore
                        ? "Usamos a localização para posicionar seu comércio no mapa e chamar o ciclista mais próximo para retirar."
                        : "Usamos seu GPS para encontrar entregas perto de você e guiar sua rota nas ruas em tempo real."
                )
                .font(.giro(15, weight: .regular))
                .foregroundStyle(GiroColors.textSecondary)
                .lineSpacing(3)
            }

            Spacer()

            VStack(spacing: 12) {
                GiroPrimaryButton(title: "Permitir localização", systemImage: nil) {
                    permissions.requestLocationPermission {
                        auth.go(to: .permissionNotifications(isNewAccount: isNewAccount), forward: true)
                    }
                }

                Button {
                    auth.go(to: .permissionNotifications(isNewAccount: isNewAccount), forward: true)
                } label: {
                    Text("Agora não")
                        .font(.giro(15, weight: .semibold))
                        .foregroundStyle(GiroColors.textSecondary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                }
            }
            .padding(.bottom, 12)
        }
        .padding(.horizontal, 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(GiroColors.background.ignoresSafeArea())
    }
}

// MARK: - Permission Step 2: Notificações (Textos específicos para Ciclista vs Lojista)
struct NotificationPermissionView: View {
    @EnvironmentObject private var auth: AuthFlowViewModel
    @EnvironmentObject private var permissions: PermissionsManager
    let isNewAccount: Bool

    private var isStore: Bool {
        (auth.authenticatedAccount?.role ?? auth.selectedRole) == .store
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            GiroBackButton {
                auth.goBack()
            }
            .padding(.top, 8)

            Spacer()

            VStack(alignment: .leading, spacing: 18) {
                Image("illo_bell")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 112, height: 112)

                Text("Ative as notificações")
                    .font(.giro(28, weight: .heavy))
                    .tracking(-0.6)
                    .foregroundStyle(GiroColors.textPrimary)

                Text(
                    isStore
                        ? "Saiba na hora quando o ciclista aceitar a corrida, chegar na sua loja e concluir a entrega."
                        : "Receba alertas na hora quando uma loja chamar uma entrega próxima para você aceitar."
                )
                .font(.giro(15, weight: .regular))
                .foregroundStyle(GiroColors.textSecondary)
                .lineSpacing(3)
            }

            Spacer()

            VStack(spacing: 12) {
                GiroPrimaryButton(title: "Ativar notificações", systemImage: nil) {
                    permissions.requestNotificationPermission {
                        auth.enterAppHome()
                    }
                }

                Button {
                    auth.enterAppHome()
                } label: {
                    Text("Agora não")
                        .font(.giro(15, weight: .semibold))
                        .foregroundStyle(GiroColors.textSecondary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                }
            }
            .padding(.bottom, 12)
        }
        .padding(.horizontal, 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(GiroColors.background.ignoresSafeArea())
    }
}

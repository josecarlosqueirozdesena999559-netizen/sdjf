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
                            Image(systemName: role.systemImage)
                                .font(.system(size: 20, weight: .semibold))
                                .foregroundStyle(GiroColors.accent)
                                .frame(width: 44, height: 44)
                                .background(GiroColors.accentSoft)
                                .clipShape(Circle())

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

// MARK: - Register Step (Loja): Endereço da Loja
struct RegisterStoreAddressStepView: View {
    @EnvironmentObject private var auth: AuthFlowViewModel

    var body: some View {
        AuthStepScaffold(
            progress: auth.registerStepProgress,
            title: "Onde fica a loja?",
            subtitle: "Endereço de retirada para os ciclistas.",
            errorMessage: auth.errorMessage,
            primaryTitle: "Continuar",
            onBack: { auth.goBack() },
            onPrimary: { auth.submitStoreAddress() }
        ) {
            GiroSingleTextField(
                placeholder: "Rua, número e bairro",
                text: $auth.storeAddress,
                contentType: .fullStreetAddress,
                autocapitalization: .words,
                onSubmit: { auth.submitStoreAddress() }
            )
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

    var body: some View {
        AuthStepScaffold(
            progress: auth.registerStepProgress,
            title: "Crie uma senha",
            subtitle: "Use pelo menos 8 caracteres para proteger sua conta.",
            errorMessage: auth.errorMessage,
            primaryTitle: "Criar conta",
            primaryIcon: "checkmark",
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

// MARK: - Permission Step 1: Localização
struct LocationPermissionView: View {
    @EnvironmentObject private var auth: AuthFlowViewModel
    @EnvironmentObject private var permissions: PermissionsManager
    let isNewAccount: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            GiroBackButton {
                auth.goBack()
            }
            .padding(.top, 8)

            Spacer()

            VStack(alignment: .leading, spacing: 14) {
                Image(systemName: "location.fill")
                    .font(.system(size: 32, weight: .bold))
                    .foregroundStyle(GiroColors.accent)
                    .frame(width: 68, height: 68)
                    .background(GiroColors.accentSoft)
                    .clipShape(Circle())

                Text("Ative sua localização")
                    .font(.giro(28, weight: .heavy))
                    .tracking(-0.6)
                    .foregroundStyle(GiroColors.textPrimary)

                Text("Usamos o GPS para mostrar sua rua real no Mapbox e conectar lojas aos ciclistas mais próximos.")
                    .font(.giro(15, weight: .regular))
                    .foregroundStyle(GiroColors.textSecondary)
                    .lineSpacing(3)
            }

            Spacer()

            VStack(spacing: 12) {
                GiroPrimaryButton(title: "Permitir localização", systemImage: "location.fill") {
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

// MARK: - Permission Step 2: Notificações
struct NotificationPermissionView: View {
    @EnvironmentObject private var auth: AuthFlowViewModel
    @EnvironmentObject private var permissions: PermissionsManager
    let isNewAccount: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            GiroBackButton {
                auth.goBack()
            }
            .padding(.top, 8)

            Spacer()

            VStack(alignment: .leading, spacing: 14) {
                Image(systemName: "bell.badge.fill")
                    .font(.system(size: 32, weight: .bold))
                    .foregroundStyle(GiroColors.accent)
                    .frame(width: 68, height: 68)
                    .background(GiroColors.accentSoft)
                    .clipShape(Circle())

                Text("Ative as notificações")
                    .font(.giro(28, weight: .heavy))
                    .tracking(-0.6)
                    .foregroundStyle(GiroColors.textPrimary)

                Text("Receba alertas instantâneos de novas chamadas, chegada do ciclista e atualizações da entrega.")
                    .font(.giro(15, weight: .regular))
                    .foregroundStyle(GiroColors.textSecondary)
                    .lineSpacing(3)
            }

            Spacer()

            VStack(spacing: 12) {
                GiroPrimaryButton(title: "Ativar notificações", systemImage: "bell.fill") {
                    permissions.requestNotificationPermission {
                        auth.go(to: .authDone(isNewAccount: isNewAccount), forward: true)
                    }
                }

                Button {
                    auth.go(to: .authDone(isNewAccount: isNewAccount), forward: true)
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

// MARK: - Clean Auth Completion Screen
struct AuthDoneView: View {
    @EnvironmentObject private var auth: AuthFlowViewModel
    let isNewAccount: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            GiroBackButton {
                auth.go(to: .welcome, forward: false)
            }
            .padding(.top, 8)

            Spacer()

            VStack(alignment: .leading, spacing: 14) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 52))
                    .foregroundStyle(GiroColors.accent)

                Text(isNewAccount ? "Conta criada!" : "Tudo pronto!")
                    .font(.giro(30, weight: .heavy))
                    .tracking(-0.6)
                    .foregroundStyle(GiroColors.textPrimary)

                if let acc = auth.authenticatedAccount {
                    Text(
                        isNewAccount
                            ? "Bem-vindo ao GIRO, \(acc.storeName ?? acc.name). Seu cadastro como \(acc.role.title.lowercased()) foi salvo."
                            : "Você entrou como \(acc.storeName ?? acc.name) (\(acc.role.title))."
                    )
                    .font(.giro(15, weight: .regular))
                    .foregroundStyle(GiroColors.textSecondary)
                    .lineSpacing(3)
                }
            }

            Spacer()

            GiroPrimaryButton(title: "Voltar ao início", systemImage: nil) {
                auth.go(to: .welcome, forward: false)
            }
            .padding(.bottom, 14)
        }
        .padding(.horizontal, 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(GiroColors.background.ignoresSafeArea())
    }
}

import SwiftUI

// MARK: - Tela 1: Olá! Este é o app da EntregasLeve.
struct WelcomeLoginView: View {
    @EnvironmentObject var store: EntregasStore

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {
                DeliveryRouteHeroIllustration()
                    .frame(height: 185)
                    .frame(maxWidth: .infinity)
                    .clipped()

                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 10) {
                        EntregasLeveLogoMark(size: 32)
                        Text("EntregasLeve")
                            .font(.el(15, weight: .semibold))
                            .foregroundColor(ELColors.graphite900)
                    }
                    .padding(.top, 18)

                    Text("Olá! Este é o app da EntregasLeve.")
                        .font(.el(24, weight: .bold))
                        .foregroundColor(ELColors.ink)

                    // País + Telefone (fiel ao modelo)
                    HStack(spacing: 10) {
                        HStack(spacing: 6) {
                            Text("🇧🇷")
                                .font(.system(size: 20))
                            Image(systemName: "chevron.down")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(ELColors.ink)
                        }
                        .frame(width: 78, height: 50)
                        .background(ELColors.surfaceSoft)
                        .clipShape(RoundedRectangle(cornerRadius: 10))

                        HStack(spacing: 8) {
                            Text("+55")
                                .font(.el(15, weight: .medium))
                                .foregroundColor(ELColors.ink)

                            TextField("(11) 96123-4567", text: $store.phoneText)
                                .font(.el(15, weight: .regular))
                                .foregroundColor(ELColors.ink)
                                .keyboardType(.phonePad)

                            Image(systemName: "person.badge.key")
                                .font(.system(size: 17, weight: .regular))
                                .foregroundColor(ELColors.ink)
                        }
                        .padding(.horizontal, 14)
                        .frame(height: 50)
                        .background(ELColors.surfaceSoft)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                    }

                    // Botão Continuar (grafite SISTE-Claro)
                    Button {
                        withAnimation(.easeInOut(duration: 0.22)) {
                            store.flowStep = .confirmInfo
                        }
                    } label: {
                        Text("Continuar")
                            .font(.el(16, weight: .semibold))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 52)
                            .background(ELColors.graphite900)
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                    }

                    dividerLabel("ou")

                    // Botões sociais
                    VStack(spacing: 10) {
                        socialAuthButton(icon: "applelogo", title: "Continuar com a Apple") {
                            store.firstName = "Usuário"
                            store.lastName = "Apple"
                            store.flowStep = .acceptTerms
                        }
                        socialAuthButton(icon: "g.circle.fill", title: "Continuar com o Google") {
                            store.firstName = "Usuário"
                            store.lastName = "Google"
                            store.flowStep = .acceptTerms
                        }
                        socialAuthButton(icon: "envelope", title: "Continuar por e-mail") {
                            store.flowStep = .confirmInfo
                        }
                    }

                    dividerLabel("ou")

                    Button {
                        store.showToast("Informe seu telefone para localizar sua conta.")
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "magnifyingglass")
                                .font(.system(size: 15, weight: .medium))
                            Text("Encontrar minha conta")
                                .font(.el(15, weight: .semibold))
                        }
                        .foregroundColor(ELColors.ink)
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                    }

                    Text("Você concorda em receber um código de verificação por mensagem de texto ou WhatsApp. Sujeito a cobranças de mensagens e dados.")
                        .font(.el(12, weight: .regular))
                        .foregroundColor(ELColors.muted)
                        .lineSpacing(3)
                        .padding(.top, 4)
                        .padding(.bottom, 24)
                }
                .padding(.horizontal, 20)
            }
        }
        .background(ELColors.surface)
    }

    private func dividerLabel(_ text: String) -> some View {
        HStack(spacing: 12) {
            Rectangle().fill(ELColors.line).frame(height: 1)
            Text(text)
                .font(.el(13, weight: .regular))
                .foregroundColor(ELColors.muted)
            Rectangle().fill(ELColors.line).frame(height: 1)
        }
        .padding(.vertical, 2)
    }

    private func socialAuthButton(icon: String, title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: icon)
                    .font(.system(size: 17, weight: .medium))
                    .foregroundColor(ELColors.ink)
                Text(title)
                    .font(.el(15, weight: .semibold))
                    .foregroundColor(ELColors.ink)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 50)
            .background(ELColors.surfaceSoft)
            .clipShape(RoundedRectangle(cornerRadius: 10))
        }
    }
}

// MARK: - Tela 2: Confirme suas informações
struct ConfirmInfoView: View {
    @EnvironmentObject var store: EntregasStore
    @FocusState private var focusedField: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Confirme suas informações")
                .font(.el(25, weight: .bold))
                .foregroundColor(ELColors.ink)
                .padding(.top, 28)

            HStack(spacing: 12) {
                TextField("Informe o primeiro nome", text: $store.firstName)
                    .font(.el(15, weight: .regular))
                    .foregroundColor(ELColors.ink)
                    .padding(.horizontal, 14)
                    .frame(height: 50)
                    .background(ELColors.surface)
                    .overlay(
                        RoundedRectangle(cornerRadius: 10)
                            .stroke(ELColors.graphite900, lineWidth: 1.6)
                    )
                    .focused($focusedField)

                TextField("Informe o sobrenome", text: $store.lastName)
                    .font(.el(15, weight: .regular))
                    .foregroundColor(ELColors.ink)
                    .padding(.horizontal, 14)
                    .frame(height: 50)
                    .background(ELColors.surfaceSoft)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
            }

            HStack(spacing: 10) {
                HStack(spacing: 6) {
                    Text("🇧🇷")
                        .font(.system(size: 20))
                    Image(systemName: "chevron.down")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(ELColors.ink)
                }
                .frame(width: 82, height: 50)
                .background(ELColors.surfaceSoft)
                .clipShape(RoundedRectangle(cornerRadius: 10))

                HStack(spacing: 8) {
                    Text("+55")
                        .font(.el(15, weight: .medium))
                        .foregroundColor(ELColors.ink)
                    TextField("(11) 96123-4567", text: $store.phoneText)
                        .font(.el(15, weight: .regular))
                        .foregroundColor(ELColors.ink)
                        .keyboardType(.phonePad)
                }
                .padding(.horizontal, 14)
                .frame(height: 50)
                .background(ELColors.surface)
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .stroke(ELColors.graphite900, lineWidth: 1.6)
                )
            }

            Text("Ao continuar, você concorda com chamadas, inclusive por discagem automática, WhatsApp ou mensagens de texto da EntregasLeve e suas afiliadas.")
                .font(.el(13, weight: .regular))
                .foregroundColor(ELColors.muted)
                .lineSpacing(3)

            Spacer()

            HStack {
                circleBackButton {
                    store.flowStep = .login
                }
                Spacer()
                pillNextButton(enabled: true) {
                    if store.firstName.trimmingCharacters(in: .whitespaces).isEmpty {
                        store.firstName = "Cliente"
                    }
                    store.flowStep = .acceptTerms
                }
            }
            .padding(.bottom, 18)
        }
        .padding(.horizontal, 20)
        .background(ELColors.surface)
    }
}

// MARK: - Tela 3: Aceite os Termos e condições
struct AcceptTermsView: View {
    @EnvironmentObject var store: EntregasStore

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Aceite os Termos e condições e leia o Aviso de Privacidade da EntregasLeve")
                .font(.el(24, weight: .bold))
                .foregroundColor(ELColors.ink)
                .lineSpacing(3)
                .padding(.top, 26)

            Text("Ao selecionar \"Concordo\" abaixo, declaro que li e concordo com os ")
                .font(.el(15, weight: .regular))
                .foregroundColor(ELColors.ink)
            + Text("Termos de uso")
                .font(.el(15, weight: .medium))
                .foregroundColor(ELColors.graphite800)
                .underline()
            + Text(" e aceito o ")
                .font(.el(15, weight: .regular))
                .foregroundColor(ELColors.ink)
            + Text("Aviso de Privacidade")
                .font(.el(15, weight: .medium))
                .foregroundColor(ELColors.graphite800)
                .underline()
            + Text(". Tenho 18 anos ou mais.")
                .font(.el(15, weight: .regular))
                .foregroundColor(ELColors.ink)

            HStack(spacing: 4) {
                Text("Você tem menos de 18 anos?")
                    .font(.el(15, weight: .regular))
                    .foregroundColor(ELColors.ink)
                Button {
                    store.showToast("Contas para menores precisam de responsável legal.")
                } label: {
                    Text("Clique aqui")
                        .font(.el(15, weight: .medium))
                        .foregroundColor(ELColors.graphite800)
                        .underline()
                }
            }

            Spacer()

            // Card Concordo + Checkbox
            Button {
                withAnimation(.easeInOut(duration: 0.15)) {
                    store.agreedTerms.toggle()
                }
            } label: {
                HStack {
                    Text("Concordo")
                        .font(.el(16, weight: .medium))
                        .foregroundColor(ELColors.ink)
                    Spacer()
                    ZStack {
                        RoundedRectangle(cornerRadius: 5)
                            .fill(store.agreedTerms ? ELColors.graphite900 : Color.clear)
                            .frame(width: 24, height: 24)
                            .overlay(
                                RoundedRectangle(cornerRadius: 5)
                                    .stroke(store.agreedTerms ? ELColors.graphite900 : ELColors.muted, lineWidth: 2)
                            )
                        if store.agreedTerms {
                            Image(systemName: "checkmark")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundColor(.white)
                        }
                    }
                }
                .padding(.horizontal, 20)
                .frame(height: 68)
                .background(ELColors.surfaceSoft)
                .clipShape(RoundedRectangle(cornerRadius: 12))
            }

            HStack {
                circleBackButton {
                    store.flowStep = .confirmInfo
                }
                Spacer()
                pillNextButton(enabled: store.agreedTerms) {
                    store.flowStep = .pushPermission
                }
            }
            .padding(.bottom, 18)
        }
        .padding(.horizontal, 20)
        .background(ELColors.surface)
    }
}

// MARK: - Tela 4: Atualizações da entrega em tempo real
struct PushPermissionView: View {
    @EnvironmentObject var store: EntregasStore

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Spacer()

            NotificationMapIllustration()
                .frame(maxWidth: .infinity)
                .padding(.bottom, 10)

            Text("Acompanhe com facilidade com atualizações da entrega em tempo real")
                .font(.el(23, weight: .semibold))
                .foregroundColor(ELColors.ink)
                .lineSpacing(3)

            Text("Permita as notificações push da EntregasLeve para receber status da entrega, atualizações do entregador e ofertas promocionais. Você pode mudar essa opção nas configurações a qualquer momento.")
                .font(.el(14, weight: .regular))
                .foregroundColor(ELColors.muted)
                .lineSpacing(4)

            Spacer()

            Button {
                store.flowStep = .communityCode
            } label: {
                HStack {
                    Spacer()
                    Text("Avançar")
                        .font(.el(16, weight: .semibold))
                    Spacer()
                    Image(systemName: "arrow.right")
                        .font(.system(size: 16, weight: .semibold))
                }
                .foregroundColor(.white)
                .padding(.horizontal, 20)
                .frame(height: 54)
                .background(ELColors.graphite900)
                .clipShape(RoundedRectangle(cornerRadius: 10))
            }
            .padding(.bottom, 18)
        }
        .padding(.horizontal, 20)
        .background(ELColors.surface)
    }
}

// MARK: - Tela 5: Código da Comunidade EntregasLeve
struct CommunityCodeView: View {
    @EnvironmentObject var store: EntregasStore
    var isModal: Bool = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack(alignment: .topLeading) {
                CommunityPeopleIllustration()
                    .frame(height: 210)
                    .frame(maxWidth: .infinity)
                    .clipped()

                Button {
                    if isModal {
                        dismiss()
                    } else {
                        store.flowStep = .welcomeSplash
                    }
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 18, weight: .medium))
                        .foregroundColor(ELColors.ink)
                        .frame(width: 40, height: 40)
                        .background(ELColors.surface.opacity(0.85))
                        .clipShape(Circle())
                }
                .padding(.top, 16)
                .padding(.leading, 16)
            }

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Código da Comunidade EntregasLeve")
                        .font(.el(15, weight: .semibold))
                        .foregroundColor(ELColors.ink)
                        .padding(.top, 20)

                    Text("Segurança e respeito para todos")
                        .font(.el(26, weight: .bold))
                        .foregroundColor(ELColors.ink)

                    Text("Junto com milhares de usuários e entregadores parceiros, nosso compromisso é:")
                        .font(.el(15, weight: .regular))
                        .foregroundColor(ELColors.muted)
                        .lineSpacing(3)

                    VStack(alignment: .leading, spacing: 14) {
                        checkRow("Tratar todas as pessoas com gentileza e respeito")
                        Divider().background(ELColors.lineSoft)
                        checkRow("Contribuir com a segurança de todos")
                        Divider().background(ELColors.lineSoft)
                        checkRow("Cumprir a lei")
                    }
                    .padding(.vertical, 4)

                    Text("Qualquer pessoa que use os apps da EntregasLeve deve seguir este código.")
                        .font(.el(14, weight: .regular))
                        .foregroundColor(ELColors.ink)
                        .lineSpacing(3)

                    Text("Leia sobre as ")
                        .font(.el(14, weight: .regular))
                        .foregroundColor(ELColors.muted)
                    + Text("Diretrizes da comunidade aqui.")
                        .font(.el(14, weight: .medium))
                        .foregroundColor(ELColors.ink)
                        .underline()
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 24)
            }

            Button {
                if isModal {
                    dismiss()
                } else {
                    store.flowStep = .welcomeSplash
                }
            } label: {
                Text("Entendi")
                    .font(.el(16, weight: .semibold))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 54)
                    .background(ELColors.graphite900)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 18)
        }
        .background(ELColors.surface)
    }

    private func checkRow(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: "checkmark")
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(ELColors.ink)
                .padding(.top, 2)
            Text(text)
                .font(.el(15, weight: .medium))
                .foregroundColor(ELColors.ink)
                .lineSpacing(2)
        }
    }
}

// MARK: - Tela 6: EntregasLeve te dá as boas-vindas!
struct WelcomeSplashView: View {
    @EnvironmentObject var store: EntregasStore
    @State private var pulse = false

    var body: some View {
        VStack(spacing: 0) {
            // Top bar idêntico ao modelo
            HStack {
                HStack(spacing: 6) {
                    Circle().fill(ELColors.graphite800).frame(width: 10, height: 10)
                    Text("Localização atual")
                        .font(.el(14, weight: .medium))
                        .foregroundColor(ELColors.ink)
                    Image(systemName: "chevron.down")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(ELColors.muted)
                }
                Spacer()
                HStack(spacing: 6) {
                    Image(systemName: "bell")
                        .font(.system(size: 15))
                        .foregroundColor(ELColors.ink)
                    Text("Caixa de entrada")
                        .font(.el(13, weight: .medium))
                        .foregroundColor(ELColors.ink)
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 14)

            HStack(spacing: 10) {
                EntregasLeveLogoMark(size: 34)
                Text("EntregasLeve")
                    .font(.el(17, weight: .bold))
                    .foregroundColor(ELColors.ink)
                Spacer()
            }
            .padding(.horizontal, 20)
            .padding(.top, 16)

            Divider().background(ELColors.lineSoft).padding(.top, 10)

            Spacer()

            VStack(spacing: 14) {
                Text("EntregasLeve te dá as\nboas-vindas!")
                    .font(.el(30, weight: .bold))
                    .foregroundColor(ELColors.mutedLight)
                    .multilineTextAlignment(.center)

                Text("Personalizando sua experiência...")
                    .font(.el(15, weight: .regular))
                    .foregroundColor(ELColors.mutedLight)

                Image(systemName: "arrow.right")
                    .font(.system(size: 52, weight: .bold))
                    .foregroundColor(ELColors.line)
                    .padding(.top, 30)
                    .offset(x: pulse ? 8 : 0)
                    .animation(.easeInOut(duration: 0.7).repeatForever(autoreverses: true), value: pulse)
            }

            Spacer()

            // Floating Tab Bar preview (como na imagem)
            FloatingTabBarPreview(selectedTab: .home)
                .padding(.horizontal, 24)
                .padding(.bottom, 12)
        }
        .background(ELColors.surface)
        .onAppear {
            pulse = true
            store.advanceFromWelcomeSplash()
        }
    }
}

// MARK: - Helpers compartilhados dos botões inferiores
private func circleBackButton(action: @escaping () -> Void) -> some View {
    Button(action: action) {
        Image(systemName: "arrow.left")
            .font(.system(size: 17, weight: .semibold))
            .foregroundColor(ELColors.ink)
            .frame(width: 48, height: 48)
            .background(ELColors.surfaceSoft)
            .clipShape(Circle())
    }
}

private func pillNextButton(enabled: Bool, action: @escaping () -> Void) -> some View {
    Button(action: action) {
        HStack(spacing: 8) {
            Text("Avançar")
                .font(.el(15, weight: .semibold))
            Image(systemName: "arrow.right")
                .font(.system(size: 14, weight: .semibold))
        }
        .foregroundColor(enabled ? .white : ELColors.mutedLight)
        .padding(.horizontal, 20)
        .frame(height: 48)
        .background(enabled ? ELColors.graphite900 : ELColors.surfaceSoft)
        .clipShape(Capsule())
    }
    .disabled(!enabled)
}

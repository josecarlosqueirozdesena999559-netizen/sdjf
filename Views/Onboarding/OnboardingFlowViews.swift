import SwiftUI
import PhotosUI
import UIKit
import UserNotifications

// MARK: - Botão Voltar só com ícone (limpo e responsivo)
private struct TopBackPillButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "arrow.left")
                .font(.system(size: 17, weight: .semibold))
                .foregroundColor(ELColors.ink)
                .frame(width: 42, height: 42)
                .background(ELColors.surfaceSoft)
                .clipShape(Circle())
                .overlay(Circle().stroke(ELColors.line, lineWidth: 1))
        }
        .accessibilityLabel("Voltar")
    }
}

// MARK: - Container responsivo (adapta iPhone SE até iPad)
private struct ResponsiveStepContainer<Content: View>: View {
    let content: () -> Content

    init(@ViewBuilder content: @escaping () -> Content) {
        self.content = content
    }

    var body: some View {
        GeometryReader { geo in
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) {
                    content()
                }
                .padding(.horizontal, geo.size.width > 500 ? 32 : 22)
                .frame(maxWidth: 540, alignment: .leading)
                .frame(minHeight: geo.size.height, alignment: .top)
                .frame(maxWidth: .infinity)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .background(ELColors.surface.ignoresSafeArea())
    }
}

private struct PrimaryStepButton: View {
    let title: String
    var enabled: Bool = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack {
                Text(title)
                    .font(.el(16, weight: .semibold))
                Spacer()
                Image(systemName: "arrow.right")
                    .font(.system(size: 16, weight: .semibold))
            }
            .foregroundColor(.white)
            .padding(.horizontal, 20)
            .frame(height: 54)
            .background(enabled ? ELColors.graphite900 : ELColors.mutedLight)
            .clipShape(RoundedRectangle(cornerRadius: 10))
        }
        .disabled(!enabled)
    }
}

private struct StepInputBox: View {
    let label: String
    let placeholder: String
    @Binding var text: String
    var isSecure: Bool = false
    var keyboard: UIKeyboardType = .default
    @FocusState private var isFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(label)
                .font(.el(13.5, weight: .semibold))
                .foregroundColor(ELColors.ink)

            Group {
                if isSecure {
                    SecureField(placeholder, text: $text)
                        .focused($isFocused)
                } else {
                    TextField(placeholder, text: $text)
                        .keyboardType(keyboard)
                        .autocapitalization(keyboard == .emailAddress ? .none : .words)
                        .disableAutocorrection(keyboard == .emailAddress)
                        .focused($isFocused)
                }
            }
            .font(.el(16, weight: .regular))
            .foregroundColor(ELColors.ink)
            .padding(.horizontal, 14)
            .frame(height: 54)
            .background(isFocused ? ELColors.surface : ELColors.canvas)
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .stroke(isFocused ? ELColors.graphite950 : ELColors.line, lineWidth: isFocused ? 2 : 1.2)
            )
        }
    }
}

// MARK: - Tela Inicial Uber Limpa (Ícone PinRouteDiscArt + Tipografia do Site + Continuar / Cadastre-se)
struct WelcomeLandingView: View {
    @EnvironmentObject var store: EntregasStore

    var body: some View {
        ResponsiveStepContainer {
            Spacer().frame(height: 22)

            WelcomeDeliveryRouteAnimation()
                .padding(.bottom, 22)

            Text("Venda mais.\nEntregue mais fácil.\nConecte-se ao seu\ncliente.")
                .font(.el(32, weight: .bold))
                .tracking(-1.0)
                .lineSpacing(1)
                .foregroundColor(ELColors.ink)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, 12)

            Text("Entregas rápidas na sua cidade de bicicleta ou moto, com acompanhamento em tempo real.")
                .font(.el(15.5, weight: .regular))
                .foregroundColor(ELColors.muted)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, 28)

            PrimaryStepButton(title: "Continuar") {
                withAnimation(.easeInOut(duration: 0.2)) {
                    store.flowStep = .loginEmail
                }
            }
            .padding(.bottom, 12)

            Button {
                store.emailText = ""
                store.passwordText = ""
                withAnimation(.easeInOut(duration: 0.2)) {
                    store.flowStep = .registerRole
                }
            } label: {
                Text("Cadastre-se")
                    .font(.el(16, weight: .semibold))
                    .foregroundColor(ELColors.ink)
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .background(ELColors.surfaceSoft)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
            }
            .padding(.bottom, 24)
        }
    }
}

// MARK: - Login Passo 1: Qual é o seu e-mail? (somente e-mail, sem Apple/Google)
struct LoginEmailStepView: View {
    @EnvironmentObject var store: EntregasStore

    private var isValidEmail: Bool {
        let trimmed = store.emailText.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.contains("@") && trimmed.contains(".")
    }

    var body: some View {
        ResponsiveStepContainer {
            TopBackPillButton {
                store.flowStep = .welcomeLanding
            }
            .padding(.top, 20)
            .padding(.bottom, 22)

            Text("Qual é o seu e-mail?")
                .font(.el(28, weight: .bold))
                .tracking(-0.5)
                .foregroundColor(ELColors.ink)

            Text("Use os dados da sua conta.")
                .font(.el(15, weight: .regular))
                .foregroundColor(ELColors.muted)
                .padding(.top, 6)
                .padding(.bottom, 22)

            StepInputBox(
                label: "E-mail",
                placeholder: "nome@exemplo.com",
                text: $store.emailText,
                keyboard: .emailAddress
            )
            .padding(.bottom, 16)

            PrimaryStepButton(title: "Continuar") {
                if !isValidEmail {
                    store.showToast("Informe um e-mail válido.")
                    return
                }
                withAnimation(.easeInOut(duration: 0.2)) {
                    store.flowStep = .loginPassword
                }
            }

            Button {
                store.emailText = ""
                store.passwordText = ""
                withAnimation(.easeInOut(duration: 0.2)) {
                    store.flowStep = .registerRole
                }
            } label: {
                Text("Cadastre-se")
                    .font(.el(14.5, weight: .medium))
                    .foregroundColor(ELColors.ink)
                    .underline()
                    .frame(maxWidth: .infinity)
                    .padding(.top, 18)
            }
        }
    }
}

// MARK: - Login Passo 2: Digite sua senha
struct LoginPasswordStepView: View {
    @EnvironmentObject var store: EntregasStore

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            TopBackPillButton {
                store.flowStep = .loginEmail
            }
            .padding(.top, 20)
            .padding(.bottom, 24)

            Text("Digite sua senha")
                .font(.el(28, weight: .bold))
                .foregroundColor(ELColors.ink)

            Text("Acesse sua conta para continuar.")
                .font(.el(15, weight: .regular))
                .foregroundColor(ELColors.muted)
                .padding(.top, 6)
                .padding(.bottom, 22)

            StepInputBox(
                label: "Senha",
                placeholder: "Digite sua senha",
                text: $store.passwordText,
                isSecure: true
            )
            .padding(.bottom, 16)

            PrimaryStepButton(title: "Entrar") {
                if store.passwordText.count < 4 {
                    store.showToast("Digite sua senha para entrar.")
                    return
                }
                withAnimation(.easeInOut(duration: 0.2)) {
                    store.flowStep = .welcomeSplash
                }
            }

            Button {
                withAnimation(.easeInOut(duration: 0.2)) {
                    store.flowStep = .registerRole
                }
            } label: {
                Text("Criar conta")
                    .font(.el(14.5, weight: .medium))
                    .foregroundColor(ELColors.ink)
                    .underline()
                    .frame(maxWidth: .infinity)
                    .padding(.top, 18)
            }

            Spacer()
        }
        .padding(.horizontal, 24)
        .background(ELColors.surface)
    }
}

// MARK: - Cadastro Passo 1: Como você quer se cadastrar? (Usuário ou Entregador)
struct RegisterRoleStepView: View {
    @EnvironmentObject var store: EntregasStore

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            TopBackPillButton {
                store.flowStep = .loginEmail
            }
            .padding(.top, 20)
            .padding(.bottom, 24)

            Text("Como você quer se\ncadastrar?")
                .font(.el(28, weight: .bold))
                .foregroundColor(ELColors.ink)

            Text("Escolha entre Usuário, Lojista ou Entregador.")
                .font(.el(15, weight: .regular))
                .foregroundColor(ELColors.muted)
                .padding(.top, 6)
                .padding(.bottom, 22)

            Text("Tipo de conta")
                .font(.el(13.5, weight: .medium))
                .foregroundColor(ELColors.ink)
                .padding(.bottom, 8)

            HStack(spacing: 10) {
                ForEach(AccountRole.allCases, id: \.rawValue) { role in
                    let active = store.accountRole == role
                    Button {
                        store.accountRole = role
                    } label: {
                        VStack(spacing: 6) {
                            Image(systemName: role.icon)
                                .font(.system(size: 17, weight: .semibold))
                            Text(role.rawValue)
                                .font(.el(13.5, weight: .semibold))
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)
                        }
                        .foregroundColor(active ? .white : ELColors.ink)
                        .frame(maxWidth: .infinity)
                        .frame(height: 64)
                        .background(active ? ELColors.graphite900 : ELColors.surface)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10)
                                .stroke(active ? ELColors.graphite900 : ELColors.line, lineWidth: 1.2)
                        )
                    }
                }
            }
            .padding(.bottom, 16)

            PrimaryStepButton(title: "Continuar") {
                store.flowStep = .registerName
            }

            Button {
                store.flowStep = .loginEmail
            } label: {
                Text("Já tem conta? Entrar")
                    .font(.el(14.5, weight: .medium))
                    .foregroundColor(ELColors.ink)
                    .underline()
                    .frame(maxWidth: .infinity)
                    .padding(.top, 18)
            }

            Spacer()
        }
        .padding(.horizontal, 24)
        .background(ELColors.surface)
    }
}

// MARK: - Cadastro Passo 2: Qual é o seu nome?
struct RegisterNameStepView: View {
    @EnvironmentObject var store: EntregasStore

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            TopBackPillButton {
                store.flowStep = .registerRole
            }
            .padding(.top, 20)
            .padding(.bottom, 24)

            Text("Qual é o seu nome?")
                .font(.el(28, weight: .bold))
                .foregroundColor(ELColors.ink)

            Text("Digite seu nome completo.")
                .font(.el(15, weight: .regular))
                .foregroundColor(ELColors.muted)
                .padding(.top, 6)
                .padding(.bottom, 22)

            StepInputBox(label: "Nome completo", placeholder: "Seu nome completo", text: $store.fullName)
                .padding(.bottom, 16)

            PrimaryStepButton(title: "Continuar") {
                if store.fullName.trimmingCharacters(in: .whitespaces).count < 2 {
                    store.showToast("Digite seu nome completo.")
                    return
                }
                store.flowStep = .registerCPF
            }

            Button { store.flowStep = .loginEmail } label: {
                Text("Já tem conta? Entrar")
                    .font(.el(14.5, weight: .medium))
                    .foregroundColor(ELColors.ink)
                    .underline()
                    .frame(maxWidth: .infinity)
                    .padding(.top, 18)
            }

            Spacer()
        }
        .padding(.horizontal, 24)
        .background(ELColors.surface)
    }
}

// MARK: - Cadastro Passo 3: Qual é o seu CPF?
struct RegisterCPFStepView: View {
    @EnvironmentObject var store: EntregasStore

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            TopBackPillButton {
                store.flowStep = .registerName
            }
            .padding(.top, 20)
            .padding(.bottom, 24)

            Text("Qual é o seu CPF?")
                .font(.el(28, weight: .bold))
                .foregroundColor(ELColors.ink)

            Text("Informe um CPF válido para o cadastro.")
                .font(.el(15, weight: .regular))
                .foregroundColor(ELColors.muted)
                .padding(.top, 6)
                .padding(.bottom, 22)

            StepInputBox(
                label: "CPF",
                placeholder: "000.000.000-00",
                text: Binding(
                    get: { store.cpfText },
                    set: { store.cpfText = store.formatCPF($0) }
                ),
                keyboard: .numberPad
            )
            .padding(.bottom, 16)

            PrimaryStepButton(title: "Continuar") {
                if !store.isValidCPF(store.cpfText) {
                    store.showToast("Informe um CPF real e válido.")
                    return
                }
                store.flowStep = (store.accountRole == .driver) ? .registerTransport : .registerPassword
            }

            Button { store.flowStep = .loginEmail } label: {
                Text("Já tem conta? Entrar")
                    .font(.el(14.5, weight: .medium))
                    .foregroundColor(ELColors.ink)
                    .underline()
                    .frame(maxWidth: .infinity)
                    .padding(.top, 18)
            }

            Spacer()
        }
        .padding(.horizontal, 24)
        .background(ELColors.surface)
    }
}

// MARK: - Cadastro Passo 4 (Entregador): Qual é o tipo de transporte?
struct RegisterTransportStepView: View {
    @EnvironmentObject var store: EntregasStore

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            TopBackPillButton {
                store.flowStep = .registerCPF
            }
            .padding(.top, 20)
            .padding(.bottom, 24)

            Text("Qual é o tipo de transporte?")
                .font(.el(27, weight: .bold))
                .foregroundColor(ELColors.ink)

            Text("Escolha entre bicicleta ou moto.")
                .font(.el(15, weight: .regular))
                .foregroundColor(ELColors.muted)
                .padding(.top, 6)
                .padding(.bottom, 22)

            Text("Tipo de transporte")
                .font(.el(13.5, weight: .medium))
                .foregroundColor(ELColors.ink)
                .padding(.bottom, 8)

            HStack(spacing: 12) {
                ForEach(TransportType.allCases, id: \.rawValue) { item in
                    let active = store.transportType == item
                    Button {
                        store.transportType = item
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: item.icon)
                                .font(.system(size: 16, weight: .semibold))
                            Text(item.rawValue)
                                .font(.el(15, weight: .semibold))
                        }
                        .foregroundColor(active ? .white : ELColors.ink)
                        .frame(maxWidth: .infinity)
                        .frame(height: 54)
                        .background(active ? ELColors.graphite900 : ELColors.surface)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10)
                                .stroke(active ? ELColors.graphite900 : ELColors.line, lineWidth: 1.2)
                        )
                    }
                }
            }
            .padding(.bottom, 16)

            PrimaryStepButton(title: "Continuar") {
                store.flowStep = .registerFacialPhoto
            }

            Button { store.flowStep = .loginEmail } label: {
                Text("Já tem conta? Entrar")
                    .font(.el(14.5, weight: .medium))
                    .foregroundColor(ELColors.ink)
                    .underline()
                    .frame(maxWidth: .infinity)
                    .padding(.top, 18)
            }

            Spacer()
        }
        .padding(.horizontal, 24)
        .background(ELColors.surface)
    }
}

// MARK: - Cadastro Passo 6 (Entregador): Confirmação facial
struct RegisterFacialPhotoStepView: View {
    @EnvironmentObject var store: EntregasStore
    @State private var pickerItem: PhotosPickerItem? = nil
    @State private var showCamera = false

    var body: some View {
        PhotoCaptureStepLayout(
            title: "Confirmação facial",
            subtitle: "Tire uma foto real do seu rosto em um local iluminado.",
            badgeIcon: "faceid",
            cardTitle: "Confirmação facial",
            cardSubtitle: "Centralize seu rosto em um local iluminado e tire uma foto real.",
            imageData: store.facialPhotoData,
            pickerItem: $pickerItem,
            onCameraTap: { showCamera = true },
            onBack: { store.flowStep = .registerTransport },
            onContinue: { store.flowStep = .registerTransportPhoto },
            onLogin: { store.flowStep = .loginEmail }
        )
        .onChange(of: pickerItem) { _, newItem in
            Task {
                if let data = try? await newItem?.loadTransferable(type: Data.self) {
                    await MainActor.run { store.facialPhotoData = data }
                }
            }
        }
        .fullScreenCover(isPresented: $showCamera) {
            SimpleCameraPicker { data in
                store.facialPhotoData = data
            }
        }
    }
}

// MARK: - Cadastro Passo 7 (Entregador): Foto do transporte
struct RegisterTransportPhotoStepView: View {
    @EnvironmentObject var store: EntregasStore
    @State private var pickerItem: PhotosPickerItem? = nil
    @State private var showCamera = false

    var body: some View {
        PhotoCaptureStepLayout(
            title: "Foto do transporte",
            subtitle: "Tire uma foto real da sua bicicleta ou moto.",
            badgeIcon: "camera.fill",
            cardTitle: "Foto do transporte",
            cardSubtitle: "Mostre sua bicicleta ou moto por inteiro em um ambiente claro.",
            imageData: store.transportPhotoData,
            pickerItem: $pickerItem,
            onCameraTap: { showCamera = true },
            onBack: { store.flowStep = .registerFacialPhoto },
            onContinue: { store.flowStep = .registerPassword },
            onLogin: { store.flowStep = .loginEmail }
        )
        .onChange(of: pickerItem) { _, newItem in
            Task {
                if let data = try? await newItem?.loadTransferable(type: Data.self) {
                    await MainActor.run { store.transportPhotoData = data }
                }
            }
        }
        .fullScreenCover(isPresented: $showCamera) {
            SimpleCameraPicker { data in
                store.transportPhotoData = data
            }
        }
    }
}

private struct PhotoCaptureStepLayout: View {
    let title: String
    let subtitle: String
    let badgeIcon: String
    let cardTitle: String
    let cardSubtitle: String
    let imageData: Data?
    @Binding var pickerItem: PhotosPickerItem?
    let onCameraTap: () -> Void
    let onBack: () -> Void
    let onContinue: () -> Void
    let onLogin: () -> Void

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {
                TopBackPillButton(action: onBack)
                    .padding(.top, 20)
                    .padding(.bottom, 22)

                Text(title)
                    .font(.el(28, weight: .bold))
                    .foregroundColor(ELColors.ink)

                Text(subtitle)
                    .font(.el(15, weight: .regular))
                    .foregroundColor(ELColors.muted)
                    .padding(.top, 6)
                    .padding(.bottom, 20)

                HStack(spacing: 12) {
                    Image(systemName: badgeIcon)
                        .font(.system(size: 22, weight: .medium))
                        .foregroundColor(.white)
                        .frame(width: 44, height: 44)
                        .background(ELColors.graphite950)
                        .clipShape(RoundedRectangle(cornerRadius: 10))

                    VStack(alignment: .leading, spacing: 2) {
                        Text(cardTitle)
                            .font(.el(15, weight: .bold))
                            .foregroundColor(ELColors.ink)
                        Text(cardSubtitle)
                            .font(.el(12.5, weight: .regular))
                            .foregroundColor(ELColors.muted)
                    }
                }
                .padding(.bottom, 16)

                // Área de preview
                ZStack {
                    RoundedRectangle(cornerRadius: 12)
                        .fill(ELColors.canvas)
                        .frame(height: 170)
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(ELColors.line, lineWidth: 1))

                    if let imageData, let uiImg = UIImage(data: imageData) {
                        Image(uiImage: uiImg)
                            .resizable()
                            .scaledToFill()
                            .frame(height: 170)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                    } else {
                        VStack(spacing: 8) {
                            Image(systemName: badgeIcon)
                                .font(.system(size: 36))
                                .foregroundColor(ELColors.mutedLight)
                            Text("Nenhuma foto selecionada")
                                .font(.el(13, weight: .medium))
                                .foregroundColor(ELColors.muted)
                        }
                    }
                }
                .padding(.bottom, 14)

                HStack(spacing: 10) {
                    Button(action: onCameraTap) {
                        HStack(spacing: 8) {
                            Image(systemName: "camera")
                                .font(.system(size: 15, weight: .medium))
                            Text("Tirar foto")
                                .font(.el(14.5, weight: .semibold))
                        }
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 48)
                        .background(ELColors.graphite900)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                    }

                    PhotosPicker(selection: $pickerItem, matching: .images) {
                        Text("Enviar arquivo")
                            .font(.el(14.5, weight: .semibold))
                            .foregroundColor(ELColors.ink)
                            .padding(.horizontal, 16)
                            .frame(height: 48)
                            .background(ELColors.surface)
                            .overlay(RoundedRectangle(cornerRadius: 10).stroke(ELColors.line, lineWidth: 1))
                    }
                }
                .padding(.bottom, 12)

                PrimaryStepButton(title: "Continuar", action: onContinue)

                Button(action: onLogin) {
                    Text("Já tem conta? Entrar")
                        .font(.el(14.5, weight: .medium))
                        .foregroundColor(ELColors.ink)
                        .underline()
                        .frame(maxWidth: .infinity)
                        .padding(.top, 16)
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
        }
        .background(ELColors.surface)
    }
}

private struct SimpleCameraPicker: UIViewControllerRepresentable {
    let onImage: (Data) -> Void
    @Environment(\.dismiss) private var dismiss

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = UIImagePickerController.isSourceTypeAvailable(.camera) ? .camera : .photoLibrary
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    final class Coordinator: NSObject, UINavigationControllerDelegate, UIImagePickerControllerDelegate {
        let parent: SimpleCameraPicker
        init(_ parent: SimpleCameraPicker) { self.parent = parent }

        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let img = info[.originalImage] as? UIImage, let data = img.jpegData(compressionQuality: 0.8) {
                parent.onImage(data)
            }
            parent.dismiss()
        }
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.dismiss()
        }
    }
}

// MARK: - Cadastro Passo Final: Crie uma senha
struct RegisterPasswordStepView: View {
    @EnvironmentObject var store: EntregasStore

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            TopBackPillButton {
                store.flowStep = (store.accountRole == .driver) ? .registerTransportPhoto : .registerCPF
            }
            .padding(.top, 20)
            .padding(.bottom, 24)

            Text("Crie uma senha")
                .font(.el(28, weight: .bold))
                .foregroundColor(ELColors.ink)

            Text("Use pelo menos 8 caracteres.")
                .font(.el(15, weight: .regular))
                .foregroundColor(ELColors.muted)
                .padding(.top, 6)
                .padding(.bottom, 22)

            StepInputBox(
                label: "Senha",
                placeholder: "Digite sua senha",
                text: $store.passwordText,
                isSecure: true
            )
            .padding(.bottom, 16)

            PrimaryStepButton(title: "Concluir") {
                if store.passwordText.count < 8 {
                    store.showToast("A senha precisa ter pelo menos 8 caracteres.")
                    return
                }
                store.flowStep = .acceptTerms
            }

            Button { store.flowStep = .loginEmail } label: {
                Text("Já tem conta? Entrar")
                    .font(.el(14.5, weight: .medium))
                    .foregroundColor(ELColors.ink)
                    .underline()
                    .frame(maxWidth: .infinity)
                    .padding(.top, 18)
            }

            Spacer()
        }
        .padding(.horizontal, 24)
        .background(ELColors.surface)
    }
}

// MARK: - Aceite os Termos e condições (textos limpos sem quadrados + documentos jurídicos LGPD)
struct AcceptTermsView: View {
    @EnvironmentObject var store: EntregasStore
    @State private var activeLegalDoc: LegalDocType? = nil

    var body: some View {
        ResponsiveStepContainer {
            TopBackPillButton {
                store.flowStep = .registerPassword
            }
            .padding(.top, 20)
            .padding(.bottom, 22)

            Text("Termos de uso e\nPrivacidade")
                .font(.el(28, weight: .bold))
                .tracking(-0.5)
                .foregroundColor(ELColors.ink)
                .padding(.bottom, 12)

            Text("Para utilizar o Entrega Leve, leia os documentos legais completos abaixo e confirme seu aceite conforme a LGPD (Lei nº 13.709/2018).")
                .font(.el(15, weight: .regular))
                .foregroundColor(ELColors.muted)
                .lineSpacing(3)
                .padding(.bottom, 22)

            Button {
                activeLegalDoc = .terms
            } label: {
                HStack {
                    Text("Ler Termos de Uso completos")
                        .font(.el(15.5, weight: .semibold))
                        .foregroundColor(ELColors.ink)
                        .underline()
                    Spacer()
                    Image(systemName: "arrow.up.right")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(ELColors.muted)
                }
                .padding(.vertical, 14)
            }

            Divider().background(ELColors.lineSoft)

            Button {
                activeLegalDoc = .privacy
            } label: {
                HStack {
                    Text("Ler Aviso de Privacidade (LGPD)")
                        .font(.el(15.5, weight: .semibold))
                        .foregroundColor(ELColors.ink)
                        .underline()
                    Spacer()
                    Image(systemName: "arrow.up.right")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(ELColors.muted)
                }
                .padding(.vertical, 14)
            }

            Divider().background(ELColors.lineSoft)

            // Aceite limpo sem quadrados ou retângulos pesados
            Button {
                withAnimation(.easeInOut(duration: 0.15)) {
                    store.agreedTerms.toggle()
                }
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: store.agreedTerms ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 22, weight: .medium))
                        .foregroundColor(store.agreedTerms ? ELColors.graphite950 : ELColors.muted)

                    Text("Declaro que li, tenho 18 anos ou mais e concordo com os Termos de Uso e o Aviso de Privacidade.")
                        .font(.el(14.5, weight: .medium))
                        .foregroundColor(ELColors.ink)
                        .multilineTextAlignment(.leading)
                        .lineSpacing(2)
                }
                .padding(.vertical, 20)
            }

            PrimaryStepButton(title: "Continuar", enabled: store.agreedTerms) {
                store.flowStep = .pushPermission
            }
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .sheet(item: $activeLegalDoc) { doc in
            LegalDocumentSheetView(docType: doc)
        }
    }
}

enum LegalDocType: String, Identifiable {
    case terms = "Termos de Uso"
    case privacy = "Aviso de Privacidade"
    var id: String { rawValue }
}

struct LegalDocumentSheetView: View {
    let docType: LegalDocType
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: true) {
                VStack(alignment: .leading, spacing: 14) {
                    Text(docType == .terms ? termsFullText : privacyFullText)
                        .font(.el(14, weight: .regular))
                        .foregroundColor(ELColors.ink)
                        .lineSpacing(4)
                }
                .padding(22)
            }
            .background(ELColors.surface)
            .navigationTitle(docType.rawValue)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Fechar") { dismiss() }
                        .font(.el(15, weight: .semibold))
                        .foregroundColor(ELColors.ink)
                }
            }
        }
    }

    private var termsFullText: String {
        """
        TERMOS DE USO — PLATAFORMA ENTREGA LEVE

        1. OBJETO E ACEITE
        Estes Termos de Uso regulam o acesso e a utilização da plataforma tecnológica Entrega Leve ("Plataforma"), destinada à intermediação logística de entregas locais realizadas por entregadores parceiros (bicicleta ou motocicleta) entre estabelecimentos lojistas e usuários destinatários, em conformidade com o Marco Civil da Internet (Lei nº 12.965/2014), o Código Civil (Lei nº 10.406/2002) e o Código de Defesa do Consumidor (Lei nº 8.078/1990).

        2. CADASTRO E ELEGIBILIDADE
        2.1. O uso da Plataforma é permitido apenas a pessoas maiores de 18 (dezoito) anos com plena capacidade civil.
        2.2. O usuário, lojista ou entregador obriga-se a fornecer dados verdadeiros, completos e atualizados, incluindo nome completo, Cadastro de Pessoas Físicas (CPF) válido e endereço de e-mail ativo.
        2.3. Entregadores parceiros comprometem-se a manter em condições regulares seu veículo (bicicleta ou motocicleta), equipamentos de proteção individual e documentação exigida por lei.

        3. FUNCIONAMENTO DAS ENTREGAS E CÓDIGO DE CONFIRMAÇÃO
        3.1. O valor da entrega é calculado de forma transparente com base na distância percorrida, tempo estimado, modalidade escolhida (bicicleta ou motocicleta), preço médio observado de combustível e demanda regional.
        3.2. Para segurança de todas as partes, cada entrega gera um código numérico único de 4 (quatro) dígitos, que deverá ser informado pelo recebedor ao entregador exclusivamente no ato do recebimento do pedido.

        4. RESPONSABILIDADES E PROIBIÇÕES
        4.1. É expressamente vedado o envio de materiais ilícitos, inflamáveis, armas, substâncias controladas sem autorização legal ou itens que violem a legislação brasileira vigente.
        4.2. A Plataforma adota medidas técnicas de rastreamento, autenticação criptográfica e prevenção a fraudes, reservando-se o direito de suspender contas que violem estes Termos.

        5. FORO E LEGISLAÇÃO APLICÁVEL
        Estes Termos são regidos pelas leis da República Federativa do Brasil, ficando eleito o foro do domicílio do usuário consumidor ou da sede da operação para dirimir eventuais controvérsias.
        """
    }

    private var privacyFullText: String {
        """
        AVISO DE PRIVACIDADE E PROTEÇÃO DE DADOS — LGPD (LEI Nº 13.709/2018)

        1. CONTROLADOR E FINALIDADE
        O Entrega Leve trata dados pessoais estritamente necessários para viabilizar o cadastro, a autenticação, o cálculo de rotas e a execução das entregas em tempo real, observando os princípios da finalidade, adequação, necessidade e transparência previstos na Lei Geral de Proteção de Dados Pessoais (Lei nº 13.709/2018).

        2. DADOS COLETADOS
        • Dados cadastrais: nome completo, CPF, e-mail e perfil de acesso (Usuário, Lojista ou Entregador).
        • Dados de verificação (para Entregadores): tipo de transporte, foto facial e foto do veículo para segurança e prevenção à fraude.
        • Dados de localização: coordenadas geográficas em uso para identificar o endereço de coleta/entrega e acompanhar o trajeto do entregador.

        3. SEGURANÇA DA INFORMAÇÃO
        Utilizamos criptografia em trânsito (HTTPS/TLS), hash seguro de senhas (bcrypt), controle de acesso por tokens JWT e isolamento em banco de dados para proteger suas informações contra acessos não autorizados, perda ou alteração indevida.

        4. COMPARTILHAMENTO MÍNIMO
        Os dados estritamente necessários à entrega (primeiro nome do recebedor, endereço de destino e status do código de confirmação) são compartilhados apenas entre as partes envolvidas na respectiva corrida e provedores essenciais de mapas e roteirização.

        5. DIREITOS DO TITULAR (ART. 18 DA LGPD)
        Você pode, a qualquer momento, solicitar a confirmação da existência de tratamento, o acesso aos seus dados, a correção de informações incompletas ou desatualizadas, a portabilidade ou a eliminação dos dados pessoais, bem como revogar consentimentos diretamente pelos canais de atendimento da Plataforma.
        """
    }
}

// MARK: - Atualizações da entrega em tempo real
struct PushPermissionView: View {
    @EnvironmentObject var store: EntregasStore

    var body: some View {
        ResponsiveStepContainer {
            TopBackPillButton {
                store.flowStep = .acceptTerms
            }
            .padding(.top, 20)

            Spacer().frame(height: 28)

            PhoneCheckArt(size: 156)
                .frame(maxWidth: .infinity)
                .padding(.bottom, 20)

            Text("Acompanhe com facilidade")
                .font(.el(26, weight: .bold))
                .tracking(-0.5)
                .foregroundColor(ELColors.ink)
                .padding(.bottom, 8)

            Text("Receba atualizações em tempo real do seu pedido, chegada do entregador e confirmação do código de entrega.")
                .font(.el(15, weight: .regular))
                .foregroundColor(ELColors.muted)
                .lineSpacing(4)
                .padding(.bottom, 28)

            PrimaryStepButton(title: "Avançar") {
                UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in
                    DispatchQueue.main.async {
                        store.flowStep = .locationPermission
                    }
                }
            }
            .padding(.bottom, 24)
        }
    }
}

// MARK: - Permissão de Localização Real
struct LocationPermissionStepView: View {
    @EnvironmentObject var store: EntregasStore

    var body: some View {
        ResponsiveStepContainer {
            TopBackPillButton {
                store.flowStep = .pushPermission
            }
            .padding(.top, 20)
            .padding(.bottom, 28)

            PinRouteDiscArt(size: 136)
                .frame(maxWidth: .infinity)
                .padding(.bottom, 24)

            Text("Ative sua localização")
                .font(.el(26, weight: .bold))
                .tracking(-0.5)
                .foregroundColor(ELColors.ink)
                .padding(.bottom, 8)

            Text("Precisamos da sua localização para identificar sua rua real, conectar lojas próximas e calcular a rota exata no mapa.")
                .font(.el(15, weight: .regular))
                .foregroundColor(ELColors.muted)
                .lineSpacing(4)
                .padding(.bottom, 28)

            PrimaryStepButton(title: "Permitir localização") {
                store.requestCurrentLocation()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                    store.flowStep = .welcomeSplash
                }
            }
            .padding(.bottom, 24)
        }
    }
}

// MARK: - Boas-vindas
struct WelcomeSplashView: View {
    @EnvironmentObject var store: EntregasStore
    @State private var pulse = false

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                HStack(spacing: 6) {
                    Image(systemName: "mappin.and.ellipse")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(ELColors.ink)
                    Text(store.currentStreetName)
                        .font(.el(13.5, weight: .medium))
                        .foregroundColor(ELColors.ink)
                        .lineLimit(1)
                }
                Spacer()
                HStack(spacing: 6) {
                    Image(systemName: "bell").font(.system(size: 15))
                    Text("Caixa de entrada").font(.el(13, weight: .medium))
                }
                .foregroundColor(ELColors.ink)
            }
            .padding(.horizontal, 20)
            .padding(.top, 14)

            Divider().background(ELColors.lineSoft).padding(.top, 10)
            Spacer()

            VStack(spacing: 14) {
                Text("EntregaLeve te dá as\nboas-vindas!")
                    .font(.el(30, weight: .bold))
                    .foregroundColor(ELColors.mutedLight)
                    .multilineTextAlignment(.center)

                Text(store.accountRole == .driver ? "Preparando modo Entregador..." : "Personalizando sua experiência...")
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

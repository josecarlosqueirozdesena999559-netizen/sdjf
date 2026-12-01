import SwiftUI
import PhotosUI
import UIKit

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

// MARK: - Login Passo 1: Qual é o seu e-mail? (somente e-mail, sem Apple/Google)
struct LoginEmailStepView: View {
    @EnvironmentObject var store: EntregasStore

    private var isValidEmail: Bool {
        let trimmed = store.emailText.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.contains("@") && trimmed.contains(".")
    }

    var body: some View {
        GeometryReader { geo in
            let heroH = min(185, max(135, geo.size.height * 0.22))
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) {
                    DeliveryRouteHeroIllustration()
                        .frame(height: heroH)
                        .frame(maxWidth: .infinity)
                        .clipped()

                    VStack(alignment: .leading, spacing: 0) {
                        Text("Qual é o seu e-mail?")
                            .font(.el(26, weight: .bold))
                            .foregroundColor(ELColors.ink)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.top, 22)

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
                            Text("Criar conta")
                                .font(.el(14.5, weight: .medium))
                                .foregroundColor(ELColors.ink)
                                .underline()
                                .frame(maxWidth: .infinity)
                                .padding(.top, 18)
                        }
                    }
                    .padding(.horizontal, geo.size.width > 500 ? 32 : 22)
                    .frame(maxWidth: 540, alignment: .leading)
                    .frame(maxWidth: .infinity)
                    .padding(.bottom, 28)
                }
                .frame(minHeight: geo.size.height, alignment: .top)
            }
        }
        .background(ELColors.surface.ignoresSafeArea())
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

            Text("Escolha entre Usuário ou Entregador.")
                .font(.el(15, weight: .regular))
                .foregroundColor(ELColors.muted)
                .padding(.top, 6)
                .padding(.bottom, 22)

            Text("Tipo de conta")
                .font(.el(13.5, weight: .medium))
                .foregroundColor(ELColors.ink)
                .padding(.bottom, 8)

            HStack(spacing: 12) {
                ForEach(AccountRole.allCases, id: \.rawValue) { role in
                    let active = store.accountRole == role
                    Button {
                        store.accountRole = role
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: role.icon)
                                .font(.system(size: 16, weight: .semibold))
                            Text(role.rawValue)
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
                let digits = store.cpfText.filter(\.isNumber)
                if digits.count < 11 {
                    store.showToast("Informe os 11 dígitos do CPF.")
                    return
                }
                store.flowStep = .registerEmail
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

// MARK: - Cadastro Passo 4: Como podemos falar com você? (E-mail)
struct RegisterEmailStepView: View {
    @EnvironmentObject var store: EntregasStore

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            TopBackPillButton {
                store.flowStep = .registerCPF
            }
            .padding(.top, 20)
            .padding(.bottom, 24)

            Text("Como podemos falar com\nvocê?")
                .font(.el(28, weight: .bold))
                .foregroundColor(ELColors.ink)

            Text("Informe seu e-mail.")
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
                let trimmed = store.emailText.trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmed.contains("@") || !trimmed.contains(".") {
                    store.showToast("Informe um e-mail válido.")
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

// MARK: - Cadastro Passo 5 (Entregador): Qual é o tipo de transporte?
struct RegisterTransportStepView: View {
    @EnvironmentObject var store: EntregasStore

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            TopBackPillButton {
                store.flowStep = .registerEmail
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
                store.flowStep = (store.accountRole == .driver) ? .registerTransportPhoto : .registerEmail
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

            PrimaryStepButton(title: "Enviar cadastro") {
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

// MARK: - Aceite os Termos e condições
struct AcceptTermsView: View {
    @EnvironmentObject var store: EntregasStore

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            TopBackPillButton {
                store.flowStep = .registerPassword
            }
            .padding(.top, 20)

            Text("Aceite os Termos e condições e leia o Aviso de Privacidade da EntregaLeve")
                .font(.el(24, weight: .bold))
                .foregroundColor(ELColors.ink)
                .lineSpacing(3)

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

            Spacer()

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

            PrimaryStepButton(title: "Avançar", enabled: store.agreedTerms) {
                store.flowStep = .pushPermission
            }
            .padding(.bottom, 18)
        }
        .padding(.horizontal, 24)
        .background(ELColors.surface)
    }
}

// MARK: - Atualizações da entrega em tempo real
struct PushPermissionView: View {
    @EnvironmentObject var store: EntregasStore

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            TopBackPillButton {
                store.flowStep = .acceptTerms
            }
            .padding(.top, 20)

            Spacer()

            NotificationMapIllustration()
                .frame(maxWidth: .infinity)
                .padding(.bottom, 10)

            Text("Acompanhe com facilidade com atualizações da entrega em tempo real")
                .font(.el(23, weight: .semibold))
                .foregroundColor(ELColors.ink)
                .lineSpacing(3)

            Text("Permita as notificações push da EntregaLeve para receber status da entrega, atualizações do entregador e ofertas promocionais.")
                .font(.el(14, weight: .regular))
                .foregroundColor(ELColors.muted)
                .lineSpacing(4)

            Spacer()

            PrimaryStepButton(title: "Avançar") {
                store.flowStep = .communityCode
            }
            .padding(.bottom, 18)
        }
        .padding(.horizontal, 24)
        .background(ELColors.surface)
    }
}

// MARK: - Código da Comunidade EntregaLeve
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
                    if isModal { dismiss() } else { store.flowStep = .welcomeSplash }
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
                    Text("Código da Comunidade EntregaLeve")
                        .font(.el(15, weight: .semibold))
                        .foregroundColor(ELColors.ink)
                        .padding(.top, 20)

                    Text("Segurança e respeito para todos")
                        .font(.el(26, weight: .bold))
                        .foregroundColor(ELColors.ink)

                    Text("Junto com milhares de usuários e entregadores parceiros, nosso compromisso é:")
                        .font(.el(15, weight: .regular))
                        .foregroundColor(ELColors.muted)

                    VStack(alignment: .leading, spacing: 14) {
                        checkRow("Tratar todas as pessoas com gentileza e respeito")
                        Divider().background(ELColors.lineSoft)
                        checkRow("Contribuir com a segurança de todos")
                        Divider().background(ELColors.lineSoft)
                        checkRow("Cumprir a lei")
                    }
                    .padding(.vertical, 4)
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 24)
            }

            Button {
                if isModal { dismiss() } else { store.flowStep = .welcomeSplash }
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

import SwiftUI
import PhotosUI
import UIKit

struct DriverProfileView: View {
    @EnvironmentObject private var auth: AuthFlowViewModel

    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var profileImage: UIImage?
    @State private var showEditProfile = false
    @State private var showChangePassword = false
    @State private var showDeleteConfirm = false

    private let photoStorageKey = "giro_driver_avatar_jpeg_v1"

    private var displayName: String {
        auth.authenticatedAccount?.name ?? "Mateus Silva"
    }

    private var bikeModel: String {
        UserDefaults.standard.string(forKey: "giro_driver_bike_model_v1") ?? "Bicicleta urbana"
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 28) {
                // Header
                Text("Perfil")
                    .font(.giro(30, weight: .heavy))
                    .tracking(-0.7)
                    .foregroundStyle(GiroColors.textPrimary)
                    .padding(.top, 14)

                // Clean Profile Hero (Avatar with native PhotosPicker + Name + Stars)
                HStack(spacing: 18) {
                    PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                        ZStack(alignment: .bottomTrailing) {
                            if let profileImage {
                                Image(uiImage: profileImage)
                                    .resizable()
                                    .scaledToFill()
                                    .frame(width: 78, height: 78)
                                    .clipShape(Circle())
                            } else {
                                Image("illo_user")
                                    .resizable()
                                    .scaledToFit()
                                    .frame(width: 78, height: 78)
                                    .background(GiroColors.surface)
                                    .clipShape(Circle())
                            }

                            Image(systemName: "camera.fill")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(GiroColors.background)
                                .frame(width: 26, height: 26)
                                .background(GiroColors.accent)
                                .clipShape(Circle())
                                .overlay(
                                    Circle()
                                        .stroke(GiroColors.background, lineWidth: 2)
                                )
                        }
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text(displayName)
                            .font(.giro(21, weight: .heavy))
                            .foregroundStyle(GiroColors.textPrimary)
                            .lineLimit(2)
                            .minimumScaleFactor(0.85)

                        HStack(spacing: 5) {
                            Image(systemName: "star.fill")
                                .font(.system(size: 13))
                                .foregroundStyle(Color(hex: 0xFFC53D))
                            Text("4,9 · 5 avaliações")
                                .font(.giro(13.5, weight: .semibold))
                                .foregroundStyle(GiroColors.textSecondary)
                        }

                        Text(bikeModel)
                            .font(.giro(13, weight: .medium))
                            .foregroundStyle(GiroColors.textSecondary)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 0)
                }

                // Clean Total Earnings (Zero Boxes, Zero Lines)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Total ganho · 100% seu")
                        .font(.giro(13, weight: .semibold))
                        .foregroundStyle(GiroColors.textSecondary)

                    Text("R$ 12,00")
                        .font(.giro(36, weight: .heavy))
                        .tracking(-0.9)
                        .foregroundStyle(GiroColors.accent)
                }

                // Clean Navigable Menu (Real GIRO Icons + Native SF Symbols, Zero Boxes/Lines)
                VStack(alignment: .leading, spacing: 22) {
                    Button {
                        showEditProfile = true
                    } label: {
                        profileMenuRow(
                            assetIcon: "illo_user",
                            title: "Editar perfil",
                            subtitle: "Foto, nome exibido e bicicleta"
                        )
                    }
                    .buttonStyle(GiroScaleButtonStyle())

                    Button {
                        showChangePassword = true
                    } label: {
                        profileMenuRow(
                            assetIcon: "illo_shield",
                            title: "Alterar senha",
                            subtitle: "Atualize sua senha de acesso"
                        )
                    }
                    .buttonStyle(GiroScaleButtonStyle())

                    Button {
                        auth.logout()
                    } label: {
                        profileSystemRow(
                            systemImage: "rectangle.portrait.and.arrow.right",
                            title: "Sair da conta",
                            subtitle: "Encerrar sessão neste dispositivo",
                            isDanger: false
                        )
                    }
                    .buttonStyle(GiroScaleButtonStyle())

                    Button {
                        showDeleteConfirm = true
                    } label: {
                        profileSystemRow(
                            systemImage: "trash.fill",
                            title: "Excluir conta",
                            subtitle: "Remove seus dados deste dispositivo",
                            isDanger: true
                        )
                    }
                    .buttonStyle(GiroScaleButtonStyle())
                }
                .padding(.top, 4)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 36)
        }
        .background(GiroColors.background.ignoresSafeArea())
        .onAppear {
            loadSavedAvatar()
        }
        .onChange(of: selectedPhotoItem) { _, newItem in
            guard let newItem else { return }
            Task {
                if let data = try? await newItem.loadTransferable(type: Data.self),
                   let uiImage = UIImage(data: data) {
                    let compressed = uiImage.jpegData(compressionQuality: 0.78)
                    if let compressed {
                        UserDefaults.standard.set(compressed, forKey: photoStorageKey)
                    }
                    await MainActor.run {
                        profileImage = uiImage
                    }
                }
            }
        }
        .sheet(isPresented: $showEditProfile) {
            DriverEditProfileSheet(profileImage: $profileImage, photoStorageKey: photoStorageKey)
                .environmentObject(auth)
                .preferredColorScheme(.dark)
        }
        .sheet(isPresented: $showChangePassword) {
            DriverChangePasswordSheet()
                .environmentObject(auth)
                .preferredColorScheme(.dark)
        }
        .alert("Excluir sua conta?", isPresented: $showDeleteConfirm) {
            Button("Cancelar", role: .cancel) {}
            Button("Excluir conta", role: .destructive) {
                UserDefaults.standard.removeObject(forKey: photoStorageKey)
                UserDefaults.standard.removeObject(forKey: "giro_driver_bike_model_v1")
                auth.deleteCurrentAccount()
            }
        } message: {
            Text("Essa ação remove seu perfil, foto e dados salvos neste dispositivo.")
        }
    }

    private func loadSavedAvatar() {
        if let data = UserDefaults.standard.data(forKey: photoStorageKey),
           let uiImage = UIImage(data: data) {
            profileImage = uiImage
        }
    }

    private func profileMenuRow(assetIcon: String, title: String, subtitle: String) -> some View {
        HStack(spacing: 14) {
            Image(assetIcon)
                .resizable()
                .scaledToFit()
                .frame(width: 34, height: 34)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.giro(16, weight: .bold))
                    .foregroundStyle(GiroColors.textPrimary)
                Text(subtitle)
                    .font(.giro(13, weight: .regular))
                    .foregroundStyle(GiroColors.textSecondary)
            }

            Spacer()

            Image(systemName: "chevron.right")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(GiroColors.textSecondary.opacity(0.65))
        }
        .contentShape(Rectangle())
    }

    private func profileSystemRow(systemImage: String, title: String, subtitle: String, isDanger: Bool) -> some View {
        HStack(spacing: 14) {
            Image(systemName: systemImage)
                .symbolRenderingMode(.hierarchical)
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(isDanger ? GiroColors.danger : GiroColors.textPrimary)
                .frame(width: 34, height: 34)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.giro(16, weight: .bold))
                    .foregroundStyle(isDanger ? GiroColors.danger : GiroColors.textPrimary)
                Text(subtitle)
                    .font(.giro(13, weight: .regular))
                    .foregroundStyle(GiroColors.textSecondary)
            }

            Spacer()

            Image(systemName: "chevron.right")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(GiroColors.textSecondary.opacity(0.65))
        }
        .contentShape(Rectangle())
    }
}

// MARK: - Edit Profile Sheet (Photo + Name + Bike)
private struct DriverEditProfileSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var auth: AuthFlowViewModel

    @Binding var profileImage: UIImage?
    let photoStorageKey: String

    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var name = ""
    @State private var bike = ""

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 22) {
                HStack {
                    GiroBackButton { dismiss() }
                    Spacer()
                }
                .padding(.top, 12)

                Text("Editar perfil")
                    .font(.giro(26, weight: .heavy))
                    .tracking(-0.5)
                    .foregroundStyle(GiroColors.textPrimary)

                PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                    HStack(spacing: 14) {
                        ZStack(alignment: .bottomTrailing) {
                            if let profileImage {
                                Image(uiImage: profileImage)
                                    .resizable()
                                    .scaledToFill()
                                    .frame(width: 68, height: 68)
                                    .clipShape(Circle())
                            } else {
                                Image("illo_user")
                                    .resizable()
                                    .scaledToFit()
                                    .frame(width: 68, height: 68)
                                    .background(GiroColors.surface)
                                    .clipShape(Circle())
                            }

                            Image(systemName: "camera.fill")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(GiroColors.background)
                                .frame(width: 24, height: 24)
                                .background(GiroColors.accent)
                                .clipShape(Circle())
                                .overlay(Circle().stroke(GiroColors.background, lineWidth: 2))
                        }

                        Text("Alterar foto de perfil")
                            .font(.giro(15, weight: .semibold))
                            .foregroundStyle(GiroColors.accent)
                    }
                }

                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Nome exibido")
                            .font(.giro(13, weight: .semibold))
                            .foregroundStyle(GiroColors.textSecondary)
                        GiroSingleTextField(placeholder: "Seu nome", text: $name, autocapitalization: .words) {}
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text("Bicicleta")
                            .font(.giro(13, weight: .semibold))
                            .foregroundStyle(GiroColors.textSecondary)
                        GiroSingleTextField(placeholder: "Ex.: Bicicleta urbana aro 29", text: $bike) {}
                    }
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
        }
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom) {
            GiroPrimaryButton(title: "Salvar alterações", systemImage: nil) {
                let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
                let cleanBike = bike.trimmingCharacters(in: .whitespacesAndNewlines)
                if !cleanName.isEmpty {
                    auth.updateCurrentName(cleanName)
                }
                if !cleanBike.isEmpty {
                    UserDefaults.standard.set(cleanBike, forKey: "giro_driver_bike_model_v1")
                }
                dismiss()
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 12)
            .background(GiroColors.background.opacity(0.95))
        }
        .background(GiroColors.background.ignoresSafeArea())
        .dismissKeyboardOnTap()
        .onAppear {
            name = auth.authenticatedAccount?.name ?? "Mateus Silva"
            bike = UserDefaults.standard.string(forKey: "giro_driver_bike_model_v1") ?? "Bicicleta urbana"
        }
        .onChange(of: selectedPhotoItem) { _, newItem in
            guard let newItem else { return }
            Task {
                if let data = try? await newItem.loadTransferable(type: Data.self),
                   let uiImage = UIImage(data: data) {
                    if let compressed = uiImage.jpegData(compressionQuality: 0.78) {
                        UserDefaults.standard.set(compressed, forKey: photoStorageKey)
                    }
                    await MainActor.run {
                        profileImage = uiImage
                    }
                }
            }
        }
    }
}

// MARK: - Change Password Sheet (Current + New + Confirm)
private struct DriverChangePasswordSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var auth: AuthFlowViewModel

    @State private var currentPass = ""
    @State private var newPass = ""
    @State private var confirmPass = ""
    @State private var errorText: String?

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 22) {
                HStack {
                    GiroBackButton { dismiss() }
                    Spacer()
                }
                .padding(.top, 12)

                Text("Alterar senha")
                    .font(.giro(26, weight: .heavy))
                    .tracking(-0.5)
                    .foregroundStyle(GiroColors.textPrimary)

                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Senha atual")
                            .font(.giro(13, weight: .semibold))
                            .foregroundStyle(GiroColors.textSecondary)
                        GiroSingleSecureField(placeholder: "Digite sua senha atual", text: $currentPass) {}
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text("Nova senha")
                            .font(.giro(13, weight: .semibold))
                            .foregroundStyle(GiroColors.textSecondary)
                        GiroSingleSecureField(placeholder: "Mínimo 8 caracteres", text: $newPass) {}
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text("Confirmar nova senha")
                            .font(.giro(13, weight: .semibold))
                            .foregroundStyle(GiroColors.textSecondary)
                        GiroSingleSecureField(placeholder: "Repita a nova senha", text: $confirmPass) {}
                    }
                }

                if let errorText {
                    Text(errorText)
                        .font(.giro(13, weight: .semibold))
                        .foregroundStyle(GiroColors.danger)
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
        }
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom) {
            GiroPrimaryButton(title: "Atualizar senha", systemImage: nil) {
                guard newPass == confirmPass else {
                    errorText = "A confirmação não confere com a nova senha."
                    return
                }
                if let err = auth.updateCurrentPassword(current: currentPass, next: newPass) {
                    errorText = err
                } else {
                    dismiss()
                }
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 12)
            .background(GiroColors.background.opacity(0.95))
        }
        .background(GiroColors.background.ignoresSafeArea())
        .dismissKeyboardOnTap()
    }
}

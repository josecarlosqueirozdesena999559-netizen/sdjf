import SwiftUI
import PhotosUI
import UIKit

struct StoreProfileView: View {
    @EnvironmentObject private var auth: AuthFlowViewModel
    @ObservedObject var storeVM: StoreDeliveryViewModel

    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var storeImage: UIImage?
    @State private var showEditStore = false
    @State private var showChangePassword = false
    @State private var showDeleteConfirm = false

    private let photoStorageKey = "giro_store_avatar_jpeg_v1"

    private var storeName: String {
        auth.authenticatedAccount?.storeName ?? "Minha Loja"
    }

    private var ownerName: String {
        auth.authenticatedAccount?.name ?? "Responsável"
    }

    private var storeAddress: String {
        auth.authenticatedAccount?.storeAddress ?? "Endereço da loja"
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 28) {
                Text("Perfil")
                    .font(.giro(30, weight: .heavy))
                    .tracking(-0.7)
                    .foregroundStyle(GiroColors.textPrimary)
                    .padding(.top, 14)

                // Clean Store Header (Photo + Name + Address, Zero Boxes/Lines)
                HStack(spacing: 18) {
                    PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                        ZStack(alignment: .bottomTrailing) {
                            if let storeImage {
                                Image(uiImage: storeImage)
                                    .resizable()
                                    .scaledToFill()
                                    .frame(width: 78, height: 78)
                                    .clipShape(Circle())
                            } else {
                                Image("illo_store")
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
                        Text(storeName)
                            .font(.giro(21, weight: .heavy))
                            .foregroundStyle(GiroColors.textPrimary)
                            .lineLimit(2)
                            .minimumScaleFactor(0.85)

                        Text("Resp.: \(ownerName)")
                            .font(.giro(13.5, weight: .medium))
                            .foregroundStyle(GiroColors.textSecondary)
                            .lineLimit(1)

                        Text(storeAddress)
                            .font(.giro(13, weight: .regular))
                            .foregroundStyle(GiroColors.textSecondary)
                            .lineLimit(2)
                    }
                    Spacer(minLength: 0)
                }

                // Clean Summary (Zero Boxes/Lines)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Entregas realizadas pela loja")
                        .font(.giro(13, weight: .semibold))
                        .foregroundStyle(GiroColors.textSecondary)

                    Text("\(storeVM.completedDeliveries.count)")
                        .font(.giro(34, weight: .heavy))
                        .tracking(-0.8)
                        .foregroundStyle(GiroColors.accent)
                }

                // Clean Menu Rows (Real GIRO Icons + Native SF Symbols)
                VStack(alignment: .leading, spacing: 22) {
                    Button {
                        showEditStore = true
                    } label: {
                        menuAssetRow(
                            assetIcon: "illo_store",
                            title: "Editar perfil",
                            subtitle: "Foto, nome, responsável e endereço"
                        )
                    }
                    .buttonStyle(GiroScaleButtonStyle())

                    Button {
                        showChangePassword = true
                    } label: {
                        menuAssetRow(
                            assetIcon: "illo_shield",
                            title: "Alterar senha",
                            subtitle: "Atualize sua senha de acesso"
                        )
                    }
                    .buttonStyle(GiroScaleButtonStyle())

                    Button {
                        auth.logout()
                    } label: {
                        menuSystemRow(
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
                        menuSystemRow(
                            systemImage: "trash.fill",
                            title: "Excluir conta",
                            subtitle: "Remove os dados da loja deste dispositivo",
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
            if let data = UserDefaults.standard.data(forKey: photoStorageKey),
               let uiImage = UIImage(data: data) {
                storeImage = uiImage
            }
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
                        storeImage = uiImage
                    }
                }
            }
        }
        .sheet(isPresented: $showEditStore) {
            StoreEditProfileSheet(storeImage: $storeImage, photoStorageKey: photoStorageKey)
                .environmentObject(auth)
                .preferredColorScheme(.dark)
        }
        .sheet(isPresented: $showChangePassword) {
            StoreChangePasswordSheet()
                .environmentObject(auth)
                .preferredColorScheme(.dark)
        }
        .alert("Excluir conta da loja?", isPresented: $showDeleteConfirm) {
            Button("Cancelar", role: .cancel) {}
            Button("Excluir conta", role: .destructive) {
                UserDefaults.standard.removeObject(forKey: photoStorageKey)
                auth.deleteCurrentAccount()
            }
        } message: {
            Text("Essa ação remove o perfil da loja e os dados salvos neste dispositivo.")
        }
    }

    private func menuAssetRow(assetIcon: String, title: String, subtitle: String) -> some View {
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

    private func menuSystemRow(systemImage: String, title: String, subtitle: String, isDanger: Bool) -> some View {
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

private struct StoreEditProfileSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var auth: AuthFlowViewModel

    @Binding var storeImage: UIImage?
    let photoStorageKey: String

    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var storeName = ""
    @State private var ownerName = ""
    @State private var address = ""

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 20) {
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
                            if let storeImage {
                                Image(uiImage: storeImage)
                                    .resizable()
                                    .scaledToFill()
                                    .frame(width: 68, height: 68)
                                    .clipShape(Circle())
                            } else {
                                Image("illo_store")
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

                        Text("Alterar foto da loja")
                            .font(.giro(15, weight: .semibold))
                            .foregroundStyle(GiroColors.accent)
                    }
                }

                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Nome da loja")
                            .font(.giro(13, weight: .semibold))
                            .foregroundStyle(GiroColors.textSecondary)
                        GiroSingleTextField(placeholder: "Nome da loja", text: $storeName, autocapitalization: .words) {}
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text("Responsável")
                            .font(.giro(13, weight: .semibold))
                            .foregroundStyle(GiroColors.textSecondary)
                        GiroSingleTextField(placeholder: "Nome do responsável", text: $ownerName, autocapitalization: .words) {}
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text("Endereço de retirada")
                            .font(.giro(13, weight: .semibold))
                            .foregroundStyle(GiroColors.textSecondary)
                        GiroSingleTextField(placeholder: "Rua, número e bairro", text: $address, autocapitalization: .words) {}
                    }
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
        }
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom) {
            GiroPrimaryButton(title: "Salvar alterações", systemImage: nil) {
                auth.updateStoreProfile(
                    storeName: storeName.trimmingCharacters(in: .whitespacesAndNewlines),
                    ownerName: ownerName.trimmingCharacters(in: .whitespacesAndNewlines),
                    address: address.trimmingCharacters(in: .whitespacesAndNewlines)
                )
                dismiss()
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 12)
            .background(GiroColors.background.opacity(0.95))
        }
        .background(GiroColors.background.ignoresSafeArea())
        .dismissKeyboardOnTap()
        .onAppear {
            storeName = auth.authenticatedAccount?.storeName ?? "Minha Loja"
            ownerName = auth.authenticatedAccount?.name ?? "Responsável"
            address = auth.authenticatedAccount?.storeAddress ?? ""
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
                        storeImage = uiImage
                    }
                }
            }
        }
    }
}

private struct StoreChangePasswordSheet: View {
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

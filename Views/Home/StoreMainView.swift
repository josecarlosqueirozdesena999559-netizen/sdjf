import SwiftUI
import UIKit

enum StoreTab: String, CaseIterable {
    case inicio = "Início"
    case entregas = "Entregas"

    var systemImage: String {
        switch self {
        case .inicio: return "map.fill"
        case .entregas: return "shippingbox.fill"
        }
    }
}

struct StoreMainView: View {
    @EnvironmentObject private var auth: AuthFlowViewModel
    @EnvironmentObject private var permissions: PermissionsManager

    @State private var selectedTab: StoreTab = .inicio
    @State private var isComposing = false
    @State private var clientName = ""
    @State private var clientWhatsapp = ""
    @State private var dropoffAddress = ""
    @State private var paymentMethod = "Pix"
    @State private var isSearchingCyclist = false

    private var storeName: String {
        auth.authenticatedAccount?.storeName ?? "Minha Loja"
    }

    private var storeAddress: String {
        auth.authenticatedAccount?.storeAddress ?? "Sua loja no mapa GIRO"
    }

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                switch selectedTab {
                case .inicio:
                    storeMapTab
                case .entregas:
                    GiroColors.background.ignoresSafeArea()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            // Clean Native Bottom Tab Bar (Início + Entregas)
            HStack(spacing: 0) {
                ForEach(StoreTab.allCases, id: \.self) { tab in
                    Button {
                        GiroKeyboard.dismiss()
                        selectedTab = tab
                    } label: {
                        VStack(spacing: 4) {
                            Image(systemName: tab.systemImage)
                                .symbolRenderingMode(.hierarchical)
                                .font(.system(size: 21, weight: .medium))
                                .symbolEffect(.bounce, value: selectedTab == tab)
                            Text(tab.rawValue)
                                .font(.giro(11, weight: .semibold))
                        }
                        .foregroundStyle(selectedTab == tab ? GiroColors.accent : GiroColors.textSecondary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 60)
                    }
                }
            }
            .background(Color(hex: 0x0B0E0B))
            .overlay(alignment: .top) {
                Rectangle()
                    .fill(GiroColors.hairline)
                    .frame(height: 1)
            }
        }
        .background(GiroColors.background.ignoresSafeArea())
    }

    private var storeMapTab: some View {
        ZStack(alignment: .bottom) {
            GiroMapboxView(
                coordinate: permissions.userCoordinate,
                interactive: true
            )
            .ignoresSafeArea(edges: .top)
            .dismissKeyboardOnTap()

            // Top Floating Bar
            VStack {
                HStack(spacing: 10) {
                    HStack(spacing: 8) {
                        Image("giro_logo")
                            .resizable()
                            .scaledToFit()
                            .frame(height: 15)

                        Rectangle()
                            .fill(GiroColors.borderStrong)
                            .frame(width: 1, height: 14)

                        Text(storeName)
                            .font(.giro(13, weight: .bold))
                            .foregroundStyle(GiroColors.textPrimary)
                            .lineLimit(1)
                    }
                    .padding(.horizontal, 14)
                    .frame(height: 40)
                    .background(GiroColors.background.opacity(0.88))
                    .clipShape(Capsule())
                    .overlay(Capsule().stroke(GiroColors.borderStrong, lineWidth: 1))

                    Spacer()

                    HStack(spacing: 6) {
                        Circle()
                            .fill(GiroColors.accent)
                            .frame(width: 8, height: 8)
                        Text("3 bikes")
                            .font(.giro(12.5, weight: .semibold))
                            .foregroundStyle(GiroColors.textPrimary)
                    }
                    .padding(.horizontal, 12)
                    .frame(height: 40)
                    .background(GiroColors.background.opacity(0.88))
                    .clipShape(Capsule())
                    .overlay(Capsule().stroke(GiroColors.borderStrong, lineWidth: 1))

                    Button {
                        auth.logout()
                    } label: {
                        Image(systemName: "rectangle.portrait.and.arrow.right")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(GiroColors.textPrimary)
                            .frame(width: 40, height: 40)
                            .background(GiroColors.background.opacity(0.88))
                            .clipShape(Circle())
                            .overlay(Circle().stroke(GiroColors.borderStrong, lineWidth: 1))
                    }
                }
                .padding(.horizontal, 14)
                .padding(.top, 10)

                Spacer()
            }

            // Floating Uber-style Bottom Sheet
            VStack(alignment: .leading, spacing: 14) {
                Capsule()
                    .fill(Color.white.opacity(0.18))
                    .frame(width: 38, height: 4)
                    .frame(maxWidth: .infinity)

                if isSearchingCyclist {
                    VStack(alignment: .leading, spacing: 12) {
                        ProgressView()
                            .tint(GiroColors.accent)

                        Text("Procurando ciclista próximo...")
                            .font(.giro(18, weight: .heavy))
                            .foregroundStyle(GiroColors.textPrimary)

                        Text("Enviando corrida para as bikes mais próximas da loja.")
                            .font(.giro(13.5, weight: .regular))
                            .foregroundStyle(GiroColors.textSecondary)

                        GiroSecondaryButton(title: "Cancelar busca") {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                                isSearchingCyclist = false
                            }
                        }
                    }
                } else if isComposing {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 12) {
                            GiroBackButton {
                                withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                                    isComposing = false
                                }
                            }
                            Text("Nova entrega")
                                .font(.giro(18, weight: .heavy))
                                .foregroundStyle(GiroColors.textPrimary)
                        }

                        storeComposeField(icon: "person.fill", placeholder: "Nome da cliente", text: $clientName)
                        storeComposeField(icon: "phone.fill", placeholder: "WhatsApp da cliente", text: $clientWhatsapp, keyboard: .phonePad)
                        storeComposeField(icon: "mappin.and.ellipse", placeholder: "Endereço da cliente", text: $dropoffAddress)

                        HStack(spacing: 8) {
                            ForEach(["Pix", "Dinheiro"], id: \.self) { method in
                                Button {
                                    paymentMethod = method
                                } label: {
                                    Text(method)
                                        .font(.giro(13, weight: .semibold))
                                        .foregroundStyle(paymentMethod == method ? GiroColors.background : GiroColors.textSecondary)
                                        .padding(.horizontal, 14)
                                        .frame(height: 34)
                                        .background(paymentMethod == method ? GiroColors.accent : GiroColors.surface)
                                        .clipShape(Capsule())
                                }
                            }
                            Spacer()
                        }

                        GiroPrimaryButton(
                            title: "Chamar ciclista",
                            systemImage: "arrow.right",
                            isDisabled: clientName.trimmingCharacters(in: .whitespaces).isEmpty || dropoffAddress.trimmingCharacters(in: .whitespaces).isEmpty
                        ) {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                                isSearchingCyclist = true
                            }
                        }
                    }
                } else {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 8) {
                            Circle()
                                .fill(GiroColors.accent)
                                .frame(width: 8, height: 8)
                            Text(storeAddress)
                                .font(.giro(13, weight: .medium))
                                .foregroundStyle(GiroColors.textSecondary)
                                .lineLimit(1)
                        }

                        Button {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                                isComposing = true
                            }
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: "magnifyingglass")
                                    .font(.system(size: 17, weight: .bold))
                                    .foregroundStyle(GiroColors.accent)

                                Text("Para onde vai a entrega?")
                                    .font(.giro(16, weight: .bold))
                                    .foregroundStyle(GiroColors.textPrimary)

                                Spacer()

                                Text("Agora")
                                    .font(.giro(12, weight: .semibold))
                                    .foregroundStyle(GiroColors.textSecondary)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .background(GiroColors.background)
                                    .clipShape(Capsule())
                            }
                            .padding(.horizontal, 16)
                            .frame(height: 54)
                            .background(GiroColors.surface)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .stroke(GiroColors.borderStrong, lineWidth: 1)
                            )
                        }
                        .buttonStyle(GiroScaleButtonStyle())
                    }
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 10)
            .padding(.bottom, 18)
            .background(Color(hex: 0x0E110E).opacity(0.96))
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .stroke(GiroColors.borderStrong, lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.6), radius: 24, y: 8)
            .padding(.horizontal, 12)
            .padding(.bottom, 14)
        }
    }

    private func storeComposeField(
        icon: String,
        placeholder: String,
        text: Binding<String>,
        keyboard: UIKeyboardType = .default
    ) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(GiroColors.textSecondary)
                .frame(width: 18)

            TextField(
                "",
                text: text,
                prompt: Text(placeholder).foregroundStyle(GiroColors.textSecondary.opacity(0.65))
            )
            .font(.giro(15, weight: .medium))
            .foregroundStyle(GiroColors.textPrimary)
            .tint(GiroColors.accent)
            .keyboardType(keyboard)
        }
        .padding(.horizontal, 14)
        .frame(height: 46)
        .background(GiroColors.surface)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(GiroColors.hairline, lineWidth: 1)
        )
    }
}

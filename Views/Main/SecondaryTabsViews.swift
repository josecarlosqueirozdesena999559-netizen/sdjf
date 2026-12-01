import SwiftUI

// MARK: - Aba Opções
struct OptionsGridView: View {
    @EnvironmentObject var store: EntregasStore

    private let items: [(title: String, subtitle: String, icon: String, transport: TransportType)] = [
        ("Entrega Bike", "Até 8kg · Bicicleta", "bicycle", .bicycle),
        ("Entrega Moto", "Até 20kg · Rápida", "motorcycle", .moto),
        ("Lojas Parceiras", "Compre e receba", "storefront", .bicycle),
        ("Documentos", "Envelopes lacrados", "doc.text.fill", .bicycle),
        ("Pacotes", "Caixas e volumes", "cube.box.fill", .moto),
        ("Agendar", "Escolha o horário", "calendar.badge.clock", .bicycle)
    ]

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                Text("Opções")
                    .font(.el(28, weight: .bold))
                    .foregroundColor(ELColors.ink)
                    .padding(.top, 16)

                Text("Escolha um serviço do EntregaLeve")
                    .font(.el(14, weight: .regular))
                    .foregroundColor(ELColors.muted)

                LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                    ForEach(items, id: \.title) { item in
                        Button {
                            store.selectedTransportChoice = item.transport
                            store.showPlanDeliverySheet = true
                        } label: {
                            VStack(alignment: .leading, spacing: 10) {
                                Image(systemName: item.icon)
                                    .font(.system(size: 24, weight: .medium))
                                    .foregroundColor(ELColors.graphite900)
                                    .frame(width: 46, height: 46)
                                    .background(ELColors.surfaceSoft)
                                    .clipShape(RoundedRectangle(cornerRadius: 12))

                                Text(item.title)
                                    .font(.el(15, weight: .bold))
                                    .foregroundColor(ELColors.ink)

                                Text(item.subtitle)
                                    .font(.el(12, weight: .regular))
                                    .foregroundColor(ELColors.muted)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(14)
                            .background(ELColors.canvas)
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                            .overlay(RoundedRectangle(cornerRadius: 14).stroke(ELColors.line, lineWidth: 1))
                        }
                    }
                }

                Spacer().frame(height: 96)
            }
            .padding(.horizontal, 20)
        }
        .background(ELColors.surface)
    }
}

// MARK: - Aba Atividade
struct ActivityHistoryView: View {
    @EnvironmentObject var store: EntregasStore

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                Text("Atividade")
                    .font(.el(28, weight: .bold))
                    .foregroundColor(ELColors.ink)
                    .padding(.top, 16)

                Text("Suas entregas recentes")
                    .font(.el(14, weight: .medium))
                    .foregroundColor(ELColors.muted)

                VStack(spacing: 10) {
                    ForEach(store.orders) { order in
                        HStack(spacing: 14) {
                            Image(systemName: "shippingbox.fill")
                                .font(.system(size: 20))
                                .foregroundColor(ELColors.graphite900)
                                .frame(width: 48, height: 48)
                                .background(ELColors.surfaceSoft)
                                .clipShape(RoundedRectangle(cornerRadius: 12))

                            VStack(alignment: .leading, spacing: 3) {
                                Text(order.destinationTitle)
                                    .font(.el(15, weight: .semibold))
                                    .foregroundColor(ELColors.ink)
                                    .lineLimit(1)
                                Text("\(order.tierName) · \(order.dateText)")
                                    .font(.el(12.5, weight: .regular))
                                    .foregroundColor(ELColors.muted)
                                Text(order.statusText)
                                    .font(.el(11.5, weight: .semibold))
                                    .foregroundColor(ELColors.success)
                            }

                            Spacer()

                            Text(order.priceText)
                                .font(.el(15, weight: .bold))
                                .foregroundColor(ELColors.ink)
                        }
                        .padding(14)
                        .background(ELColors.canvas)
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                        .overlay(RoundedRectangle(cornerRadius: 14).stroke(ELColors.line, lineWidth: 1))
                    }
                }

                Spacer().frame(height: 96)
            }
            .padding(.horizontal, 20)
        }
        .background(ELColors.surface)
    }
}

// MARK: - Aba Conta
struct AccountProfileView: View {
    @EnvironmentObject var store: EntregasStore

    private var displayName: String {
        let full = store.fullName.trimmingCharacters(in: .whitespaces)
        return full.isEmpty ? "Cliente EntregaLeve" : full
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                HStack(spacing: 14) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(displayName)
                            .font(.el(24, weight: .bold))
                            .foregroundColor(ELColors.ink)

                        HStack(spacing: 4) {
                            Image(systemName: "star.fill")
                                .font(.system(size: 12))
                                .foregroundColor(ELColors.graphite900)
                            Text("5,00 · EntregaLeve")
                                .font(.el(13, weight: .medium))
                                .foregroundColor(ELColors.muted)
                        }
                    }
                    Spacer()

                    ZStack {
                        Circle()
                            .fill(ELColors.surfaceSoft)
                            .frame(width: 54, height: 54)
                        Image(systemName: store.accountRole.icon)
                            .font(.system(size: 22, weight: .semibold))
                            .foregroundColor(ELColors.ink)
                    }
                }
                .padding(.top, 16)

                HStack(spacing: 10) {
                    accountQuickBox(icon: "questionmark.circle", title: "Ajuda") {
                        store.showToast("Central de ajuda EntregaLeve ativa.")
                    }
                    accountQuickBox(icon: "creditcard", title: "Pagamento") {
                        store.showToast("Método padrão: \(store.selectedPayment.rawValue)")
                    }
                    accountQuickBox(icon: "shippingbox", title: "Atividade") {
                        store.selectedTab = .activity
                    }
                }

                VStack(spacing: 0) {
                    Menu {
                        ForEach(AccountRole.allCases, id: \.rawValue) { role in
                            Button(role.rawValue) {
                                store.accountRole = role
                                store.selectedTab = .home
                            }
                        }
                    } label: {
                        HStack(spacing: 14) {
                            Image(systemName: "arrow.triangle.2.circlepath")
                                .font(.system(size: 17))
                                .foregroundColor(ELColors.ink)
                                .frame(width: 24)
                            Text("Modo atual: \(store.accountRole.rawValue)")
                                .font(.el(14.5, weight: .medium))
                                .foregroundColor(ELColors.ink)
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(ELColors.mutedLight)
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 15)
                    }
                    Divider().background(ELColors.lineSoft)
                    accountRow(icon: "doc.text", title: "Termos de Uso e Privacidade") {
                        store.showToast("Consulte os termos legais atualizados no app.")
                    }
                    Divider().background(ELColors.lineSoft)
                    accountRow(icon: "bell", title: "Caixa de entrada") {
                        store.showInboxSheet = true
                    }
                    Divider().background(ELColors.lineSoft)
                    accountRow(icon: "location.slash", title: "Testar tela: Nenhuma entrega disponível") {
                        store.selectDestinationAndOpenQuote(store.quickDestinations[3])
                    }
                    Divider().background(ELColors.lineSoft)
                    accountRow(icon: "arrow.left.square", title: "Sair / Reabrir telas de entrada") {
                        store.resetToLogin()
                    }
                }
                .background(ELColors.canvas)
                .clipShape(RoundedRectangle(cornerRadius: 14))
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(ELColors.line, lineWidth: 1))

                Spacer().frame(height: 96)
            }
            .padding(.horizontal, 20)
        }
        .background(ELColors.surface)
    }

    private func accountQuickBox(icon: String, title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: 20, weight: .medium))
                    .foregroundColor(ELColors.ink)
                Text(title)
                    .font(.el(13, weight: .semibold))
                    .foregroundColor(ELColors.ink)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 76)
            .background(ELColors.surfaceSoft)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(ELColors.lineSoft, lineWidth: 1))
        }
    }

    private func accountRow(icon: String, title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: icon)
                    .font(.system(size: 17))
                    .foregroundColor(ELColors.ink)
                    .frame(width: 24)
                Text(title)
                    .font(.el(14.5, weight: .medium))
                    .foregroundColor(ELColors.ink)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(ELColors.mutedLight)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 15)
        }
    }
}

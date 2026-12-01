import SwiftUI

struct HomeDeliveryView: View {
    @EnvironmentObject var store: EntregasStore

    var body: some View {
        switch store.accountRole {
        case .driver:
            DriverHomeView()
        case .merchant:
            MerchantHomeView()
        case .user:
            userHomeBody
        }
    }

    private var userHomeBody: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {
                // Topo: Localização real (nome da rua + ícone limpo) | Caixa de entrada
                HStack(spacing: 10) {
                    Button {
                        store.requestCurrentLocation()
                    } label: {
                        HStack(spacing: 8) {
                            CleanLocationPinIcon(size: 16, inverted: true)
                            Text(store.currentStreetName)
                                .font(.el(13.5, weight: .semibold))
                                .foregroundColor(ELColors.ink)
                                .lineLimit(1)
                        }
                    }

                    Spacer()

                    Button {
                        store.showInboxSheet = true
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "bell")
                                .font(.system(size: 15, weight: .medium))
                                .foregroundColor(ELColors.ink)
                            Text("Caixa de entrada")
                                .font(.el(13, weight: .medium))
                                .foregroundColor(ELColors.ink)
                                .lineLimit(1)
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)

                // Solicitação de localização caso ainda não autorizada
                if store.needsLocationPermission {
                    Button {
                        store.requestCurrentLocation()
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "location.circle.fill")
                                .font(.system(size: 16))
                            Text("Permitir localização para puxar seu endereço real")
                                .font(.el(12.5, weight: .semibold))
                            Spacer()
                            Text("Ativar")
                                .font(.el(12, weight: .bold))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 4)
                                .background(ELColors.graphite950)
                                .foregroundColor(.white)
                                .clipShape(Capsule())
                        }
                        .foregroundColor(ELColors.ink)
                        .padding(10)
                        .background(ELColors.surfaceSoft)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(ELColors.line, lineWidth: 1))
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 12)
                }

                // Barra principal limpa: "Enviar para aonde?" (sem "Mais tarde" e sem abas Lojistas/Motoristas)
                Button {
                    store.showPlanDeliverySheet = true
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundColor(ELColors.ink)
                        Text("Enviar para aonde?")
                            .font(.el(16.5, weight: .semibold))
                            .foregroundColor(ELColors.muted)
                            .lineLimit(1)
                        Spacer()
                        Image(systemName: "arrow.right")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(ELColors.ink)
                    }
                    .padding(.horizontal, 18)
                    .frame(height: 54)
                    .background(ELColors.surfaceSoft)
                    .clipShape(Capsule())
                    .overlay(Capsule().stroke(ELColors.line, lineWidth: 1))
                }
                .padding(.horizontal, 20)
                .padding(.top, 18)

                // Seção "Para você": Lojas parceiras e pessoas que usam o app (vitrine — clicar não abre nada)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Para você · Parceiros no app")
                        .font(.el(19, weight: .bold))
                        .foregroundColor(ELColors.ink)
                    Text("Lojas e pessoas que também usam o Entrega Leve para entregas")
                        .font(.el(12.5, weight: .regular))
                        .foregroundColor(ELColors.muted)
                }
                .padding(.horizontal, 20)
                .padding(.top, 22)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .top, spacing: 14) {
                        ForEach(Array(store.partnerStores.enumerated()), id: \.element.id) { idx, partner in
                            VStack(spacing: 8) {
                                ZStack(alignment: .top) {
                                    Circle()
                                        .fill(ELColors.surfaceSoft)
                                        .frame(width: 74, height: 74)
                                        .overlay(
                                            Image(idx % 2 == 0 ? "BannerParcel" : "BannerHandoff")
                                                .resizable()
                                                .scaledToFill()
                                                .frame(width: 74, height: 74)
                                                .clipShape(Circle())
                                                .opacity(0.22)
                                        )
                                        .overlay(
                                            Image(systemName: partner.icon)
                                                .font(.system(size: 24, weight: .medium))
                                                .foregroundColor(ELColors.ink)
                                        )
                                        .overlay(Circle().stroke(ELColors.line, lineWidth: 1))

                                    if idx == 0 {
                                        Text("Parceiro")
                                            .font(.el(9.5, weight: .bold))
                                            .foregroundColor(.white)
                                            .padding(.horizontal, 7)
                                            .padding(.vertical, 2.5)
                                            .background(ELColors.graphite950)
                                            .clipShape(Capsule())
                                            .offset(y: -7)
                                    }
                                }

                                Text(partner.name)
                                    .font(.el(12.5, weight: .medium))
                                    .foregroundColor(ELColors.ink)
                                    .lineLimit(1)
                                    .frame(width: 78)
                            }
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 14)
                }

                // Banners com rolagem horizontal (usando imagens do site)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 14) {
                        bannerCard(
                            title: "Compre na loja?\nMande entregar",
                            buttonTitle: "Pedir agora",
                            imageName: "BannerParcel",
                            dark: true
                        ) {
                            store.showPlanDeliverySheet = true
                        }

                        bannerCard(
                            title: "Entrega de Bike\nMais econômico",
                            buttonTitle: "Chamar bike",
                            imageName: "BannerRider",
                            dark: false
                        ) {
                            store.selectedTransportChoice = .bicycle
                            store.showPlanDeliverySheet = true
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 22)
                }

                Spacer().frame(height: 96)
            }
            .frame(maxWidth: 640)
            .frame(maxWidth: .infinity)
        }
        .background(ELColors.surface)
        .onAppear {
            store.requestCurrentLocation()
        }
    }

    private func bannerCard(title: String, buttonTitle: String, imageName: String, dark: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 14) {
                    Text(title)
                        .font(.el(19, weight: .bold))
                        .foregroundColor(dark ? .white : ELColors.ink)
                        .multilineTextAlignment(.leading)
                        .lineSpacing(2)

                    Text(buttonTitle)
                        .font(.el(13.5, weight: .semibold))
                        .foregroundColor(dark ? ELColors.ink : .white)
                        .padding(.horizontal, 16)
                        .frame(height: 36)
                        .background(dark ? Color.white : ELColors.graphite950)
                        .clipShape(Capsule())
                }
                .padding(.leading, 18)
                .padding(.vertical, 16)

                Spacer()

                Image(imageName)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 118, height: 150)
                    .clipped()
            }
            .frame(width: 306, height: 150)
            .background(dark ? ELColors.graphite950 : ELColors.surfaceSoft)
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .stroke(dark ? Color.clear : ELColors.line, lineWidth: 1)
            )
        }
    }
}

// MARK: - Tela do Lojista (Despachar entregas para clientes)
struct MerchantHomeView: View {
    @EnvironmentObject var store: EntregasStore

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                HStack(spacing: 12) {
                    Image(systemName: "storefront")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundColor(.white)
                        .frame(width: 42, height: 42)
                        .background(ELColors.graphite950)
                        .clipShape(Circle())

                    VStack(alignment: .leading, spacing: 2) {
                        Text("Modo Lojista")
                            .font(.el(18, weight: .bold))
                            .foregroundColor(ELColors.ink)
                        Text(store.currentStreetName)
                            .font(.el(12.5, weight: .regular))
                            .foregroundColor(ELColors.muted)
                            .lineLimit(1)
                    }
                    Spacer()
                }
                .padding(.top, 14)

                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Envios hoje")
                            .font(.el(12, weight: .medium))
                            .foregroundColor(ELColors.mutedLight)
                        Text("\(store.orders.count)")
                            .font(.el(24, weight: .bold))
                            .foregroundColor(.white)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 4) {
                        Text("Parceiros ativos")
                            .font(.el(12, weight: .medium))
                            .foregroundColor(ELColors.mutedLight)
                        Text("\(store.partnerStores.count)")
                            .font(.el(24, weight: .bold))
                            .foregroundColor(.white)
                    }
                }
                .padding(18)
                .background(ELColors.graphite950)
                .clipShape(RoundedRectangle(cornerRadius: 14))

                Button {
                    store.showPlanDeliverySheet = true
                } label: {
                    HStack {
                        Image(systemName: "bicycle")
                            .font(.system(size: 18, weight: .semibold))
                        Text("Enviar pedido para cliente")
                            .font(.el(16, weight: .bold))
                        Spacer()
                        Image(systemName: "arrow.right")
                            .font(.system(size: 15, weight: .semibold))
                    }
                    .foregroundColor(.white)
                    .padding(.horizontal, 20)
                    .frame(height: 54)
                    .background(ELColors.graphite950)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                }

                Text("Últimos envios da loja")
                    .font(.el(16, weight: .bold))
                    .foregroundColor(ELColors.ink)

                ForEach(store.orders) { order in
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(order.destinationTitle)
                                .font(.el(14.5, weight: .semibold))
                                .foregroundColor(ELColors.ink)
                            Text("\(order.tierName) · \(order.statusText)")
                                .font(.el(12.5, weight: .regular))
                                .foregroundColor(ELColors.muted)
                        }
                        Spacer()
                        Text(order.priceText)
                            .font(.el(15, weight: .bold))
                            .foregroundColor(ELColors.ink)
                    }
                    .padding(14)
                    .background(ELColors.canvas)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(ELColors.line, lineWidth: 1))
                }

                Spacer().frame(height: 96)
            }
            .padding(.horizontal, 20)
            .frame(maxWidth: 640)
            .frame(maxWidth: .infinity)
        }
        .background(ELColors.surface)
    }
}

// MARK: - Tela do Entregador / Motorista (Bicicleta ou Moto)
struct DriverHomeView: View {
    @EnvironmentObject var store: EntregasStore

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    HStack(spacing: 10) {
                        Image(systemName: store.transportType.icon)
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundColor(.white)
                            .frame(width: 40, height: 40)
                            .background(ELColors.graphite900)
                            .clipShape(Circle())

                        VStack(alignment: .leading, spacing: 2) {
                            Text("Modo Entregador")
                                .font(.el(18, weight: .bold))
                                .foregroundColor(ELColors.ink)
                            Text("Veículo: \(store.transportType.rawValue)")
                                .font(.el(12.5, weight: .regular))
                                .foregroundColor(ELColors.muted)
                        }
                    }

                    Spacer()

                    Button {
                        store.driverOnline.toggle()
                    } label: {
                        HStack(spacing: 6) {
                            Circle()
                                .fill(store.driverOnline ? ELColors.ink : ELColors.mutedLight)
                                .frame(width: 8, height: 8)
                            Text(store.driverOnline ? "Online" : "Offline")
                                .font(.el(13, weight: .semibold))
                                .foregroundColor(ELColors.ink)
                        }
                        .padding(.horizontal, 12)
                        .frame(height: 36)
                        .background(ELColors.surfaceSoft)
                        .clipShape(Capsule())
                        .overlay(Capsule().stroke(ELColors.line, lineWidth: 1))
                    }
                }
                .padding(.top, 14)

                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Ganhos hoje")
                            .font(.el(12, weight: .medium))
                            .foregroundColor(ELColors.mutedLight)
                        Text("R$ 48,50")
                            .font(.el(24, weight: .bold))
                            .foregroundColor(.white)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 4) {
                        Text("Entregas")
                            .font(.el(12, weight: .medium))
                            .foregroundColor(ELColors.mutedLight)
                        Text("\(store.orders.count)")
                            .font(.el(24, weight: .bold))
                            .foregroundColor(.white)
                    }
                }
                .padding(18)
                .background(ELColors.graphite950)
                .clipShape(RoundedRectangle(cornerRadius: 14))

                Text(store.driverOnline ? "Entregas disponíveis perto de você" : "Fique Online para receber entregas")
                    .font(.el(16, weight: .bold))
                    .foregroundColor(ELColors.ink)

                if store.driverOnline {
                    VStack(spacing: 12) {
                        ForEach(store.driverJobs) { job in
                            VStack(alignment: .leading, spacing: 10) {
                                HStack {
                                    Text(job.itemLabel)
                                        .font(.el(14, weight: .bold))
                                        .foregroundColor(ELColors.ink)
                                    Spacer()
                                    Text(job.earningText)
                                        .font(.el(16, weight: .bold))
                                        .foregroundColor(ELColors.ink)
                                }

                                VStack(alignment: .leading, spacing: 4) {
                                    Text("Coleta: \(job.originAddress)")
                                        .font(.el(13, weight: .regular))
                                        .foregroundColor(ELColors.muted)
                                    Text("Entrega: \(job.destinationAddress)")
                                        .font(.el(13, weight: .medium))
                                        .foregroundColor(ELColors.ink)
                                    Text("\(job.distanceText) · Cliente: \(job.customerName)")
                                        .font(.el(12, weight: .regular))
                                        .foregroundColor(ELColors.mutedLight)
                                }

                                Button {
                                    store.acceptDriverJob(job.id)
                                } label: {
                                    Text(job.accepted ? "Entrega aceita" : "Aceitar entrega")
                                        .font(.el(14.5, weight: .semibold))
                                        .foregroundColor(.white)
                                        .frame(maxWidth: .infinity)
                                        .frame(height: 44)
                                        .background(job.accepted ? ELColors.graphite800 : ELColors.graphite900)
                                        .clipShape(RoundedRectangle(cornerRadius: 10))
                                }
                                .disabled(job.accepted)
                            }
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
            .frame(maxWidth: 640)
            .frame(maxWidth: .infinity)
        }
        .background(ELColors.surface)
    }
}

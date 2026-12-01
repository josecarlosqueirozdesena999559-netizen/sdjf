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
                                    SitePartnerAvatarView(index: idx, size: 74)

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
                                    .frame(width: 82)
                            }
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 14)
                }

                // O que entregamos no centro (padronizado com o site)
                Text("O que entregamos no centro")
                    .font(.el(18, weight: .bold))
                    .foregroundColor(ELColors.ink)
                    .padding(.horizontal, 20)
                    .padding(.top, 22)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        siteServiceCard(
                            title: "Comidas e bebidas",
                            subtitle: "Restaurantes, lanchonetes e adegas com retirada ágil.",
                            kind: 0
                        )
                        siteServiceCard(
                            title: "Roupas e lojas",
                            subtitle: "Peças do comércio local levadas direto até o cliente.",
                            kind: 1
                        )
                        siteServiceCard(
                            title: "Qualquer encomenda",
                            subtitle: "Documentos, chaves e pacotes de bike ou moto.",
                            kind: 2
                        )
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 12)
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

    private func siteServiceCard(title: String, subtitle: String, kind: Int) -> some View {
        Button {
            store.showPlanDeliverySheet = true
        } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 5) {
                    Text(title)
                        .font(.el(15.5, weight: .bold))
                        .foregroundColor(.white)
                    Text(subtitle)
                        .font(.el(12, weight: .regular))
                        .foregroundColor(Color.white.opacity(0.72))
                        .multilineTextAlignment(.leading)
                        .lineLimit(2)
                }
                Spacer(minLength: 4)
                SiteServiceArtView(kind: kind)
            }
            .padding(16)
            .frame(width: 268, height: 108)
            .background(Color(red: 0.114, green: 0.122, blue: 0.118))
            .clipShape(RoundedRectangle(cornerRadius: 16))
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

// MARK: - Tela do Lojista (Painel próprio para despachar pedidos da loja)
struct MerchantHomeView: View {
    @EnvironmentObject var store: EntregasStore
    @State private var selectedItemType: String = "Comida ou bebida"
    private let itemTypes = ["Comida ou bebida", "Roupas e acessórios", "Qualquer encomenda", "Documento"]

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                // Topo da Loja + Localização Real
                HStack(spacing: 12) {
                    ZStack {
                        Circle()
                            .fill(ELColors.graphite950)
                            .frame(width: 46, height: 46)
                        Image(systemName: "storefront.fill")
                            .font(.system(size: 19, weight: .semibold))
                            .foregroundStyle(ELSiteGradients.coral)
                    }

                    VStack(alignment: .leading, spacing: 3) {
                        Text(store.fullName.isEmpty ? "Minha Loja · Entrega Leve" : store.fullName)
                            .font(.el(18, weight: .bold))
                            .foregroundColor(ELColors.ink)
                        Button {
                            store.requestCurrentLocation()
                        } label: {
                            HStack(spacing: 5) {
                                CleanLocationPinIcon(size: 13, inverted: true)
                                Text(store.currentStreetName)
                                    .font(.el(12.5, weight: .medium))
                                    .foregroundColor(ELColors.muted)
                                    .lineLimit(1)
                            }
                        }
                    }
                    Spacer()

                    Button {
                        store.showInboxSheet = true
                    } label: {
                        Image(systemName: "bell")
                            .font(.system(size: 18, weight: .medium))
                            .foregroundColor(ELColors.ink)
                            .frame(width: 38, height: 38)
                            .background(ELColors.surfaceSoft)
                            .clipShape(Circle())
                    }
                }
                .padding(.top, 14)

                if store.needsLocationPermission {
                    Button {
                        store.requestCurrentLocation()
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "location.circle.fill")
                                .font(.system(size: 16))
                            Text("Permitir localização da loja para entregas")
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
                }

                // Card de Despacho da Loja (exclusivo do Lojista)
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        Text("Despachar novo pedido")
                            .font(.el(17, weight: .bold))
                            .foregroundColor(.white)
                        Spacer()
                        Text("Loja aberta")
                            .font(.el(11.5, weight: .semibold))
                            .foregroundColor(Color(red: 0.37, green: 0.88, blue: 0.65))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(Color.white.opacity(0.10))
                            .clipShape(Capsule())
                    }

                    Text("Retirada automática no endereço da loja e código de confirmação para o cliente.")
                        .font(.el(12.5, weight: .regular))
                        .foregroundColor(Color.white.opacity(0.75))

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(itemTypes, id: \.self) { type in
                                let active = selectedItemType == type
                                Button {
                                    selectedItemType = type
                                } label: {
                                    Text(type)
                                        .font(.el(12, weight: .semibold))
                                        .foregroundColor(active ? ELColors.ink : .white)
                                        .padding(.horizontal, 12)
                                        .frame(height: 32)
                                        .background(active ? Color.white : Color.white.opacity(0.12))
                                        .clipShape(Capsule())
                                }
                            }
                        }
                    }

                    Button {
                        store.showPlanDeliverySheet = true
                    } label: {
                        HStack {
                            Image(systemName: "mappin.and.ellipse")
                                .font(.system(size: 16, weight: .semibold))
                            Text("Informar cliente e destino")
                                .font(.el(15.5, weight: .bold))
                            Spacer()
                            Image(systemName: "arrow.right")
                                .font(.system(size: 15, weight: .semibold))
                        }
                        .foregroundColor(ELColors.ink)
                        .padding(.horizontal, 18)
                        .frame(height: 50)
                        .background(Color.white)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                }
                .padding(18)
                .background(Color(red: 0.114, green: 0.122, blue: 0.118))
                .clipShape(RoundedRectangle(cornerRadius: 16))

                // Resumo do dia do Lojista
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Pedidos enviados")
                            .font(.el(12, weight: .medium))
                            .foregroundColor(ELColors.muted)
                        Text("\(store.orders.count)")
                            .font(.el(22, weight: .bold))
                            .foregroundColor(ELColors.ink)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(14)
                    .background(ELColors.surfaceSoft)
                    .clipShape(RoundedRectangle(cornerRadius: 12))

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Veículo padrão")
                            .font(.el(12, weight: .medium))
                            .foregroundColor(ELColors.muted)
                        Text(store.selectedTransportChoice.rawValue)
                            .font(.el(18, weight: .bold))
                            .foregroundColor(ELColors.ink)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(14)
                    .background(ELColors.surfaceSoft)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                }

                Text("Pedidos despachados pela loja")
                    .font(.el(16, weight: .bold))
                    .foregroundColor(ELColors.ink)

                if store.orders.isEmpty {
                    VStack(spacing: 8) {
                        Image(systemName: "shippingbox")
                            .font(.system(size: 26))
                            .foregroundColor(ELColors.muted)
                        Text("Nenhum pedido despachado ainda")
                            .font(.el(14.5, weight: .semibold))
                            .foregroundColor(ELColors.ink)
                        Text("Toque em \"Informar cliente e destino\" acima para enviar uma entrega real.")
                            .font(.el(12.5, weight: .regular))
                            .foregroundColor(ELColors.muted)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 24)
                    .padding(.horizontal, 16)
                    .background(ELColors.surfaceSoft)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                } else {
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
                }

                Spacer().frame(height: 96)
            }
            .padding(.horizontal, 20)
            .frame(maxWidth: 640)
            .frame(maxWidth: .infinity)
        }
        .background(ELColors.surface)
        .onAppear {
            store.requestCurrentLocation()
        }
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

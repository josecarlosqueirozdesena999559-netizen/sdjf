import SwiftUI

struct HomeDeliveryView: View {
    @EnvironmentObject var store: EntregasStore

    var body: some View {
        if store.accountRole == .driver {
            DriverHomeView()
        } else {
            userHomeBody
        }
    }

    private var userHomeBody: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {
                // Topo fiel ao modelo: Localização atual (nome da rua + ícone) | Caixa de entrada
                HStack(spacing: 10) {
                    Button {
                        store.requestCurrentLocation()
                        store.showPlanDeliverySheet = true
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "mappin.and.ellipse")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundColor(ELColors.ink)
                            Text(store.currentStreetName)
                                .font(.el(13.5, weight: .semibold))
                                .foregroundColor(ELColors.ink)
                                .lineLimit(1)
                            Image(systemName: "chevron.down")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(ELColors.muted)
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

                // Abas superiores fiéis ao modelo: Lojistas | Motoristas
                HStack(spacing: 32) {
                    Spacer()
                    ForEach(HomeTopMode.allCases, id: \.rawValue) { mode in
                        let active = store.homeTopMode == mode
                        Button {
                            withAnimation(.easeInOut(duration: 0.16)) {
                                store.homeTopMode = mode
                            }
                        } label: {
                            VStack(spacing: 8) {
                                HStack(spacing: 7) {
                                    Image(systemName: mode.icon)
                                        .font(.system(size: 16, weight: .medium))
                                        .foregroundColor(active ? ELColors.ink : ELColors.muted)
                                    Text(mode.rawValue)
                                        .font(.el(16, weight: active ? .bold : .medium))
                                        .foregroundColor(active ? ELColors.ink : ELColors.muted)
                                }
                                Rectangle()
                                    .fill(active ? ELColors.ink : Color.clear)
                                    .frame(height: 2.5)
                            }
                        }
                    }
                    Spacer()
                }
                .padding(.top, 16)
                .overlay(alignment: .bottom) {
                    Divider().background(ELColors.lineSoft)
                }

                // Barra principal estilo modelo: "Enviar para aonde?" + "Mais tarde"
                HStack(spacing: 10) {
                    Button {
                        store.showPlanDeliverySheet = true
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "magnifyingglass")
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundColor(ELColors.ink)
                            Text("Enviar para aonde?")
                                .font(.el(16.5, weight: .semibold))
                                .foregroundColor(ELColors.muted)
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)
                            Spacer()
                        }
                    }

                    Button {
                        store.showPlanDeliverySheet = true
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "calendar")
                                .font(.system(size: 13.5, weight: .medium))
                            Text("Mais tarde")
                                .font(.el(13, weight: .semibold))
                        }
                        .foregroundColor(ELColors.ink)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(ELColors.surface)
                        .clipShape(Capsule())
                        .overlay(Capsule().stroke(ELColors.line, lineWidth: 1))
                    }
                }
                .padding(.horizontal, 16)
                .frame(height: 54)
                .background(ELColors.surfaceSoft)
                .clipShape(Capsule())
                .overlay(Capsule().stroke(ELColors.line, lineWidth: 1))
                .padding(.horizontal, 20)
                .padding(.top, 16)

                if store.homeTopMode == .merchants {
                    // Seção "Para você >": Lojas Parceiras redondas com imagens dentro e rolagem horizontal
                    HStack(spacing: 6) {
                        Text("Para você")
                            .font(.el(19, weight: .bold))
                            .foregroundColor(ELColors.ink)
                        Image(systemName: "chevron.right")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(ELColors.ink)
                            .frame(width: 22, height: 22)
                            .background(ELColors.surfaceSoft)
                            .clipShape(Circle())
                        Spacer()
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 22)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(alignment: .top, spacing: 14) {
                            ForEach(Array(store.partnerStores.enumerated()), id: \.element.id) { idx, partner in
                                Button {
                                    store.selectPartnerStoreAndOrder(partner)
                                } label: {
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
                                                Text("Novo")
                                                    .font(.el(10, weight: .bold))
                                                    .foregroundColor(.white)
                                                    .padding(.horizontal, 8)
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
                        }
                        .padding(.horizontal, 20)
                        .padding(.top, 12)
                    }
                } else {
                    // Aba Motoristas: escolha rápida Bike ou Moto
                    HStack(spacing: 12) {
                        ForEach(TransportType.allCases, id: \.rawValue) { transport in
                            let active = store.selectedTransportChoice == transport
                            Button {
                                store.selectedTransportChoice = transport
                                store.showPlanDeliverySheet = true
                            } label: {
                                VStack(spacing: 8) {
                                    Circle()
                                        .fill(active ? ELColors.graphite950 : ELColors.surfaceSoft)
                                        .frame(width: 68, height: 68)
                                        .overlay(
                                            Image(systemName: transport.icon)
                                                .font(.system(size: 26, weight: .medium))
                                                .foregroundColor(active ? .white : ELColors.ink)
                                        )
                                    Text("Chamar \(transport.rawValue)")
                                        .font(.el(13, weight: .semibold))
                                        .foregroundColor(ELColors.ink)
                                }
                                .frame(maxWidth: .infinity)
                            }
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 22)
                }

                // Banners com rolagem horizontal (usando imagens reais do SISTE-Claro)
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

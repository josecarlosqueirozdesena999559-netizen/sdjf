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
                // Topo: Localização atual + Caixa de entrada (fiel ao modelo)
                HStack {
                    Button {
                        store.showPlanDeliverySheet = true
                    } label: {
                        HStack(spacing: 6) {
                            Circle()
                                .fill(ELColors.graphite800)
                                .frame(width: 10, height: 10)
                            Text("Localização atual")
                                .font(.el(14, weight: .medium))
                                .foregroundColor(ELColors.ink)
                            Image(systemName: "chevron.down")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(ELColors.muted)
                        }
                    }

                    Spacer()

                    Button {
                        store.showInboxSheet = true
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "bell")
                                .font(.system(size: 15, weight: .medium))
                                .foregroundColor(ELColors.ink)
                            Text("Caixa de entrada")
                                .font(.el(13, weight: .medium))
                                .foregroundColor(ELColors.ink)
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)

                // Seletor superior: EntregasLeve | Mercados (fiel ao modelo Uber | iFood)
                HStack(spacing: 28) {
                    Spacer()
                    ForEach(ServiceMode.allCases, id: \.rawValue) { mode in
                        let active = store.serviceMode == mode
                        Button {
                            withAnimation(.easeInOut(duration: 0.16)) {
                                store.serviceMode = mode
                            }
                        } label: {
                            VStack(spacing: 8) {
                                HStack(spacing: 8) {
                                    Image(systemName: mode.icon)
                                        .font(.system(size: 17, weight: .semibold))
                                        .foregroundColor(active ? ELColors.graphite900 : ELColors.muted)
                                    Text(mode.rawValue)
                                        .font(.el(16, weight: active ? .bold : .medium))
                                        .foregroundColor(active ? ELColors.ink : ELColors.muted)
                                }
                                Rectangle()
                                    .fill(active ? ELColors.graphite900 : Color.clear)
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

                // Barra de pesquisa: "Para onde?" + "Mais tarde"
                HStack(spacing: 10) {
                    Button {
                        store.showPlanDeliverySheet = true
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "magnifyingglass")
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundColor(ELColors.ink)
                            Text(store.serviceMode == .deliveries ? "Para onde?" : "Buscar mercados e entregas")
                                .font(.el(17, weight: .semibold))
                                .foregroundColor(ELColors.muted)
                            Spacer()
                        }
                    }

                    Button {
                        store.scheduleOption = "Agendar"
                        store.showPlanDeliverySheet = true
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "calendar")
                                .font(.system(size: 14, weight: .medium))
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
                .frame(height: 56)
                .background(ELColors.surfaceSoft)
                .clipShape(Capsule())
                .overlay(Capsule().stroke(ELColors.line, lineWidth: 1))
                .padding(.horizontal, 20)
                .padding(.top, 18)

                // Seção "Para você >"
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

                // 4 atalhos circulares (estilo fiel ao modelo)
                HStack(alignment: .top, spacing: 12) {
                    quickServiceTile(
                        title: "Bike",
                        icon: "bicycle",
                        badge: nil
                    ) {
                        store.selectedTierId = "leve_bike"
                        store.showPlanDeliverySheet = true
                    }
                    quickServiceTile(
                        title: "Express",
                        icon: "shippingbox.fill",
                        badge: "Novo"
                    ) {
                        store.selectedTierId = "leve_express"
                        store.showPlanDeliverySheet = true
                    }
                    quickServiceTile(
                        title: "Pacotes",
                        icon: "cube.box.fill",
                        badge: nil
                    ) {
                        store.selectedTierId = "leve_pacotes"
                        store.showPlanDeliverySheet = true
                    }
                    quickServiceTile(
                        title: "Agendar",
                        icon: "clock.fill",
                        badge: nil
                    ) {
                        store.scheduleOption = "Mais tarde"
                        store.showPlanDeliverySheet = true
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 14)

                // Banner destaque em grafite escuro SISTE-Claro (#252c30)
                HStack(spacing: 0) {
                    VStack(alignment: .leading, spacing: 14) {
                        Text("Precisa enviar?\nPeça EntregasLeve")
                            .font(.el(20, weight: .bold))
                            .foregroundColor(.white)
                            .lineSpacing(2)

                        Button {
                            store.showPlanDeliverySheet = true
                        } label: {
                            Text("Pedir agora")
                                .font(.el(14, weight: .semibold))
                                .foregroundColor(ELColors.ink)
                                .padding(.horizontal, 18)
                                .frame(height: 36)
                                .background(ELColors.surface)
                                .clipShape(Capsule())
                        }
                    }
                    .padding(.leading, 18)
                    .padding(.vertical, 18)

                    Spacer()

                    ZStack {
                        RoundedRectangle(cornerRadius: 14)
                            .fill(ELColors.graphite850)
                            .frame(width: 112, height: 112)
                            .rotationEffect(.degrees(-8))

                        VStack(spacing: 6) {
                            Image(systemName: "shippingbox.and.arrow.backward.fill")
                                .font(.system(size: 36, weight: .semibold))
                                .foregroundColor(ELColors.canvas)
                            Text("LEVE")
                                .font(.el(11, weight: .bold))
                                .tracking(2)
                                .foregroundColor(ELColors.mutedLight)
                        }
                    }
                    .padding(.trailing, 16)
                }
                .frame(maxWidth: .infinity)
                .frame(height: 152)
                .background(
                    LinearGradient(
                        colors: [ELColors.graphite950, ELColors.graphite850],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                .clipShape(RoundedRectangle(cornerRadius: 16))
                .padding(.horizontal, 20)
                .padding(.top, 22)

                // Sugestões recentes na Home
                VStack(alignment: .leading, spacing: 10) {
                    Text("Destinos frequentes")
                        .font(.el(15, weight: .semibold))
                        .foregroundColor(ELColors.ink)

                    ForEach(store.quickDestinations.prefix(2)) { item in
                        Button {
                            store.selectDestinationAndOpenQuote(item)
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: "clock.arrow.circlepath")
                                    .font(.system(size: 16))
                                    .foregroundColor(ELColors.ink)
                                    .frame(width: 38, height: 38)
                                    .background(ELColors.surfaceSoft)
                                    .clipShape(Circle())

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.title)
                                        .font(.el(14, weight: .semibold))
                                        .foregroundColor(ELColors.ink)
                                    Text(item.subtitle)
                                        .font(.el(12, weight: .regular))
                                        .foregroundColor(ELColors.muted)
                                        .lineLimit(1)
                                }
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundColor(ELColors.mutedLight)
                            }
                            .padding(12)
                            .background(ELColors.canvas)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                            .overlay(RoundedRectangle(cornerRadius: 12).stroke(ELColors.lineSoft, lineWidth: 1))
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 20)

                Spacer().frame(height: 96)
            }
        }
        .background(ELColors.surface)
    }

    private func quickServiceTile(title: String, icon: String, badge: String?, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 8) {
                ZStack(alignment: .top) {
                    Circle()
                        .fill(ELColors.surfaceSoft)
                        .frame(width: 72, height: 72)
                        .overlay(Circle().stroke(ELColors.lineSoft, lineWidth: 1))

                    Image(systemName: icon)
                        .font(.system(size: 25, weight: .medium))
                        .foregroundColor(ELColors.graphite900)
                        .frame(width: 72, height: 72)

                    if let badge {
                        Text(badge)
                            .font(.el(10, weight: .bold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(ELColors.graphite900)
                            .clipShape(Capsule())
                            .offset(y: -8)
                    }
                }

                Text(title)
                    .font(.el(13, weight: .medium))
                    .foregroundColor(ELColors.ink)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
        }
    }
}

// MARK: - Tela do Entregador / Motorista (Bicicleta ou Moto)
struct DriverHomeView: View {
    @EnvironmentObject var store: EntregasStore

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                // Header Entregador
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
                                .fill(store.driverOnline ? ELColors.success : ELColors.mutedLight)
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

                // Resumo de ganhos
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
                                        .background(job.accepted ? ELColors.success : ELColors.graphite900)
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
        }
        .background(ELColors.surface)
    }
}

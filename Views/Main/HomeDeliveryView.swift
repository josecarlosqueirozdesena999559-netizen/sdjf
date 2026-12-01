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
                // Topo limpo: Ícone de local + Nome da rua atual | Caixa de entrada
                HStack(spacing: 12) {
                    Button {
                        store.requestCurrentLocation()
                        store.showPlanDeliverySheet = true
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "mappin.and.ellipse")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundColor(ELColors.ink)
                            Text(store.currentStreetName)
                                .font(.el(14, weight: .semibold))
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
                            Text("Avisos")
                                .font(.el(13, weight: .medium))
                                .foregroundColor(ELColors.ink)
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 14)
                .padding(.bottom, 16)

                Divider().background(ELColors.lineSoft)

                // Seletor rápido do tipo: Bike ou Moto + Botão Chamar um entregador
                VStack(alignment: .leading, spacing: 12) {
                    Text("Escolha como enviar")
                        .font(.el(15, weight: .semibold))
                        .foregroundColor(ELColors.ink)

                    HStack(spacing: 10) {
                        ForEach(TransportType.allCases, id: \.rawValue) { transport in
                            let active = store.selectedTransportChoice == transport
                            Button {
                                withAnimation(.easeInOut(duration: 0.15)) {
                                    store.selectedTransportChoice = transport
                                }
                            } label: {
                                HStack(spacing: 8) {
                                    Image(systemName: transport.icon)
                                        .font(.system(size: 17, weight: .semibold))
                                    Text(transport.rawValue)
                                        .font(.el(15, weight: .semibold))
                                }
                                .foregroundColor(active ? .white : ELColors.ink)
                                .frame(maxWidth: .infinity)
                                .frame(height: 50)
                                .background(active ? ELColors.graphite900 : ELColors.surfaceSoft)
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12)
                                        .stroke(active ? ELColors.graphite900 : ELColors.line, lineWidth: 1)
                                )
                            }
                        }
                    }

                    // Botão principal: Chamar um entregador
                    Button {
                        store.showPlanDeliverySheet = true
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: store.selectedTransportChoice.icon)
                                .font(.system(size: 18, weight: .semibold))
                            Text("Chamar um entregador")
                                .font(.el(16, weight: .bold))
                            Spacer()
                            Image(systemName: "arrow.right")
                                .font(.system(size: 16, weight: .semibold))
                        }
                        .foregroundColor(.white)
                        .padding(.horizontal, 20)
                        .frame(height: 56)
                        .background(ELColors.graphite950)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 18)

                // Seção "Para você": Lojas Parceiras (cliente compra e manda entregar)
                HStack(spacing: 6) {
                    Text("Para você · Lojas parceiras")
                        .font(.el(18, weight: .bold))
                        .foregroundColor(ELColors.ink)
                    Spacer()
                }
                .padding(.horizontal, 20)
                .padding(.top, 24)

                Text("Compre na loja e peça um entregador para retirar e levar até você")
                    .font(.el(12.5, weight: .regular))
                    .foregroundColor(ELColors.muted)
                    .padding(.horizontal, 20)
                    .padding(.top, 3)

                VStack(spacing: 10) {
                    ForEach(store.partnerStores) { partner in
                        Button {
                            store.selectPartnerStoreAndOrder(partner)
                        } label: {
                            HStack(spacing: 14) {
                                Image(systemName: partner.icon)
                                    .font(.system(size: 19, weight: .medium))
                                    .foregroundColor(ELColors.ink)
                                    .frame(width: 48, height: 48)
                                    .background(ELColors.surfaceSoft)
                                    .clipShape(RoundedRectangle(cornerRadius: 12))
                                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(ELColors.lineSoft, lineWidth: 1))

                                VStack(alignment: .leading, spacing: 3) {
                                    Text(partner.name)
                                        .font(.el(15, weight: .bold))
                                        .foregroundColor(ELColors.ink)
                                    Text("\(partner.category) · \(partner.address)")
                                        .font(.el(12.5, weight: .regular))
                                        .foregroundColor(ELColors.muted)
                                        .lineLimit(1)
                                }

                                Spacer()

                                VStack(alignment: .trailing, spacing: 3) {
                                    Text(partner.etaText)
                                        .font(.el(12, weight: .semibold))
                                        .foregroundColor(ELColors.ink)
                                    Text("Pedir")
                                        .font(.el(11.5, weight: .semibold))
                                        .foregroundColor(.white)
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 4)
                                        .background(ELColors.graphite900)
                                        .clipShape(Capsule())
                                }
                            }
                            .padding(12)
                            .background(ELColors.canvas)
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                            .overlay(RoundedRectangle(cornerRadius: 14).stroke(ELColors.line, lineWidth: 1))
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)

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

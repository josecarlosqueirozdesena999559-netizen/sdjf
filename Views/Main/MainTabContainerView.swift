import SwiftUI

struct MainTabContainerView: View {
    @EnvironmentObject var store: EntregasStore

    var body: some View {
        ZStack(alignment: .bottom) {
            Group {
                switch store.selectedTab {
                case .home:
                    HomeDeliveryView()
                case .options:
                    OptionsGridView()
                case .activity:
                    ActivityHistoryView()
                case .account:
                    AccountProfileView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(ELColors.surface.ignoresSafeArea())

            FloatingTabBar(selectedTab: $store.selectedTab)
                .padding(.horizontal, 22)
                .padding(.bottom, 10)
        }
        .sheet(isPresented: $store.showPlanDeliverySheet) {
            PlanDeliverySheetView()
                .environmentObject(store)
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        }
        .fullScreenCover(isPresented: $store.showQuoteMapScreen) {
            QuoteMapScreen()
                .environmentObject(store)
        }
        .sheet(isPresented: $store.showCommunityModal) {
            CommunityCodeView(isModal: true)
                .environmentObject(store)
        }
        .sheet(isPresented: $store.showInboxSheet) {
            InboxNotificationsSheet()
                .environmentObject(store)
                .presentationDetents([.medium])
        }
    }
}

struct FloatingTabBar: View {
    @Binding var selectedTab: MainTab

    var body: some View {
        HStack(spacing: 4) {
            ForEach(MainTab.allCases, id: \.rawValue) { tab in
                let active = selectedTab == tab
                Button {
                    withAnimation(.easeInOut(duration: 0.16)) {
                        selectedTab = tab
                    }
                } label: {
                    VStack(spacing: 3) {
                        ZStack(alignment: .topTrailing) {
                            Image(systemName: tab.icon)
                                .font(.system(size: 18, weight: active ? .semibold : .regular))
                                .foregroundColor(active ? ELColors.ink : ELColors.muted)

                            if tab == .account {
                                Circle()
                                    .fill(ELColors.graphite800)
                                    .frame(width: 7, height: 7)
                                    .offset(x: 4, y: -2)
                            }
                        }

                        Text(tab.title)
                            .font(.el(10.5, weight: active ? .semibold : .regular))
                            .foregroundColor(active ? ELColors.ink : ELColors.muted)
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .background(
                        Capsule()
                            .fill(active ? ELColors.surfaceActive : Color.clear)
                    )
                }
            }
        }
        .padding(5)
        .background(ELColors.surface.opacity(0.96))
        .clipShape(Capsule())
        .overlay(Capsule().stroke(ELColors.line, lineWidth: 1))
        .shadow(color: ELColors.graphite950.opacity(0.10), radius: 14, y: 5)
    }
}

struct FloatingTabBarPreview: View {
    let selectedTab: MainTab

    var body: some View {
        FloatingTabBar(selectedTab: .constant(selectedTab))
            .allowsHitTesting(false)
    }
}

struct InboxNotificationsSheet: View {
    @EnvironmentObject var store: EntregasStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Caixa de entrada")
                    .font(.el(20, weight: .bold))
                    .foregroundColor(ELColors.ink)
                Spacer()
                Button { dismiss() } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(ELColors.ink)
                        .frame(width: 32, height: 32)
                        .background(ELColors.surfaceSoft)
                        .clipShape(Circle())
                }
            }
            .padding(.top, 20)

            Divider().background(ELColors.lineSoft)

            VStack(alignment: .leading, spacing: 12) {
                inboxRow(
                    icon: "shippingbox.fill",
                    title: "Bem-vindo ao EntregasLeve",
                    subtitle: "Envie pacotes, documentos e compras com rastreio em tempo real.",
                    time: "Agora"
                )
                Divider().background(ELColors.lineSoft)
                inboxRow(
                    icon: "tag.fill",
                    title: "Cupom LEVE15 disponível",
                    subtitle: "15% de desconto na sua primeira entrega Express hoje.",
                    time: "Hoje"
                )
            }

            Spacer()
        }
        .padding(.horizontal, 20)
        .background(ELColors.surface)
    }

    private func inboxRow(icon: String, title: String, subtitle: String, time: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 16))
                .foregroundColor(ELColors.graphite900)
                .frame(width: 38, height: 38)
                .background(ELColors.surfaceSoft)
                .clipShape(Circle())

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(title)
                        .font(.el(14, weight: .semibold))
                        .foregroundColor(ELColors.ink)
                    Spacer()
                    Text(time)
                        .font(.el(11, weight: .regular))
                        .foregroundColor(ELColors.mutedLight)
                }
                Text(subtitle)
                    .font(.el(13, weight: .regular))
                    .foregroundColor(ELColors.muted)
            }
        }
    }
}

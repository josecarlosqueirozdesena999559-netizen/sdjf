import SwiftUI

// MARK: - Paleta Limpa Preto & Branco (inspirada no SISTE-Claro)
enum ELColors {
    static let graphite950 = Color(hex: "#000000")
    static let graphite900 = Color(hex: "#111111")
    static let graphite850 = Color(hex: "#252C30")
    static let graphite800 = Color(hex: "#394247")

    static let ink          = Color(hex: "#111111")
    static let muted        = Color(hex: "#5F6B72")
    static let mutedLight   = Color(hex: "#8A949A")

    static let line         = Color(hex: "#D6DCDE")
    static let lineSoft     = Color(hex: "#E7EBEC")

    static let canvas       = Color(hex: "#F4F6F6")
    static let surface      = Color.white
    static let surfaceSoft  = Color(hex: "#F2F4F5")
    static let surfaceActive = Color(hex: "#E5E8EA")

    static let accent       = graphite900
    static let accentDark   = graphite950
    static let accentSoft   = Color(hex: "#EEF1F1")
    static let danger       = Color(hex: "#111111")
    static let success      = Color(hex: "#111111")
}

extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&int)
        let r, g, b: UInt64
        switch cleaned.count {
        case 6:
            (r, g, b) = ((int >> 16) & 0xFF, (int >> 8) & 0xFF, int & 0xFF)
        default:
            (r, g, b) = (48, 56, 61)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255.0,
            green: Double(g) / 255.0,
            blue: Double(b) / 255.0,
            opacity: 1.0
        )
    }
}

extension Font {
    static func el(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        let name: String
        switch weight {
        case .bold, .heavy:
            name = "Inter-Bold"
        case .semibold:
            name = "Inter-SemiBold"
        case .medium:
            name = "Inter-Medium"
        default:
            name = "Inter-Regular"
        }
        if UIFont(name: name, size: size) != nil {
            return .custom(name, size: size)
        }
        return .system(size: size, weight: weight, design: .default)
    }
}

// MARK: - Logo Geométrico EntregaLeve (estilo grafite + minimalista)
struct EntregaLeveLogoMark: View {
    var size: CGFloat = 34
    var inverted: Bool = false

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.27)
                .fill(
                    LinearGradient(
                        colors: inverted ? [ELColors.surface, ELColors.canvas] : [ELColors.graphite950, ELColors.graphite850],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: size, height: size)

            // Linhas de velocidade + bicicleta minimalista
            HStack(spacing: size * 0.06) {
                VStack(alignment: .trailing, spacing: size * 0.08) {
                    Capsule()
                        .fill((inverted ? ELColors.graphite900 : ELColors.canvas).opacity(0.85))
                        .frame(width: size * 0.16, height: max(2, size * 0.07))
                    Capsule()
                        .fill((inverted ? ELColors.graphite800 : ELColors.line).opacity(0.7))
                        .frame(width: size * 0.11, height: max(2, size * 0.07))
                }
                Image(systemName: "bicycle")
                    .font(.system(size: size * 0.42, weight: .semibold))
                    .foregroundColor(inverted ? ELColors.graphite900 : ELColors.canvas)
            }
        }
        .shadow(color: ELColors.graphite950.opacity(0.12), radius: 4, y: 2)
    }
}

struct EntregaLeveWordmark: View {
    var logoSize: CGFloat = 34
    var fontSize: CGFloat = 18

    var body: some View {
        HStack(spacing: 10) {
            EntregaLeveLogoMark(size: logoSize)
            (
                Text("Entrega")
                    .font(.el(fontSize, weight: .bold))
                    .foregroundColor(ELColors.ink)
                + Text("Leve")
                    .font(.el(fontSize, weight: .medium))
                    .foregroundColor(ELColors.muted)
            )
        }
    }
}

// MARK: - Ilustração Topo Login (Rota Isométrica + Veículo de Entrega)
struct DeliveryRouteHeroIllustration: View {
    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            ZStack {
                // Fundo mapa claro estilo SISTE-Claro
                ELColors.canvas

                // Blocos de mapa suaves
                Path { p in
                    p.move(to: CGPoint(x: 0, y: h * 0.25))
                    p.addLine(to: CGPoint(x: w * 0.45, y: 0))
                    p.addLine(to: CGPoint(x: w, y: h * 0.35))
                    p.addLine(to: CGPoint(x: w * 0.55, y: h))
                    p.closeSubpath()
                }
                .fill(ELColors.surfaceSoft)

                // Faixa diagonal grafite no canto superior direito (como no modelo)
                Path { p in
                    p.move(to: CGPoint(x: w * 0.52, y: 0))
                    p.addLine(to: CGPoint(x: w, y: 0))
                    p.addLine(to: CGPoint(x: w, y: h * 0.42))
                    p.closeSubpath()
                }
                .fill(ELColors.graphite900)

                // Ruas do mapa
                Group {
                    Path { p in
                        p.move(to: CGPoint(x: w * 0.08, y: h * 0.72))
                        p.addLine(to: CGPoint(x: w * 0.78, y: h * 0.14))
                        p.move(to: CGPoint(x: w * 0.18, y: h * 0.18))
                        p.addLine(to: CGPoint(x: w * 0.85, y: h * 0.78))
                        p.move(to: CGPoint(x: w * 0.32, y: h * 0.92))
                        p.addLine(to: CGPoint(x: w * 0.92, y: h * 0.42))
                    }
                    .stroke(Color.white, lineWidth: 9)
                }

                // Linha de rota ativa em grafite escuro
                Path { p in
                    p.move(to: CGPoint(x: w * 0.42, y: h * 0.32))
                    p.addLine(to: CGPoint(x: w * 0.29, y: h * 0.46))
                    p.addLine(to: CGPoint(x: w * 0.63, y: h * 0.80))
                }
                .stroke(ELColors.graphite950, style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round))

                // Pino de destino
                ZStack {
                    Ellipse()
                        .fill(ELColors.graphite900.opacity(0.22))
                        .frame(width: 28, height: 12)
                        .offset(x: 10, y: 18)

                    VStack(spacing: 0) {
                        ZStack {
                            Circle()
                                .fill(ELColors.graphite950)
                                .frame(width: 28, height: 28)
                            Circle()
                                .fill(Color.white)
                                .frame(width: 10, height: 10)
                        }
                        TrianglePointer()
                            .fill(ELColors.graphite950)
                            .frame(width: 14, height: 10)
                            .offset(y: -3)
                    }
                }
                .position(x: w * 0.42, y: h * 0.23)

                // Veículo / Entrega leve na rota
                ZStack {
                    RoundedRectangle(cornerRadius: 12)
                        .fill(ELColors.graphite900.opacity(0.25))
                        .frame(width: 58, height: 22)
                        .rotationEffect(.degrees(26))
                        .offset(x: 8, y: 10)

                    HStack(spacing: 4) {
                        Image(systemName: "bicycle")
                            .font(.system(size: 24, weight: .semibold))
                            .foregroundColor(ELColors.graphite900)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(Color.white)
                    .clipShape(Capsule())
                    .overlay(Capsule().stroke(ELColors.line, lineWidth: 1.5))
                    .shadow(color: ELColors.graphite950.opacity(0.14), radius: 6, y: 3)
                }
                .position(x: w * 0.56, y: h * 0.68)
            }
        }
    }
}

struct TrianglePointer: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

// MARK: - Ilustração Notificações em Tempo Real (Tela 4 do modelo)
struct NotificationMapIllustration: View {
    var body: some View {
        ZStack {
            Circle()
                .fill(ELColors.surfaceActive)
                .frame(width: 168, height: 168)

            // Smartphone
            RoundedRectangle(cornerRadius: 18)
                .fill(ELColors.graphite950)
                .frame(width: 102, height: 158)
                .overlay(
                    VStack(spacing: 0) {
                        Capsule()
                            .fill(ELColors.graphite800)
                            .frame(width: 28, height: 4)
                            .padding(.top, 8)
                        Spacer()
                        RoundedRectangle(cornerRadius: 10)
                            .fill(ELColors.canvas)
                            .frame(width: 86, height: 118)
                            .overlay(
                                ZStack {
                                    // Grade de mapa
                                    Path { p in
                                        p.move(to: CGPoint(x: 0, y: 38))
                                        p.addLine(to: CGPoint(x: 86, y: 28))
                                        p.move(to: CGPoint(x: 0, y: 78))
                                        p.addLine(to: CGPoint(x: 86, y: 68))
                                        p.move(to: CGPoint(x: 34, y: 0))
                                        p.addLine(to: CGPoint(x: 42, y: 118))
                                    }
                                    .stroke(ELColors.line, lineWidth: 3)

                                    Image(systemName: "mappin.circle.fill")
                                        .font(.system(size: 32))
                                        .foregroundColor(ELColors.graphite900)
                                        .offset(x: -16, y: -12)
                                }
                            )
                        Spacer()
                        Circle()
                            .fill(ELColors.graphite800)
                            .frame(width: 8, height: 8)
                            .padding(.bottom, 6)
                    }
                )

            // Balão de notificação flutuante
            HStack(spacing: 8) {
                Image(systemName: "bell.fill")
                    .font(.system(size: 16))
                    .foregroundColor(ELColors.canvas)
                VStack(alignment: .leading, spacing: 4) {
                    Capsule().fill(ELColors.canvas).frame(width: 44, height: 4)
                    Capsule().fill(ELColors.mutedLight).frame(width: 28, height: 4)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(ELColors.graphite950)
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .shadow(color: ELColors.graphite950.opacity(0.22), radius: 8, y: 4)
            .offset(x: 40, y: -6)
        }
        .frame(height: 185)
    }
}

// MARK: - Ilustração Código da Comunidade (Tela 5 do modelo)
struct CommunityPeopleIllustration: View {
    var body: some View {
        ZStack {
            ELColors.surfaceSoft

            HStack(spacing: -18) {
                CommunityAvatarSilhouette(bg: ELColors.graphite900, icon: "person.fill", size: 84, yOffset: 10)
                CommunityAvatarSilhouette(bg: ELColors.graphite800, icon: "figure.walk", size: 96, yOffset: -4)
                CommunityAvatarSilhouette(bg: ELColors.muted, icon: "bicycle", size: 92, yOffset: 6)
                CommunityAvatarSilhouette(bg: ELColors.line, icon: "person.fill", fg: ELColors.ink, size: 82, yOffset: 14)
            }
            .padding(.top, 24)
        }
    }
}

private struct CommunityAvatarSilhouette: View {
    let bg: Color
    let icon: String
    var fg: Color = .white
    let size: CGFloat
    let yOffset: CGFloat

    var body: some View {
        ZStack {
            Circle()
                .fill(bg)
                .frame(width: size, height: size)
                .overlay(Circle().stroke(ELColors.surface, lineWidth: 3))

            Image(systemName: icon)
                .font(.system(size: size * 0.42, weight: .medium))
                .foregroundColor(fg)
        }
        .offset(y: yOffset)
    }
}

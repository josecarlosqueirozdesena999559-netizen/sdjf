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

// MARK: - Ícone de Localização limpo (estilo SISTE-Claro / Mapbox)
struct CleanLocationPinIcon: View {
    var size: CGFloat = 18
    var inverted: Bool = false

    var body: some View {
        ZStack {
            Circle()
                .fill(inverted ? ELColors.graphite950 : ELColors.surfaceSoft)
                .frame(width: size + 10, height: size + 10)
                .overlay(Circle().stroke(inverted ? Color.clear : ELColors.line, lineWidth: 1))

            Image(systemName: "location.fill")
                .font(.system(size: size * 0.62, weight: .semibold))
                .foregroundColor(inverted ? .white : ELColors.ink)
        }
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

// MARK: - Ilustração Animada Topo Login: Loja -> Bicicleta & Moto -> Cliente
struct DeliveryRouteHeroIllustration: View {
    private func quadBezierPoint(t: Double, p0: CGPoint, p1: CGPoint, p2: CGPoint) -> CGPoint {
        let u = 1.0 - t
        let x = u * u * p0.x + 2 * u * t * p1.x + t * t * p2.x
        let y = u * u * p0.y + 2 * u * t * p1.y + t * t * p2.y
        return CGPoint(x: x, y: y)
    }

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let p0 = CGPoint(x: w * 0.16, y: h * 0.62)
            let p1 = CGPoint(x: w * 0.50, y: h * 0.16)
            let p2 = CGPoint(x: w * 0.84, y: h * 0.62)

            TimelineView(.animation) { timeline in
                let cycle = timeline.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 4.4) / 4.4
                let bikeT = cycle
                let motoT = (cycle + 0.5).truncatingRemainder(dividingBy: 1.0)
                let bikePt = quadBezierPoint(t: bikeT, p0: p0, p1: p1, p2: p2)
                let motoPt = quadBezierPoint(t: motoT, p0: p0, p1: p1, p2: p2)

                ZStack {
                    LinearGradient(
                        colors: [ELColors.canvas, ELColors.surface],
                        startPoint: .top,
                        endPoint: .bottom
                    )

                    // Horizonte minimalista da cidade em cinza suave
                    HStack(alignment: .bottom, spacing: 8) {
                        RoundedRectangle(cornerRadius: 4).fill(ELColors.lineSoft).frame(width: 26, height: 48)
                        RoundedRectangle(cornerRadius: 4).fill(ELColors.surfaceActive).frame(width: 38, height: 76)
                        RoundedRectangle(cornerRadius: 4).fill(ELColors.lineSoft).frame(width: 22, height: 40)
                        Spacer()
                        RoundedRectangle(cornerRadius: 4).fill(ELColors.lineSoft).frame(width: 32, height: 58)
                        RoundedRectangle(cornerRadius: 4).fill(ELColors.surfaceActive).frame(width: 44, height: 84)
                        RoundedRectangle(cornerRadius: 4).fill(ELColors.lineSoft).frame(width: 24, height: 44)
                    }
                    .padding(.horizontal, 24)
                    .padding(.bottom, 26)
                    .frame(maxHeight: .infinity, alignment: .bottom)

                    // Linha base
                    Rectangle()
                        .fill(ELColors.line)
                        .frame(height: 1.5)
                        .padding(.horizontal, 22)
                        .position(x: w * 0.50, y: h * 0.78)

                    // Trilha curva tracejada Loja -> Cliente
                    Path { p in
                        p.move(to: p0)
                        p.addQuadCurve(to: p2, control: p1)
                    }
                    .stroke(
                        ELColors.graphite800.opacity(0.45),
                        style: StrokeStyle(lineWidth: 2.2, lineCap: .round, dash: [6, 6])
                    )

                    // Moto animada indo da Loja até o Cliente
                    courierBadge(icon: "motorcycle", progress: motoT)
                        .position(motoPt)

                    // Bicicleta animada indo da Loja até o Cliente
                    courierBadge(icon: "bicycle", progress: bikeT)
                        .position(bikePt)

                    // Origem: Loja
                    VStack(spacing: 4) {
                        ZStack {
                            Circle()
                                .fill(ELColors.surface)
                                .frame(width: 44, height: 44)
                                .overlay(Circle().stroke(ELColors.graphite950, lineWidth: 1.6))
                                .shadow(color: ELColors.graphite950.opacity(0.08), radius: 5, y: 2)

                            Image(systemName: "storefront")
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundColor(ELColors.ink)
                        }
                        Text("Loja")
                            .font(.el(11, weight: .semibold))
                            .foregroundColor(ELColors.ink)
                    }
                    .position(x: p0.x, y: p0.y + 8)

                    // Destino: Cliente
                    VStack(spacing: 4) {
                        ZStack {
                            Circle()
                                .fill(ELColors.graphite950)
                                .frame(width: 44, height: 44)
                                .shadow(color: ELColors.graphite950.opacity(0.14), radius: 6, y: 2)

                            Image(systemName: "person.fill")
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundColor(.white)
                        }
                        Text("Cliente")
                            .font(.el(11, weight: .semibold))
                            .foregroundColor(ELColors.ink)
                    }
                    .position(x: p2.x, y: p2.y + 8)
                }
            }
        }
    }

    private func courierBadge(icon: String, progress: Double) -> some View {
        let edgeFade = min(1.0, min(progress * 6.0, (1.0 - progress) * 6.0))
        return HStack(spacing: 3) {
            VStack(alignment: .trailing, spacing: 2.5) {
                Capsule().fill(ELColors.graphite900).frame(width: 10, height: 2)
                Capsule().fill(ELColors.mutedLight).frame(width: 6, height: 2)
            }
            ZStack {
                Circle()
                    .fill(ELColors.graphite950)
                    .frame(width: 38, height: 38)
                    .shadow(color: ELColors.graphite950.opacity(0.18), radius: 6, y: 3)
                Image(systemName: icon)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.white)
            }
        }
        .opacity(max(0.0, edgeFade))
        .scaleEffect(0.92 + 0.08 * edgeFade)
    }
}

// MARK: - Fechar teclado ao clicar em qualquer lugar fora do input
struct GlobalKeyboardDismissInstaller: UIViewRepresentable {
    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> UIView {
        let view = UIView(frame: .zero)
        view.isUserInteractionEnabled = false
        DispatchQueue.main.async {
            if let window = view.window {
                let already = window.gestureRecognizers?.contains(where: { $0 is DismissTapGesture }) ?? false
                if !already {
                    let tap = DismissTapGesture(target: context.coordinator, action: #selector(Coordinator.handleTap))
                    tap.cancelsTouchesInView = false
                    tap.delegate = context.coordinator
                    window.addGestureRecognizer(tap)
                }
            }
        }
        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {}

    final class DismissTapGesture: UITapGestureRecognizer {}

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        @objc func handleTap() {
            UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        }

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
            var current: UIView? = touch.view
            while let v = current {
                if v is UITextField || v is UITextView || v is UIControl {
                    return false
                }
                current = v.superview
            }
            return true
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

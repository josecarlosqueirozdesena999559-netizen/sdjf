import SwiftUI

// MARK: - Paleta Uber Limpa + Ícones do Modelo Entrega Leve
enum ELColors {
    static let graphite950 = Color(hex: "#000000")
    static let graphite900 = Color(hex: "#000000")
    static let graphite850 = Color(hex: "#1F1F1F")
    static let graphite800 = Color(hex: "#333333")

    static let ink          = Color(hex: "#000000")
    static let muted        = Color(hex: "#545454")
    static let mutedLight   = Color(hex: "#8A8A8A")

    static let line         = Color(hex: "#E2E2E2")
    static let lineSoft     = Color(hex: "#EEEEEE")

    static let canvas       = Color(hex: "#F6F6F6")
    static let surface      = Color.white
    static let surfaceSoft  = Color(hex: "#F3F3F3")
    static let surfaceActive = Color(hex: "#E8E8E8")

    static let accent       = Color(hex: "#000000")
    static let accentDark   = Color(hex: "#000000")
    static let accentSoft   = Color(hex: "#F3F3F3")
    static let danger       = Color(hex: "#E11900")
    static let success      = Color(hex: "#05944F")

    // Cores dos ícones ilustrados do modelo (Entrega Leve)
    static let coralTop     = Color(hex: "#2B2D30")
    static let coralBottom  = Color(hex: "#000000")
    static let greenCheck   = Color(hex: "#111111")
    static let goldCoin     = Color(hex: "#D1D5DB")
    static let silverTop    = Color(hex: "#F5F6F8")
    static let silverBot    = Color(hex: "#CFD5DC")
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
            (r, g, b) = (0, 0, 0)
        }
        self.init(.sRGB, red: Double(r) / 255.0, green: Double(g) / 255.0, blue: Double(b) / 255.0, opacity: 1.0)
    }
}

extension Font {
    static func el(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        let name: String
        switch weight {
        case .bold, .heavy: name = "Inter-Bold"
        case .semibold:     name = "Inter-SemiBold"
        case .medium:       name = "Inter-Medium"
        default:            name = "Inter-Regular"
        }
        if UIFont(name: name, size: size) != nil {
            return .custom(name, size: size)
        }
        return .system(size: size, weight: weight, design: .default)
    }
}

// MARK: - Ícone de Localização Uber Limpo
struct CleanLocationPinIcon: View {
    var size: CGFloat = 16
    var inverted: Bool = false

    var body: some View {
        ZStack {
            Circle()
                .fill(inverted ? Color.black : ELColors.surfaceSoft)
                .frame(width: size + 10, height: size + 10)
            Image(systemName: "location.fill")
                .font(.system(size: size * 0.62, weight: .semibold))
                .foregroundColor(inverted ? .white : .black)
        }
    }
}

// MARK: - Ilustração 1 do Modelo: Pino Coral sobre Disco de Rota ("Perto de tudo")
struct PinRouteDiscArt: View {
    var size: CGFloat = 150

    var body: some View {
        let s = size / 150.0
        ZStack {
            // Disco base branco com sombra suave
            Ellipse()
                .fill(
                    LinearGradient(colors: [.white, Color(hex: "#E6E9ED")], startPoint: .top, endPoint: .bottom)
                )
                .frame(width: 136 * s, height: 52 * s)
                .shadow(color: Color.black.opacity(0.08), radius: 10 * s, y: 5 * s)
                .offset(y: 36 * s)

            // Rota tracejada no disco (P&B)
            Path { p in
                p.move(to: CGPoint(x: 24 * s, y: 112 * s))
                p.addQuadCurve(to: CGPoint(x: 124 * s, y: 112 * s), control: CGPoint(x: 75 * s, y: 92 * s))
            }
            .stroke(Color.black.opacity(0.35), style: StrokeStyle(lineWidth: 3 * s, lineCap: .round, dash: [6 * s, 6 * s]))
            .frame(width: 150 * s, height: 150 * s)

            // Pino 3D preto e branco limpo
            VStack(spacing: -6 * s) {
                ZStack {
                    Circle()
                        .fill(LinearGradient(colors: [Color(hex: "#2B2D30"), Color.black], startPoint: .top, endPoint: .bottom))
                        .frame(width: 58 * s, height: 58 * s)
                        .shadow(color: Color.black.opacity(0.24), radius: 8 * s, y: 4 * s)
                    Circle()
                        .fill(Color.white)
                        .frame(width: 22 * s, height: 22 * s)
                }
                TrianglePointer()
                    .fill(Color.black)
                    .frame(width: 28 * s, height: 22 * s)
            }
            .offset(y: -8 * s)
        }
        .frame(width: size, height: size)
    }
}

// MARK: - Ilustração 2 do Modelo: Celular + Check Verde ("Receba pelo app / Acompanhe com facilidade")
struct PhoneCheckArt: View {
    var size: CGFloat = 150

    var body: some View {
        let s = size / 150.0
        ZStack {
            Circle()
                .fill(ELColors.surfaceSoft)
                .frame(width: 136 * s, height: 136 * s)

            RoundedRectangle(cornerRadius: 18 * s)
                .fill(LinearGradient(colors: [Color(hex: "#363A40"), Color(hex: "#181A1D")], startPoint: .top, endPoint: .bottom))
                .frame(width: 82 * s, height: 126 * s)
                .shadow(color: Color.black.opacity(0.18), radius: 12 * s, y: 6 * s)
                .overlay(
                    RoundedRectangle(cornerRadius: 12 * s)
                        .fill(Color.white)
                        .frame(width: 68 * s, height: 102 * s)
                        .overlay(
                            VStack(alignment: .leading, spacing: 8 * s) {
                                Capsule().fill(Color(hex: "#E5E7EB")).frame(width: 42 * s, height: 6 * s)
                                Capsule().fill(Color.black).frame(width: 48 * s, height: 7 * s)
                                Capsule().fill(Color(hex: "#E5E7EB")).frame(width: 34 * s, height: 6 * s)
                                Spacer()
                            }
                            .padding(10 * s)
                        )
                )

            // Selo Check Verde
            ZStack {
                Circle()
                    .fill(ELColors.greenCheck)
                    .frame(width: 42 * s, height: 42 * s)
                    .overlay(Circle().stroke(Color.white, lineWidth: 3 * s))
                    .shadow(color: ELColors.greenCheck.opacity(0.3), radius: 6 * s, y: 3 * s)
                Image(systemName: "checkmark")
                    .font(.system(size: 18 * s, weight: .bold))
                    .foregroundColor(.white)
            }
            .offset(x: 32 * s, y: 36 * s)
        }
        .frame(width: size, height: size)
    }
}

// MARK: - Ilustração 3 do Modelo: Carteira + Moedas ("Ganhos transparentes")
struct WalletCoinsArt: View {
    var size: CGFloat = 64

    var body: some View {
        let s = size / 64.0
        ZStack {
            // Nota verde
            RoundedRectangle(cornerRadius: 4 * s)
                .fill(ELColors.greenCheck)
                .frame(width: 34 * s, height: 20 * s)
                .rotationEffect(.degrees(-10))
                .offset(x: 4 * s, y: -14 * s)

            // Carteira coral
            RoundedRectangle(cornerRadius: 9 * s)
                .fill(LinearGradient(colors: [ELColors.coralTop, ELColors.coralBottom], startPoint: .top, endPoint: .bottom))
                .frame(width: 48 * s, height: 34 * s)

            // Fecho
            RoundedRectangle(cornerRadius: 4 * s)
                .fill(Color.white.opacity(0.9))
                .frame(width: 14 * s, height: 10 * s)
                .offset(x: 18 * s)

            // Moedas douradas
            VStack(spacing: -3 * s) {
                Ellipse().fill(ELColors.goldCoin).frame(width: 16 * s, height: 7 * s)
                Ellipse().fill(Color(hex: "#DDA724")).frame(width: 16 * s, height: 7 * s)
                Ellipse().fill(ELColors.goldCoin).frame(width: 16 * s, height: 7 * s)
            }
            .offset(x: 20 * s, y: 12 * s)
        }
        .frame(width: size, height: size)
    }
}

// MARK: - Ilustração 4 do Modelo: Calendário + Relógio ("Horário flexível")
struct CalendarClockArt: View {
    var size: CGFloat = 64

    var body: some View {
        let s = size / 64.0
        ZStack {
            RoundedRectangle(cornerRadius: 8 * s)
                .fill(Color.white)
                .frame(width: 44 * s, height: 42 * s)
                .overlay(RoundedRectangle(cornerRadius: 8 * s).stroke(ELColors.line, lineWidth: 1))
                .overlay(alignment: .top) {
                    RoundedRectangle(cornerRadius: 8 * s)
                        .fill(ELColors.coralTop)
                        .frame(height: 13 * s)
                }

            ZStack {
                Circle().fill(Color(hex: "#25292E")).frame(width: 22 * s, height: 22 * s)
                Image(systemName: "clock.fill")
                    .font(.system(size: 16 * s))
                    .foregroundColor(.white)
            }
            .offset(x: 16 * s, y: 14 * s)
        }
        .frame(width: size, height: size)
    }
}

// MARK: - Ilustração 5 do Modelo: Escudo + Check Verde ("Mais segurança")
struct ShieldCheckArt: View {
    var size: CGFloat = 64

    var body: some View {
        let s = size / 64.0
        ZStack {
            Image(systemName: "shield.fill")
                .font(.system(size: 46 * s))
                .foregroundStyle(LinearGradient(colors: [ELColors.silverTop, ELColors.silverBot], startPoint: .top, endPoint: .bottom))
            Image(systemName: "checkmark")
                .font(.system(size: 20 * s, weight: .bold))
                .foregroundColor(ELColors.greenCheck)
        }
        .frame(width: size, height: size)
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

// MARK: - Paleta Estritamente Preto e Branco (Fiel ao Uber / Site P&B)
enum ELSiteGradients {
    static let coral = LinearGradient(
        colors: [Color(red: 0.18, green: 0.19, blue: 0.21), Color.black],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
    static let whiteSilver = LinearGradient(
        colors: [.white, Color(red: 0.85, green: 0.87, blue: 0.89)],
        startPoint: .top,
        endPoint: .bottom
    )
    static let darkGraphite = LinearGradient(
        colors: [Color(red: 0.25, green: 0.27, blue: 0.30), Color(red: 0.08, green: 0.09, blue: 0.10)],
        startPoint: .top,
        endPoint: .bottom
    )
    static let emerald = LinearGradient(
        colors: [Color(red: 0.28, green: 0.30, blue: 0.33), Color.black],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
    static let gold = LinearGradient(
        colors: [Color(red: 0.90, green: 0.91, blue: 0.93), Color(red: 0.72, green: 0.74, blue: 0.77)],
        startPoint: .top,
        endPoint: .bottom
    )
}

// MARK: - Animação da Tela Inicial (Loja -> Bike & Moto -> Cliente) estritamente P&B
struct WelcomeDeliveryRouteAnimation: View {
    @State private var travel: CGFloat = 0

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let leftX: CGFloat = 40
            let rightX: CGFloat = max(leftX + 80, w - 40)
            let span = rightX - leftX
            let bikeX = leftX + span * min(1, travel)
            let motoProgress = (travel + 0.48).truncatingRemainder(dividingBy: 1.0)
            let motoX = leftX + span * motoProgress

            ZStack {
                // Prédios sutis ao fundo (igual ao print P&B)
                HStack(alignment: .bottom, spacing: 10) {
                    RoundedRectangle(cornerRadius: 4).fill(Color.black.opacity(0.05)).frame(width: 26, height: 48)
                    RoundedRectangle(cornerRadius: 4).fill(Color.black.opacity(0.06)).frame(width: 34, height: 64)
                    RoundedRectangle(cornerRadius: 4).fill(Color.black.opacity(0.04)).frame(width: 22, height: 38)
                    Spacer()
                    RoundedRectangle(cornerRadius: 4).fill(Color.black.opacity(0.04)).frame(width: 28, height: 50)
                    RoundedRectangle(cornerRadius: 4).fill(Color.black.opacity(0.06)).frame(width: 36, height: 70)
                    RoundedRectangle(cornerRadius: 4).fill(Color.black.opacity(0.05)).frame(width: 24, height: 42)
                }
                .padding(.horizontal, 16)
                .frame(maxHeight: .infinity, alignment: .bottom)

                // Linha tracejada da rota
                Path { p in
                    p.move(to: CGPoint(x: leftX + 18, y: 74))
                    p.addQuadCurve(
                        to: CGPoint(x: rightX - 18, y: 74),
                        control: CGPoint(x: (leftX + rightX) / 2, y: 24)
                    )
                }
                .stroke(
                    Color.black.opacity(0.35),
                    style: StrokeStyle(lineWidth: 2.5, lineCap: .round, dash: [5, 5])
                )

                // Loja (origem)
                VStack(spacing: 4) {
                    Image(systemName: "storefront")
                        .font(.system(size: 22, weight: .semibold))
                        .foregroundColor(.black)
                        .frame(width: 44, height: 44)
                        .background(Color.white)
                        .clipShape(Circle())
                        .overlay(Circle().stroke(Color.black.opacity(0.12), lineWidth: 1))
                    Text("Loja")
                        .font(.el(11, weight: .semibold))
                        .foregroundColor(.black)
                }
                .position(x: leftX, y: 82)

                // Cliente (destino)
                VStack(spacing: 4) {
                    Image(systemName: "person")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundColor(.black)
                        .frame(width: 44, height: 44)
                        .background(Color.white)
                        .clipShape(Circle())
                        .overlay(Circle().stroke(Color.black.opacity(0.12), lineWidth: 1))
                    Text("Cliente")
                        .font(.el(11, weight: .semibold))
                        .foregroundColor(.black)
                }
                .position(x: rightX, y: 82)

                // Bicicleta animada na rota (P&B)
                Image(systemName: "bicycle")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(.black)
                    .padding(6)
                    .background(Color.white)
                    .clipShape(Circle())
                    .shadow(color: .black.opacity(0.10), radius: 3, y: 1)
                    .position(x: bikeX, y: 50)

                // Moto animada na rota (P&B)
                Image(systemName: "motorcycle")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundColor(.black)
                    .padding(6)
                    .background(Color.white)
                    .clipShape(Circle())
                    .shadow(color: .black.opacity(0.10), radius: 3, y: 1)
                    .position(x: motoX, y: 60)
            }
        }
        .frame(height: 136)
        .onAppear {
            withAnimation(.linear(duration: 4.4).repeatForever(autoreverses: false)) {
                travel = 1.0
            }
        }
    }
}

// MARK: - Avatares das Lojas Parceiras (mesmo estilo 3D do SISTE-Claro)
struct SitePartnerAvatarView: View {
    let index: Int
    var size: CGFloat = 74

    var body: some View {
        ZStack {
            Circle()
                .fill(Color(red: 0.114, green: 0.122, blue: 0.118)) // #1d1f1e
                .frame(width: size, height: size)

            Circle()
                .fill(Color(red: 0.153, green: 0.161, blue: 0.157)) // #272928
                .frame(width: size * 0.72, height: size * 0.72)

            partnerArt
        }
        .shadow(color: .black.opacity(0.14), radius: 6, y: 3)
    }

    @ViewBuilder
    private var partnerArt: some View {
        switch index % 8 {
        case 0: // Sabor do Centro (Burger)
            VStack(spacing: 2.5) {
                RoundedRectangle(cornerRadius: 10)
                    .fill(ELSiteGradients.coral)
                    .frame(width: size * 0.40, height: size * 0.14)
                RoundedRectangle(cornerRadius: 3)
                    .fill(ELSiteGradients.gold)
                    .frame(width: size * 0.44, height: size * 0.07)
                RoundedRectangle(cornerRadius: 4)
                    .fill(ELSiteGradients.whiteSilver)
                    .frame(width: size * 0.40, height: size * 0.10)
            }
        case 1: // Adega Central (Garrafa)
            ZStack {
                VStack(spacing: 0) {
                    RoundedRectangle(cornerRadius: 2)
                        .fill(ELSiteGradients.gold)
                        .frame(width: size * 0.10, height: size * 0.06)
                    RoundedRectangle(cornerRadius: 3)
                        .fill(ELSiteGradients.whiteSilver)
                        .frame(width: size * 0.14, height: size * 0.12)
                    RoundedRectangle(cornerRadius: 5)
                        .fill(ELSiteGradients.whiteSilver)
                        .frame(width: size * 0.28, height: size * 0.30)
                }
                RoundedRectangle(cornerRadius: 2)
                    .fill(ELSiteGradients.coral)
                    .frame(width: size * 0.22, height: size * 0.13)
                    .offset(y: size * 0.08)
            }
        case 2: // Moda & Estilo (Camiseta)
            Image(systemName: "tshirt.fill")
                .font(.system(size: size * 0.40, weight: .bold))
                .foregroundStyle(ELSiteGradients.whiteSilver)
        case 3: // Açaí Mix (Copo)
            ZStack {
                RoundedRectangle(cornerRadius: 6)
                    .fill(ELSiteGradients.coral)
                    .frame(width: size * 0.30, height: size * 0.36)
                    .offset(y: size * 0.04)
                RoundedRectangle(cornerRadius: 3)
                    .fill(ELSiteGradients.whiteSilver)
                    .frame(width: size * 0.36, height: size * 0.07)
                    .offset(y: -size * 0.14)
                Circle()
                    .fill(ELSiteGradients.gold)
                    .frame(width: size * 0.14, height: size * 0.14)
                    .offset(y: size * 0.05)
            }
        case 4: // Boutique Sol (Sacola)
            ZStack {
                RoundedRectangle(cornerRadius: 4)
                    .stroke(ELSiteGradients.whiteSilver, lineWidth: 3)
                    .frame(width: size * 0.18, height: size * 0.16)
                    .offset(y: -size * 0.14)
                RoundedRectangle(cornerRadius: 6)
                    .fill(ELSiteGradients.coral)
                    .frame(width: size * 0.38, height: size * 0.32)
                    .offset(y: size * 0.05)
                RoundedRectangle(cornerRadius: 2.5)
                    .fill(ELSiteGradients.whiteSilver)
                    .frame(width: size * 0.16, height: size * 0.10)
                    .offset(y: size * 0.06)
            }
        case 5: // Pão Quente
            RoundedRectangle(cornerRadius: 12)
                .fill(ELSiteGradients.gold)
                .frame(width: size * 0.46, height: size * 0.28)
                .overlay(
                    HStack(spacing: 5) {
                        Capsule().fill(Color(red: 0.35, green: 0.37, blue: 0.40)).frame(width: 2.5, height: 10)
                        Capsule().fill(Color(red: 0.35, green: 0.37, blue: 0.40)).frame(width: 2.5, height: 12)
                        Capsule().fill(Color(red: 0.35, green: 0.37, blue: 0.40)).frame(width: 2.5, height: 10)
                    }
                )
        case 6: // Farmácia Vida (Cruz verde)
            RoundedRectangle(cornerRadius: 10)
                .fill(ELSiteGradients.whiteSilver)
                .frame(width: size * 0.42, height: size * 0.42)
                .overlay(
                    ZStack {
                        Capsule().fill(ELSiteGradients.emerald).frame(width: 6, height: size * 0.24)
                        Capsule().fill(ELSiteGradients.emerald).frame(width: size * 0.24, height: 6)
                    }
                )
        default: // Burger da Praça (Box)
            VStack(spacing: 1) {
                RoundedRectangle(cornerRadius: 2)
                    .fill(ELSiteGradients.gold)
                    .frame(width: size * 0.18, height: size * 0.10)
                RoundedRectangle(cornerRadius: 2)
                    .fill(ELSiteGradients.coral)
                    .frame(width: size * 0.44, height: size * 0.08)
                RoundedRectangle(cornerRadius: 4)
                    .fill(ELSiteGradients.whiteSilver)
                    .frame(width: size * 0.38, height: size * 0.22)
            }
        }
    }
}

// MARK: - Ilustrações 3D "O que entregamos no centro" (SISTE-Claro)
struct SiteServiceArtView: View {
    let kind: Int // 0: Comidas, 1: Roupas, 2: Encomenda

    var body: some View {
        ZStack {
            switch kind {
            case 0:
                HStack(spacing: 4) {
                    RoundedRectangle(cornerRadius: 7)
                        .fill(ELSiteGradients.coral)
                        .frame(width: 34, height: 28)
                        .overlay(
                            RoundedRectangle(cornerRadius: 2)
                                .fill(ELSiteGradients.gold)
                                .frame(width: 24, height: 4)
                        )
                    VStack(spacing: 1) {
                        RoundedRectangle(cornerRadius: 2)
                            .fill(ELSiteGradients.whiteSilver)
                            .frame(width: 24, height: 5)
                        RoundedRectangle(cornerRadius: 4)
                            .fill(ELSiteGradients.whiteSilver)
                            .frame(width: 20, height: 30)
                            .overlay(
                                Rectangle()
                                    .fill(ELSiteGradients.coral)
                                    .frame(height: 12)
                            )
                    }
                }
            case 1:
                ZStack(alignment: .bottomTrailing) {
                    Image(systemName: "tshirt.fill")
                        .font(.system(size: 36, weight: .bold))
                        .foregroundStyle(ELSiteGradients.whiteSilver)
                        .offset(x: -8, y: -4)
                    RoundedRectangle(cornerRadius: 5)
                        .fill(ELSiteGradients.coral)
                        .frame(width: 24, height: 26)
                        .overlay(
                            RoundedRectangle(cornerRadius: 2)
                                .fill(ELSiteGradients.whiteSilver)
                                .frame(width: 10, height: 7)
                        )
                        .offset(x: 6, y: 4)
                }
            default:
                ZStack(alignment: .bottomTrailing) {
                    RoundedRectangle(cornerRadius: 8)
                        .fill(ELSiteGradients.coral)
                        .frame(width: 42, height: 38)
                        .overlay(
                            RoundedRectangle(cornerRadius: 2)
                                .fill(ELSiteGradients.whiteSilver)
                                .frame(width: 28, height: 8)
                                .offset(y: -8)
                        )
                    Circle()
                        .fill(ELSiteGradients.emerald)
                        .frame(width: 22, height: 22)
                        .overlay(
                            Image(systemName: "checkmark")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundColor(.white)
                        )
                        .offset(x: 6, y: 6)
                }
            }
        }
        .frame(width: 68, height: 56)
    }
}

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
    static let coralTop     = Color(hex: "#FF7852")
    static let coralBottom  = Color(hex: "#D94F2A")
    static let greenCheck   = Color(hex: "#27AE60")
    static let goldCoin     = Color(hex: "#F4C244")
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

            // Rota tracejada no disco
            Path { p in
                p.move(to: CGPoint(x: 24 * s, y: 112 * s))
                p.addQuadCurve(to: CGPoint(x: 124 * s, y: 112 * s), control: CGPoint(x: 75 * s, y: 92 * s))
            }
            .stroke(ELColors.coralTop, style: StrokeStyle(lineWidth: 3 * s, lineCap: .round, dash: [6 * s, 6 * s]))
            .frame(width: 150 * s, height: 150 * s)

            // Pino coral 3D limpo
            VStack(spacing: -6 * s) {
                ZStack {
                    Circle()
                        .fill(LinearGradient(colors: [ELColors.coralTop, ELColors.coralBottom], startPoint: .top, endPoint: .bottom))
                        .frame(width: 58 * s, height: 58 * s)
                        .shadow(color: ELColors.coralBottom.opacity(0.3), radius: 8 * s, y: 4 * s)
                    Circle()
                        .fill(Color.white)
                        .frame(width: 22 * s, height: 22 * s)
                }
                TrianglePointer()
                    .fill(ELColors.coralBottom)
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
                                Capsule().fill(ELColors.coralTop.opacity(0.85)).frame(width: 48 * s, height: 7 * s)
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

import SwiftUI
import UIKit

// MARK: - GIRO Standardized Color Palette
enum GiroColors {
    static let background = Color(hex: 0x080A08)
    static let surface = Color(hex: 0x141714)
    static let surfaceElevated = Color(hex: 0x1C201C)
    static let accent = Color(hex: 0xA8F22A)
    static let accentSoft = Color(hex: 0xA8F22A).opacity(0.14)
    static let textPrimary = Color.white
    static let textSecondary = Color(hex: 0x92968F)
    static let hairline = Color.white.opacity(0.10)
    static let borderStrong = Color.white.opacity(0.18)
    static let danger = Color(hex: 0xFF5C5C)
}

extension Color {
    init(hex: UInt32, alpha: Double = 1.0) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: alpha)
    }
}

// MARK: - Inter Typography (Matching Web)
extension Font {
    static func giro(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        let fontName: String
        switch weight {
        case .heavy, .black:
            fontName = "Inter-ExtraBold"
        case .bold:
            fontName = "Inter-Bold"
        case .semibold:
            fontName = "Inter-SemiBold"
        case .medium:
            fontName = "Inter-Medium"
        default:
            fontName = "Inter-Regular"
        }

        if UIFont(name: fontName, size: size) != nil {
            return .custom(fontName, size: size)
        }
        return .system(size: size, weight: weight, design: .default)
    }
}

// MARK: - Native Keyboard Dismissal on Tap
enum GiroKeyboard {
    static func dismiss() {
        UIApplication.shared.sendAction(
            #selector(UIResponder.resignFirstResponder),
            to: nil,
            from: nil,
            for: nil
        )
    }
}

extension View {
    func dismissKeyboardOnTap() -> some View {
        self.contentShape(Rectangle())
            .simultaneousGesture(
                TapGesture().onEnded {
                    GiroKeyboard.dismiss()
                }
            )
    }
}

// MARK: - Icon-Only Back Button (No Text Label)
struct GiroBackButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: {
            GiroKeyboard.dismiss()
            action()
        }) {
            Image(systemName: "chevron.left")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(GiroColors.textPrimary)
                .frame(width: 42, height: 42)
                .background(GiroColors.surface)
                .clipShape(Circle())
                .overlay(
                    Circle()
                        .stroke(GiroColors.hairline, lineWidth: 1)
                )
        }
        .buttonStyle(GiroScaleButtonStyle())
        .accessibilityLabel("Voltar")
    }
}

// MARK: - GIRO Native Buttons
struct GiroPrimaryButton: View {
    let title: String
    var systemImage: String? = "arrow.right"
    var isDisabled: Bool = false
    let action: () -> Void

    var body: some View {
        Button(action: {
            GiroKeyboard.dismiss()
            action()
        }) {
            HStack(spacing: 8) {
                Text(title)
                    .font(.giro(16, weight: .bold))
                if let systemImage {
                    Image(systemName: systemImage)
                        .font(.system(size: 15, weight: .bold))
                }
            }
            .foregroundStyle(GiroColors.background)
            .frame(maxWidth: .infinity)
            .frame(height: 54)
            .background(isDisabled ? GiroColors.accent.opacity(0.42) : GiroColors.accent)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .disabled(isDisabled)
        .buttonStyle(GiroScaleButtonStyle())
    }
}

struct GiroSecondaryButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: {
            GiroKeyboard.dismiss()
            action()
        }) {
            Text(title)
                .font(.giro(16, weight: .semibold))
                .foregroundStyle(GiroColors.textPrimary)
                .frame(maxWidth: .infinity)
                .frame(height: 54)
                .background(GiroColors.surface)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(GiroColors.borderStrong, lineWidth: 1)
                )
        }
        .buttonStyle(GiroScaleButtonStyle())
    }
}

struct GiroScaleButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1.0)
            .opacity(configuration.isPressed ? 0.9 : 1.0)
            .animation(.spring(response: 0.24, dampingFraction: 0.78), value: configuration.isPressed)
    }
}

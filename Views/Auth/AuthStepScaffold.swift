import SwiftUI
import UIKit

// MARK: - Step-by-Step Auth Screen Scaffold (Icon-Only Back Button, 1 Input per Screen)
struct AuthStepScaffold<Content: View>: View {
    let progress: Double?
    let title: String
    let subtitle: String
    let errorMessage: String?
    let primaryTitle: String?
    var primaryIcon: String? = "arrow.right"
    var isPrimaryDisabled: Bool = false
    var onBack: () -> Void
    var onPrimary: (() -> Void)? = nil
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Top Bar: Icon-Only Back Button (No Text) + Subtle Progress Bar
            HStack(spacing: 14) {
                GiroBackButton(action: onBack)

                if let progress {
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule()
                                .fill(Color.white.opacity(0.10))
                                .frame(height: 3)

                            Capsule()
                                .fill(GiroColors.accent)
                                .frame(width: max(12, geo.size.width * progress), height: 3)
                                .animation(.spring(response: 0.35, dampingFraction: 0.85), value: progress)
                        }
                        .frame(maxHeight: .infinity, alignment: .center)
                    }
                    .frame(height: 42)
                } else {
                    Spacer()
                }
            }
            .padding(.top, 8)
            .padding(.bottom, 28)

            // Header + Dynamic Content (Scrollable on compact screens)
            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(title)
                            .font(.giro(28, weight: .heavy))
                            .tracking(-0.6)
                            .foregroundStyle(GiroColors.textPrimary)

                        Text(subtitle)
                            .font(.giro(15, weight: .regular))
                            .foregroundStyle(GiroColors.textSecondary)
                            .lineSpacing(2)
                    }
                    .padding(.bottom, 22)

                    // Single Input or Role Selector
                    content()

                    // Inline Error
                    if let errorMessage, !errorMessage.isEmpty {
                        HStack(spacing: 6) {
                            Image(systemName: "exclamationmark.circle.fill")
                                .font(.system(size: 13, weight: .semibold))
                            Text(errorMessage)
                                .font(.giro(13, weight: .semibold))
                        }
                        .foregroundStyle(GiroColors.danger)
                        .padding(.top, 12)
                        .transition(.opacity.combined(with: .move(edge: .top)))
                    }
                }
                .padding(.bottom, 16)
            }

            Spacer(minLength: 8)

            if let primaryTitle, let onPrimary {
                GiroPrimaryButton(
                    title: primaryTitle,
                    systemImage: primaryIcon,
                    isDisabled: isPrimaryDisabled,
                    action: onPrimary
                )
                .padding(.bottom, 12)
            }
        }
        .padding(.horizontal, 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(GiroColors.background.ignoresSafeArea())
        .dismissKeyboardOnTap()
    }
}

// MARK: - Clean Single Text Input
struct GiroSingleTextField: View {
    let placeholder: String
    @Binding var text: String
    var keyboard: UIKeyboardType = .default
    var contentType: UITextContentType? = nil
    var autocapitalization: TextInputAutocapitalization = .sentences
    var submitLabel: SubmitLabel = .continue
    var onSubmit: () -> Void

    @FocusState private var isFocused: Bool

    var body: some View {
        TextField(
            "",
            text: $text,
            prompt: Text(placeholder).foregroundStyle(GiroColors.textSecondary.opacity(0.65))
        )
        .font(.giro(18, weight: .medium))
        .foregroundStyle(GiroColors.textPrimary)
        .tint(GiroColors.accent)
        .keyboardType(keyboard)
        .textContentType(contentType)
        .textInputAutocapitalization(autocapitalization)
        .autocorrectionDisabled(keyboard == .emailAddress || keyboard == .numberPad)
        .submitLabel(submitLabel)
        .focused($isFocused)
        .onSubmit(onSubmit)
        .padding(.vertical, 14)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(isFocused ? GiroColors.accent : GiroColors.borderStrong)
                .frame(height: isFocused ? 2 : 1)
                .animation(.easeOut(duration: 0.18), value: isFocused)
        }
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                isFocused = true
            }
        }
    }
}

// MARK: - Clean Single Password Input with Native Visibility Toggle
struct GiroSingleSecureField: View {
    let placeholder: String
    @Binding var text: String
    var submitLabel: SubmitLabel = .done
    var onSubmit: () -> Void

    @State private var isRevealed = false
    @FocusState private var isFocused: Bool

    var body: some View {
        HStack(spacing: 12) {
            Group {
                if isRevealed {
                    TextField(
                        "",
                        text: $text,
                        prompt: Text(placeholder).foregroundStyle(GiroColors.textSecondary.opacity(0.65))
                    )
                } else {
                    SecureField(
                        "",
                        text: $text,
                        prompt: Text(placeholder).foregroundStyle(GiroColors.textSecondary.opacity(0.65))
                    )
                }
            }
            .font(.giro(18, weight: .medium))
            .foregroundStyle(GiroColors.textPrimary)
            .tint(GiroColors.accent)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .submitLabel(submitLabel)
            .focused($isFocused)
            .onSubmit(onSubmit)

            Button {
                isRevealed.toggle()
            } label: {
                Image(systemName: isRevealed ? "eye.slash.fill" : "eye.fill")
                    .font(.system(size: 17, weight: .medium))
                    .foregroundStyle(GiroColors.textSecondary)
                    .frame(width: 34, height: 34)
            }
        }
        .padding(.vertical, 12)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(isFocused ? GiroColors.accent : GiroColors.borderStrong)
                .frame(height: isFocused ? 2 : 1)
                .animation(.easeOut(duration: 0.18), value: isFocused)
        }
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                isFocused = true
            }
        }
    }
}

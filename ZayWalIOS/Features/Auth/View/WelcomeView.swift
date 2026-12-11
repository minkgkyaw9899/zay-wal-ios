import SwiftUI

struct WelcomeView: View {
    let onLogin: () -> Void
    let onRegister: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.xxl) {
                HStack(spacing: Space.m) {
                    BrandMark()
                    Text(verbatim: "ZayWal")
                        .font(Typeface.headline)
                        .foregroundStyle(Token.textPrimary)
                        .accessibilityElement(children: .combine)
                    Spacer()
                    LanguageMenu()
                }

                Text("Shared household costs, made clear.")
                    .font(Typeface.display)
                    .foregroundStyle(Token.textPrimary)
                    .accessibilityAddTraits(.isHeader)

                VStack(alignment: .leading, spacing: Space.l) {
                    WelcomeFeatureRow(symbol: "person.2.fill", title: "Everyone adds expenses")
                    WelcomeFeatureRow(symbol: "calendar", title: "Split fairly by days present")
                    WelcomeFeatureRow(symbol: "hand.raised.fill", title: "No money moves in the app")
                }
            }
            .padding(.horizontal, Space.xl)
            .padding(.top, Space.xxl)
        }
        .scrollBounceBehavior(.basedOnSize)
        .background { AuthBackdrop() }
        .safeAreaInset(edge: .bottom) {
            GlassEffectContainer(spacing: Space.m) {
                VStack(spacing: Space.m) {
                    PrimaryButton(title: "Create account", action: onRegister)
                    Button(action: onLogin) {
                        Text("Log in")
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.glass)
                    .controlSize(.large)
                }
            }
            .padding(Space.xl)
        }
    }
}

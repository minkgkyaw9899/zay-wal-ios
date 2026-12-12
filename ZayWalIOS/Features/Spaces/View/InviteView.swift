import SwiftUI
import UniformTypeIdentifiers

struct InviteView: View {
    let spaceName: String
    let timeZone: TimeZone
    @State private var model: InviteViewModel
    @State private var didCopy = false
    @Environment(\.dismiss) private var dismiss

    init(space: SpaceSummary, repository: any SpaceRepository) {
        spaceName = space.name
        // Days are shown in the space zone. An unknown name falls back to the server default, never the device zone.
        timeZone = TimeZone(identifier: space.timezone) ?? TimeZone(identifier: "Asia/Yangon") ?? .gmt
        _model = State(initialValue: InviteViewModel(spaceID: space.id, repository: repository))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: Space.xl) {
                    AuthHeader(
                        title: "Invite to \(spaceName)",
                        subtitle: "Ask them to scan this code in ZayWal, or send them the link.")

                    if let invite = model.invite {
                        QRCodeView(text: invite.link)
                            .frame(maxWidth: 320)
                            .accessibilityLabel("Invite QR code")
                        if let expiry = invite.expiryDate {
                            Text("Expires \(expiry.formatted(Date.FormatStyle(date: .abbreviated, time: .shortened, timeZone: timeZone)))")
                                .font(.subheadline)
                                .foregroundStyle(Token.textSecondary)
                        }
                        ShareLink(item: invite.link) {
                            Label("Share link", systemImage: "square.and.arrow.up")
                                .frame(maxWidth: .infinity, minHeight: 44)
                        }
                        .buttonStyle(.glassProminent)
                        .controlSize(.large)

                        Button(didCopy ? "Copied" : "Copy link",
                               systemImage: didCopy ? "checkmark" : "doc.on.doc") {
                            copy(invite.link)
                        }
                        .buttonStyle(.glass)
                        .controlSize(.large)
                    } else if model.isLoading {
                        ProgressView("Loading").frame(minHeight: 200)
                    }

                    if let error = model.error {
                        SpaceErrorBanner(error: error)
                    }

                    if model.invite != nil || model.error != nil {
                        Button(model.invite == nil ? "Try again" : "Create a new invite") {
                            didCopy = false
                            Task { await model.create() }
                        }
                        .frame(minHeight: 44)
                        .disabled(model.isLoading)
                    }
                }
                .padding(Space.xl)
            }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .task { if model.invite == nil { await model.create() } }
        }
    }

    /// The link is a secret until it is used, so the copy stays on this device
    /// and disappears from the clipboard after five minutes.
    private func copy(_ link: String) {
        UIPasteboard.general.setItems(
            [[UTType.plainText.identifier: link]],
            options: [.localOnly: true, .expirationDate: Date.now.addingTimeInterval(300)])
        didCopy = true
        AccessibilityNotification.Announcement(String(localized: "Copied")).post()
    }
}

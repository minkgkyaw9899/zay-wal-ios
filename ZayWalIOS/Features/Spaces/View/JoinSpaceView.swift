import SwiftUI

/// Join by scanning a QR code or pasting a link. Either way the user first sees
/// what the invite is for and must tap Join.
struct JoinSpaceView: View {
    @State private var model: JoinViewModel
    @State private var isScanning = false
    private let initialToken: String?
    @Environment(\.dismiss) private var dismiss

    init(repository: any SpaceRepository, initialToken: String?, onJoined: @escaping (JoinResult) -> Void) {
        self.initialToken = initialToken
        _model = State(initialValue: JoinViewModel(repository: repository, onJoined: onJoined))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Space.xl) {
                    switch model.step {
                    case .enter: enterStep
                    case .loading: ProgressView("Loading").frame(maxWidth: .infinity, minHeight: 120)
                    case .preview(_, let details): previewStep(details)
                    }
                    if let error = model.error {
                        SpaceErrorBanner(error: error, onRateLimitEnd: model.endRateLimit)
                    }
                }
                .padding(Space.xl)
            }
            .scrollDismissesKeyboard(.interactively)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            .fullScreenCover(isPresented: $isScanning) {
                ScanInviteView { value in
                    Task { await model.submit(text: value) }
                }
            }
            .task {
                if let initialToken { await model.preview(token: initialToken) }
            }
        }
    }

    private var enterStep: some View {
        VStack(alignment: .leading, spacing: Space.xl) {
            AuthHeader(
                title: "Join a space",
                subtitle: "Scan the QR code another member shows you, or paste their invite link.")

            Button("Scan QR code", systemImage: "qrcode.viewfinder") { isScanning = true }
                .buttonStyle(.glass)
                .controlSize(.large)

            TextFieldRow(
                title: "Invite link", placeholder: "zaywal://join/…", text: $model.input,
                keyboard: .URL, submitLabel: .go,
                onSubmit: { Task { await model.submit(text: model.input) } })
                .onChange(of: model.input) { model.clearError() }

            PrimaryButton(title: "Continue") {
                Task { await model.submit(text: model.input) }
            }
            .disabled(!model.canContinue)
        }
    }

    private func previewStep(_ details: InvitePreview) -> some View {
        VStack(alignment: .leading, spacing: Space.xl) {
            VStack(alignment: .leading, spacing: Space.s) {
                Text("You are invited to join")
                    .foregroundStyle(Token.textSecondary)
                Text(verbatim: details.spaceName)
                    .font(Typeface.title)
                    .foregroundStyle(Token.textPrimary)
                Text("\(details.memberCount) members")
                    .foregroundStyle(Token.textSecondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(Space.l)
            .background(Token.surface, in: .rect(cornerRadius: Radius.card))
            .accessibilityElement(children: .combine)

            if details.alreadyMember {
                StatusBanner(kind: .success, message: "You are already a member of this space.")
                Button("Done") { dismiss() }
                    .buttonStyle(.glass)
                    .controlSize(.large)
            } else {
                Text("You will join as an Editor. You can add and change expenses.")
                    .font(.subheadline)
                    .foregroundStyle(Token.textSecondary)
                PrimaryButton(title: "Join this space", isLoading: model.isJoining) {
                    Task { await model.join() }
                }
                Button("Not now") { dismiss() }
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
        }
    }
}

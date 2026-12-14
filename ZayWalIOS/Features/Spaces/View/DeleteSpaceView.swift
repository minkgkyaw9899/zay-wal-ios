import SwiftUI

/// Owner only (BUSINESS_LOGIC 10.2, 10.5). Shows every reason the server gives, and only lets the Owner
/// delete when the server says it is allowed and the Space name is typed exactly.
struct DeleteSpaceView: View {
    let space: SpaceSummary
    let onDeleted: () -> Void

    @State private var model: SpaceAdminViewModel
    @State private var typedName = ""

    init(space: SpaceSummary, repository: any SpaceRepository, onDeleted: @escaping () -> Void) {
        self.space = space
        self.onDeleted = onDeleted
        _model = State(initialValue: SpaceAdminViewModel(space: space, repository: repository))
    }

    private var canDelete: Bool {
        (model.check?.allowed ?? false) && typedName == space.name && !model.isWorking
    }

    var body: some View {
        Form {
            if let error = model.error { Section { SpaceErrorBanner(error: error) } }
            Section {
                if let check = model.check {
                    if check.allowed {
                        Label("Nothing stops you from deleting this space.", systemImage: "checkmark.circle.fill")
                            .foregroundStyle(Token.within)
                    } else {
                        ForEach(Array((check.reasons.isEmpty ? [.other] : check.reasons).enumerated()), id: \.offset) { _, reason in
                            Label {
                                Text(reason.message).foregroundStyle(Token.textPrimary)
                            } icon: {
                                Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Token.over)
                            }
                            .frame(minHeight: 44)
                        }
                    }
                } else if model.error == nil {
                    ProgressView().accessibilityLabel("Loading")
                } else {
                    Button("Try again") { Task { await model.loadCheck() } }
                        .frame(minHeight: 44)
                }
            } header: {
                Text("Before you delete")
            } footer: {
                Text("The space leaves everyone's list and is erased after 30 days.")
            }
            if model.check?.allowed == true {
                Section {
                    TextField("Space name", text: $typedName)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .frame(minHeight: 44)
                    Button(role: .destructive) {
                        // Send the stored name. The typed text already matched it.
                        Task { if await model.delete(confirmName: space.name) { onDeleted() } }
                    } label: {
                        if model.isWorking {
                            ProgressView().accessibilityLabel("Deleting")
                        } else {
                            Text("Delete space")
                        }
                    }
                    .disabled(!canDelete)
                    .frame(minHeight: 44)
                } header: {
                    Text("Type the space name to confirm")
                } footer: {
                    Text("Type \(space.name) exactly to delete it.")
                }
            }
        }
        .navigationTitle("Delete space")
        .navigationBarTitleDisplayMode(.inline)
        .task { await model.loadCheck() }
    }
}

extension DeleteBlockReason {
    /// Plain words, no jargon.
    var message: LocalizedStringResource {
        switch self {
        case .openDues: "Someone still owes money for a closed week."
        case .outstandingAdvances: "The fund still owes someone money they paid from their own pocket."
        case .fundNotZero: "The fund still holds money. Hand it back to members first."
        case .recentActivity: "Someone added or changed something in the last 15 days."
        case .other: "Something else stops this space from being deleted. Try again later."
        }
    }
}

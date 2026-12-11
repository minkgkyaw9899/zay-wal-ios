import SwiftUI

struct CreateSpaceView: View {
    @State private var model: CreateSpaceViewModel
    @Environment(\.dismiss) private var dismiss

    init(repository: any SpaceRepository, onCreated: @escaping (SpaceSummary) -> Void) {
        _model = State(initialValue: CreateSpaceViewModel(repository: repository, onCreated: onCreated))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Space.xl) {
                    AuthHeader(
                        title: "Create a space",
                        subtitle: "A space is one household. Everyone you invite shares its expenses.")

                    TextFieldRow(
                        title: "Space name", placeholder: "Our House", text: $model.name,
                        capitalization: .words, submitLabel: .done,
                        onSubmit: { Task { await model.create() } })

                    VStack(alignment: .leading, spacing: Space.s) {
                        Text("Currency")
                            .font(.subheadline)
                            .foregroundStyle(Token.textSecondary)
                            .accessibilityHidden(true)
                        Picker("Currency", selection: $model.currency) {
                            ForEach(Currency.allCases, id: \.self) { currency in
                                Text(verbatim: currency.rawValue).tag(currency)
                            }
                        }
                        .pickerStyle(.menu)
                        .frame(minHeight: 44)
                    }

                    if let error = model.error {
                        SpaceErrorBanner(error: error, onRateLimitEnd: model.endRateLimit)
                    }

                    PrimaryButton(title: "Create space", isLoading: model.isLoading) {
                        Task { await model.create() }
                    }
                    .disabled(!model.canSubmit || model.error?.isRateLimitedSpace == true)
                }
                .padding(Space.xl)
            }
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: model.name) { model.clearError() }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }
}

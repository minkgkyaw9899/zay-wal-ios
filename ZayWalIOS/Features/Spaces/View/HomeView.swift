import SwiftUI

struct HomeView: View {
    let repository: any SpaceRepository
    let ledger: any LedgerRepository
    let membership: any MembershipRepository
    /// An invite that arrived by link. Home shows its preview, then clears it.
    @Binding var incomingToken: String?

    @State private var model: HomeViewModel
    @State private var sheet: Sheet?

    enum Sheet: Identifiable {
        case create
        case join(token: String?)

        var id: String {
            switch self {
            case .create: "create"
            case .join: "join"
            }
        }
    }

    init(repository: any SpaceRepository, ledger: any LedgerRepository, membership: any MembershipRepository, incomingToken: Binding<String?>) {
        self.repository = repository
        self.ledger = ledger
        self.membership = membership
        _incomingToken = incomingToken
        _model = State(initialValue: HomeViewModel(repository: repository))
    }

    var body: some View {
        NavigationStack {
            content
                .navigationBarTitleDisplayMode(.inline)
                .navigationDestination(for: SpaceSummary.self) { space in
                    SpaceDetailView(
                        space: space, repository: repository, ledger: ledger, membership: membership,
                        onChanged: { model.replace($0) }, onRemoved: { model.remove($0) })
                }
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Text(verbatim: "ZayWal")
                            .font(Typeface.display)
                            .foregroundStyle(Token.primary)
                            .fixedSize()
                            .accessibilityAddTraits(.isHeader)
                    }
                    .sharedBackgroundVisibility(.hidden)
                    if model.spaces.count > 1 {
                        ToolbarItem(placement: .topBarTrailing) { sortMenu }
                    }
                    ToolbarItem(placement: .topBarTrailing) { addMenu }
                }
        }
        .task { await model.load() }
        .onChange(of: incomingToken, initial: true) {
            if let token = incomingToken {
                sheet = .join(token: token)
                incomingToken = nil
            }
        }
        .sheet(item: $sheet) { sheet in
            switch sheet {
            case .create:
                CreateSpaceView(repository: repository) { space in
                    model.add(space)
                    self.sheet = nil
                }
            case .join(let token):
                JoinSpaceView(repository: repository, initialToken: token) { result in
                    model.add(result.space)
                    self.sheet = nil
                    Task { await model.load() }
                }
            }
        }
    }

    @ViewBuilder private var content: some View {
        if !model.hasLoaded {
            if let error = model.error {
                VStack(spacing: Space.l) {
                    SpaceErrorBanner(error: error)
                    Button("Try again") { Task { await model.load() } }
                        .buttonStyle(.glass)
                        .controlSize(.large)
                }
                .padding(Space.xl)
                .frame(maxHeight: .infinity, alignment: .top)
            } else {
                SpaceListSkeleton()
            }
        } else if model.spaces.isEmpty {
            ContentUnavailableView {
                Label("No spaces yet", systemImage: "house")
            } description: {
                Text("A space is one household that shares expenses. Create your own or join one with a QR code or link.")
            } actions: {
                Button("Create a space") { sheet = .create }
                    .buttonStyle(.glassProminent)
                    .controlSize(.large)
                Button("Join a space") { sheet = .join(token: nil) }
                    .buttonStyle(.glass)
                    .controlSize(.large)
            }
        } else {
            List {
                if let error = model.error {
                    SpaceErrorBanner(error: error)
                }
                ForEach(model.sortedSpaces) { space in
                    NavigationLink(value: space) { SpaceRow(space: space) }
                }
            }
            .refreshable { await model.load() }
        }
    }

    private var sortMenu: some View {
        Menu {
            Picker("Sort by", selection: $model.sort) {
                Text("Latest joined").tag(SpaceSort.latestJoined)
                Text("Oldest joined").tag(SpaceSort.oldestJoined)
                Text("Name, A to Z").tag(SpaceSort.name)
            }
        } label: {
            Label("Sort", systemImage: "arrow.up.arrow.down")
        }
    }

    private var addMenu: some View {
        Menu {
            Button("Create a space", systemImage: "plus.circle") { sheet = .create }
            Button("Join a space", systemImage: "qrcode.viewfinder") { sheet = .join(token: nil) }
        } label: {
            Label("Add space", systemImage: "plus")
        }
    }
}

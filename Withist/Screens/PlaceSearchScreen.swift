import SwiftUI

struct PlaceSearchScreen: View {
    @State var query: String
    let onSelect: (PlaceSuggestion) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var results: [PlaceSuggestion] = []
    @State private var message: String?
    @State private var isSearching = false

    private var text: String { query.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        List {
            if !results.isEmpty {
                Section {
                    ForEach(results) { place in
                        Button {
                            onSelect(place)
                            dismiss()
                        } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(place.name).foregroundStyle(Color.primary)
                                if !place.address.isEmpty {
                                    Text(place.address).font(.footnote).foregroundStyle(.secondary)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(.rect)
                        }
                    }
                } footer: {
                    Text(verbatim: "Google Maps")
                }
            }
        }
        .overlay {
            if results.isEmpty {
                if isSearching {
                    ProgressView()
                } else if let message {
                    ContentUnavailableView {
                        VStack(spacing: 14) {
                            QIcon(name: "map-pin", size: 44).foregroundStyle(Color.brand)
                            Text("場所を検索")
                        }
                    } description: {
                        Text(message)
                    }
                }
            }
        }
        .tint(Color.brand)
        .navigationTitle("場所")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "お店や施設の名前")
        .task(id: text) { await search() }
    }

    private func search() async {
        guard Places.shared.hasKey else {
            message = PlacesError.noKey.errorDescription
            return
        }
        guard !text.isEmpty else {
            results = []
            message = "お店や施設の名前を入れてください。"
            return
        }
        // 入力が止まってから検索する
        try? await Task.sleep(for: .milliseconds(400))
        guard !Task.isCancelled else { return }
        isSearching = true
        defer { isSearching = false }
        do {
            let found = try await Places.shared.search(text)
            guard !Task.isCancelled else { return }
            results = found
            message = found.isEmpty ? "「\(text)」は見つかりませんでした。" : nil
        } catch {
            guard !Task.isCancelled else { return }
            results = []
            message = error.localizedDescription
        }
    }
}

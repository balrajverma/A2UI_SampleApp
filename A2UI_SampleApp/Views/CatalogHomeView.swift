import SwiftUI

struct CatalogHomeView: View {
    @Environment(\.dismiss) private var dismiss
    let sendPrompt: (String) -> Void
    private let examples = CatalogExample.loadAll()
    @State private var search = ""

    private var filteredExamples: [CatalogExample] {
        guard !search.isEmpty else { return examples }
        return examples.filter { $0.title.localizedCaseInsensitiveContains(search) || $0.description.localizedCaseInsensitiveContains(search) }
    }

    var body: some View {
        NavigationStack {
            List {
                Section("Try in chat") {
                    ForEach(["Show me a card design", "Show my account balance", "Create a login form", "Show a coffee order"], id: \.self) { prompt in
                        Button(prompt) { dismiss(); sendPrompt(prompt) }
                    }
                }
                Section("UI catalogue · \(filteredExamples.count) examples") {
                    ForEach(filteredExamples) { example in
                        NavigationLink {
                            CatalogExampleDetail(example: example)
                        } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(example.title).font(.headline)
                                Text(example.description).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                            }.padding(.vertical, 4)
                        }
                    }
                }
            }
            .searchable(text: $search, prompt: "Search catalogue")
            .navigationTitle("Home")
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Done") { dismiss() } } }
        }
    }
}

private struct CatalogExampleDetail: View {
    let example: CatalogExample
    @State private var store: A2UISurfaceStore?
    @State private var errorMessage: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(example.description).foregroundStyle(.secondary)
                if let store {
                    A2UISurfaceContainer(store: store)
                        .frame(maxWidth: .infinity, alignment: .leading)
                } else if let errorMessage {
                    ContentUnavailableView("Unable to render example", systemImage: "exclamationmark.triangle", description: Text(errorMessage))
                } else {
                    ProgressView()
                }
            }.padding()
        }
        .navigationTitle(example.title)
        .navigationBarTitleDisplayMode(.inline)
        .task {
            do { store = try A2UISurfaceStore(json: example.messages()) }
            catch { errorMessage = error.localizedDescription }
        }
    }
}

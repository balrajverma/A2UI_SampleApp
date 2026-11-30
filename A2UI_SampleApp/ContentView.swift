import SwiftUI

struct ContentView: View {
    @StateObject private var chat = ChatViewModel()
    @State private var showHome = false
    private let ink = Color(red: 0.12, green: 0.17, blue: 0.22)
    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(alignment: .leading, spacing: 22) {
                            if chat.messages.isEmpty { welcome }
                            ForEach(chat.messages) { item in message(item).id(item.id) }
                            if chat.busy { HStack { ProgressView(); Text("Creating your UI…").font(.subheadline).foregroundStyle(.secondary) }.padding(.leading, 8) }
                        }.padding(.horizontal, 20).padding(.vertical, 24)
                    }
                    .onChange(of: chat.messages.count) { _, _ in if let id = chat.messages.last?.id { withAnimation { proxy.scrollTo(id, anchor: .bottom) } } }
                }
                composer
            }
            .background(Color(red: 0.97, green: 0.97, blue: 0.95))
            .navigationTitle("Canvas Chat")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarLeading) { Button { showHome = true } label: { Image(systemName: "house") }.accessibilityLabel("Home and UI catalogue") }; ToolbarItem(placement: .topBarTrailing) { Button { chat.restartChat() } label: { Image(systemName: "arrow.counterclockwise") }.disabled(chat.busy).accessibilityLabel("Restart chat") }; ToolbarItem(placement: .topBarTrailing) { Button { chat.showSettings = true } label: { Image(systemName: "slider.horizontal.3") }.accessibilityLabel("Settings") } }
            .sheet(isPresented: $chat.showSettings) { settings }
            .sheet(isPresented: $showHome) { CatalogHomeView { chat.send($0) } }
        }.tint(Color(red: 0.08, green: 0.43, blue: 0.40))
    }
    private var welcome: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("A2UI PLAYGROUND").font(.system(size: 11, weight: .bold, design: .rounded)).tracking(1.5).foregroundStyle(.teal)
            Text("Your ideas,\nrendered live.").font(.system(size: 35, weight: .semibold, design: .rounded)).tracking(-1.2).foregroundStyle(ink)
            Text(chat.mode == .server ? "Explore demo accounts, rewards, meetings, and payments." : chat.mode == .sample ? "Ask for a catalogue example, such as a card or login form." : "Ask a question and watch the answer take shape as a native interface.").font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 8) { Circle().fill(.teal).frame(width: 6, height: 6); Text(chat.mode.caption).font(.caption.weight(.medium)).foregroundStyle(.secondary) }.padding(.top, 4)
            Text("TRY ASKING").font(.system(size: 10, weight: .bold)).tracking(1.3).foregroundStyle(.secondary).padding(.top, 20)
            ForEach(chat.mode == .server ? ["Hi", "Show my reward balance", "Schedule a meeting"] : chat.mode == .sample ? ["Show me a card design", "Show my account balance", "Create a login form"] : ["Plan a relaxing weekend", "Explain the solar system", "Create a healthy morning routine"], id: \.self) { suggestion in
                Button { chat.send(suggestion) } label: { HStack { Text(suggestion); Spacer(); Image(systemName: "arrow.up.right") }.font(.subheadline.weight(.medium)).foregroundStyle(ink).padding(15).background(.white, in: RoundedRectangle(cornerRadius: 14)) }.buttonStyle(.plain)
            }
        }.padding(.top, 10)
    }
    private func message(_ item: ChatMessage) -> some View {
        HStack(alignment: .top, spacing: 10) {
            if item.isUser { Spacer(minLength: 35) }
            else { Image(systemName: "sparkle").font(.caption.weight(.bold)).foregroundStyle(.white).frame(width: 30, height: 30).background(Color.teal, in: RoundedRectangle(cornerRadius: 10)) }
            VStack(alignment: .leading, spacing: 12) {
                Text(item.text).font(.subheadline).foregroundStyle(item.isUser ? .white : ink)
                if let store = item.surface { A2UISurfaceContainer(store: store).padding(14).background(Color(red: 0.96, green: 0.98, blue: 0.97), in: RoundedRectangle(cornerRadius: 14)) }
                if !item.options.isEmpty && chat.messages.last?.id == item.id {
                    ForEach(item.options, id: \.self) { option in
                        Button(option) { chat.send(option) }
                            .buttonStyle(.bordered)
                            .disabled(chat.busy)
                    }
                }
            }.padding(14).background(item.isUser ? Color(red: 0.10, green: 0.32, blue: 0.30) : .white, in: RoundedRectangle(cornerRadius: 18))
            if !item.isUser { Spacer(minLength: 10) }
        }
    }
    private var composer: some View {
        HStack(alignment: .bottom, spacing: 10) {
            TextField("Ask anything…", text: $chat.prompt, axis: .vertical).lineLimit(1...4).padding(.leading, 4).padding(.vertical, 10)
            Button { chat.send() } label: { Image(systemName: "arrow.up").font(.headline).foregroundStyle(.white).frame(width: 40, height: 40).background(Color.teal, in: RoundedRectangle(cornerRadius: 12)) }.disabled(chat.busy || chat.prompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }.padding(8).background(.white, in: RoundedRectangle(cornerRadius: 18)).padding(.horizontal, 20).padding(.vertical, 12)
    }
    private var settings: some View {
        NavigationStack {
            Form {
                Section("Response source") { Picker("Mode", selection: $chat.mode) { ForEach(SourceMode.allCases) { mode in Text(mode.rawValue).tag(mode) } }; Text(chat.mode.caption).font(.caption).foregroundStyle(.secondary) }
                Section("Local server") { TextField("Server URL", text: $chat.serverURL).textInputAutocapitalization(.never).keyboardType(.URL).autocorrectionDisabled(); Text("Simulator: http://127.0.0.1:3000/chat. On a physical device, use your Mac’s LAN address and set HOST=0.0.0.0 in the server’s .env file.").font(.caption).foregroundStyle(.secondary) }
                Section("Gemini") { SecureField("API key (session only)", text: $chat.apiKey).textInputAutocapitalization(.never).autocorrectionDisabled(); TextField("Model", text: $chat.model).textInputAutocapitalization(.never).autocorrectionDisabled(); Text("For Gemini API mode, enter a session key to call Google directly, or leave it blank to use the server’s .env key.").font(.caption).foregroundStyle(.secondary) }
                Section { Link("A2UI documentation", destination: URL(string: "https://a2ui.org/quickstart/step-by-step/")!); Link("Get A2UI help", destination: URL(string: "https://a2ui.org/get-help/")!) }
            }.navigationTitle("Connections").navigationBarTitleDisplayMode(.inline).toolbar { Button("Done") { chat.showSettings = false } }
        }
    }
}


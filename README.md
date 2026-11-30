# Canvas Chat: A2UI on iOS

A SwiftUI chat sample using the official A2UI Swift Core and SwiftUI Basic Catalog renderer. Each assistant response owns a message processor and renders an A2UI v1.0 surface in the conversation.

## Run

Open `A2UI_SampleApp.xcodeproj` in Xcode with an iOS simulator or a signed device selected. Xcode resolves the `a2ui-project/a2ui` Swift package. Build and run. The project currently targets the iOS version configured in its Xcode project (27.2).

Choose the response source in **Connections** (the sliders icon). Local server is the default and the last selected source is saved:

- **Static JSON** matches names and keywords against all bundled catalogue examples. Try “weather”, “flight status”, “music player” or “show my account balance”. It chooses a bundled example; it does not generate new content.
- **Local server** sends the prompt to the local `/chat` SSE endpoint. The server uses an optional Ollama model to generate A2UI locally, or matches all bundled catalogue examples by keyword if no local model is configured. Local server mode never calls Gemini, even if `.env` contains a Gemini key. Run `node server/server.js` (Node 18+). The simulator can use `http://127.0.0.1:3000/chat`; on a device use your Mac's local network address and set `HOST=0.0.0.0` in `.env`. The server defaults to `127.0.0.1`; enabling network access exposes this unauthenticated development endpoint to your local network.
- **Gemini API** generates an interface using Gemini. Enter a session key in Connections to call Google directly, or leave that field blank to use the server's `.env` key through the `/gemini` SSE endpoint. The direct mode streams Gemini's text and parses the complete A2UI JSON array; the server mode returns A2UI SSE events after generation completes.

### Guided local chat

See [SSE_CHAT_GUIDE.md](SSE_CHAT_GUIDE.md) for supported questions, responses, and session behavior.

Start the server and choose **Local server**. Say “Hi”, then pick a suggested topic or enter a catalogue name. Confirm “Yes” to show its interactive example, or “No” to choose another topic. Unrecognized answers repeat the current question. Use the restart button or type “restart” to clear the conversation and begin a new session. Sessions live in server memory and expire after 30 minutes of inactivity; restarting the Node process also clears them. The guided chat uses predefined catalogue examples and does not call an LLM or perform banking or reservation transactions.

### Local SSE contract

The endpoint accepts `POST /chat` with `{"prompt":"...","sessionId":"unique-session-id"}`, `Content-Type: application/json` and `Accept: text/event-stream`. It responds with `Content-Type: text/event-stream`. Send events in order, separated by a blank line:

```text
event: reply
data: {"text":"Here is your card."}

event: a2ui
data: {"version":"1.0","createSurface":{"surfaceId":"main","catalogId":"https://a2ui.org/specification/v1_0/catalogs/basic/catalog.json"}}

event: a2ui
data: {"version":"1.0","updateComponents":{"surfaceId":"main","components":[{"id":"root","component":"Text","text":"Hello"}]}}

event: done
data: {}

```

Each `a2ui` event contains one complete protocol message and is applied to the current response surface immediately. A conversational turn may have no `a2ui` events. An optional `reply` event contains chat text; `options` carries suggested responses as `{"items":["Yes","No"]}`; `error` carries `{"message":"..."}`. The `done` event is required. The client does not currently send action events or conversation history to the agent. The sample server is for local development and has no authentication. Production deployments need authentication, validation, privacy controls, and secure key management.

The original examples come from the [A2UI repository at revision 7a776e7](https://github.com/a2ui-project/a2ui/tree/7a776e7a476b61215ec68c6511f3b8f1921d6e24/catalogs/basic/v1/examples), licensed under Apache 2.0. Their buttons show demo notices and do not perform real transactions.

### Configure Gemini on the local server

1. Create a key in [Google AI Studio](https://aistudio.google.com/apikey).
2. Put it in the project-root `.env` file as `GEMINI_API_KEY=your_key` (without quotes or spaces). Optionally change `GEMINI_MODEL`; the default is `gemini-2.5-flash`.
3. Run `node server/server.js` from the project root, select **Gemini API** in the app's Connections settings, leave the in-app key field blank, and send a question. Restart the server after changing `.env`.

For Gemini API mode, the server sends each question to Gemini, asks for an A2UI Basic Catalog layout, checks the basic message structure, and forwards the messages through SSE. It waits for Gemini's full JSON before sending A2UI events. Each request is independent: no conversation history, tools, external agent or real business action is configured. A key authenticates a model request; building an agent requires adding orchestration and explicitly configured tools. A2UI output can still be invalid, blocked or incomplete. Requests consume Gemini quota and may incur charges according to your Google account. The `.env` file is Git-ignored and not included in the app bundle. Use a dedicated backend with authentication and proper secret management for production.

## Code guide

- `Models/EmbeddedA2UIExample.swift`: the list of selectable examples and the loader for the upstream JSON files. `SampleJSON/` contains the actual A2UI message streams and their `updateDataModel` values. Components bind to those values with `@path`.
- `Models/ChatMessage.swift` and `Models/ChatViewModel.swift`: source selection, chat messages and conversation state.
- `server/gemini.js`: server-side Gemini request and basic response checks. `Services/RemoteUIService.swift`: iOS server and Gemini requests; `RemoteUIConfiguration` holds the URL, model name and session key entered by the user.
- `Rendering/A2UISurfaceStore.swift`: parses messages through the SDK and rejects a surface with no root. `A2UISurfaceContainer.swift` mounts it in SwiftUI.
- `ContentView.swift`: the native chat interface and connection settings.

The four example JSON files come from the [A2UI repository at revision 7a776e7](https://github.com/a2ui-project/a2ui/tree/7a776e7a476b61215ec68c6511f3b8f1921d6e24/catalogs/basic/v1/examples), licensed under Apache 2.0. They contain demo data and their buttons display a local event notice; they do not execute transactions or authenticate anyone.

To inject your own app data, replace the `value` object in the selected JSON file, or return an `updateDataModel` message from an agent. Bind component properties to matching paths. The embedded and Gemini modes use a complete A2UI message array. The local server mode accepts one A2UI message per SSE event. All modes use the Basic Catalog.

# Canvas Chat sample app and local server

Canvas Chat is a SwiftUI app that displays native A2UI v1.0 interfaces inside chat replies. A user types a prompt or taps a suggestion. The response source determines whether the app loads a bundled example, follows a guided server conversation, or asks Gemini to generate a layout.

## Run the app

1. Open [A2UI_SampleApp.xcodeproj](A2UI_SampleApp.xcodeproj) in Xcode and run the app on an iOS simulator or signed device. Xcode resolves the A2UI Swift package.
2. Open **Connections** using the sliders icon and choose the response source.
3. For **Local server**, run `node server/server.js` from the repository root with Node.js 18 or newer. In the simulator, set **Server URL** to `http://127.0.0.1:3000/chat`. For a physical device, set `HOST=0.0.0.0` in the server's `.env`, restart the server, and use `http://<Mac-LAN-IP>:3000/chat` on the same network.
4. For **Gemini API**, either enter an API key in **Connections** for the current app session or leave the field blank to use the server. For server-backed Gemini, copy [.env.example](.env.example) to `.env`, set `GEMINI_API_KEY` and optionally `GEMINI_MODEL`, and restart the server. Keep **Server URL** pointed at `/chat`; the app derives the sibling `/gemini` URL.

## What to enter and what comes back

| Response source | Example input | What the user sees |
| --- | --- | --- |
| **Static JSON** (`SourceMode.sample`) | `flight status` | A short assistant reply and a bundled Flight Status surface with demo data. An unmatched prompt produces a text reply suggesting catalogue names. |
| **Local server** (`SourceMode.server`, the default) | `Hi` → **Accounts & spending** → **Check balance** → **Yes** | A main menu, an accounts submenu, a confirmation prompt, and then an Account Balance card using demo data. Reply options are tappable and can also be typed. |
| **Gemini API** (`SourceMode.ai`) | `Explain the solar system in a short card` | An assistant reply and a generated native layout such as a card with a heading and explanatory text. Layout and content vary by generation. |

The **Home** button opens `CatalogHomeView`. Selecting a catalogue row previews its bundled surface directly. The **Try in chat** buttons send prompts through the selected response source.

In Local server mode, try `Schedule a meeting` followed by `Yes` to see a card with date and topic fields. Typing into those fields changes the surface's local state. Tapping its review button shows a demo action notice. The restart button clears the transcript and creates a fresh session ID. In Local server mode it also sends `Hi` to open the menu.

## iOS architecture

```mermaid
flowchart LR
    User["Typed prompt or tapped suggestion"] --> View["ContentView"]
    View --> VM["ChatViewModel.send"]
    VM --> Static["CatalogMatcher and bundled JSON"]
    VM --> Remote["RemoteUIService"]
    Remote --> Chat["Node POST /chat"]
    Remote --> ServerGemini["Node POST /gemini"]
    Remote --> DirectGemini["Google streamGenerateContent"]
    Static --> Store["A2UISurfaceStore and MessageProcessor"]
    Remote --> Store
    Remote --> Reply["ChatMessage text and options"]
    Store --> Surface["A2UISurfaceContainer and SwiftUI Surface"]
```

| Code | Responsibility |
| --- | --- |
| `A2UI_SampleAppApp` and `ContentView` | Launch the app and display the transcript, composer, options, and connection settings. The composer binds to `chat.prompt`. Tapping an option calls `chat.send(option)`. [App entry point](A2UI_SampleApp/A2UI_SampleAppApp.swift), [ContentView.swift](A2UI_SampleApp/ContentView.swift) |
| `ChatViewModel.send(_ input:)` | Trims the prompt, adds the user's `ChatMessage`, and selects a response path using `mode`. `busy` guards against overlapping sends. `sessionId` ties guided requests to the same server conversation. [ChatViewModel.swift](A2UI_SampleApp/Models/ChatViewModel.swift) |
| `ChatMessage` | Stores the visible reply `text`, optional `surface`, and array of chat `options`. `ContentView` shows the options on the latest message. [ChatMessage.swift](A2UI_SampleApp/Models/ChatMessage.swift) |
| `CatalogMatcher.match(_ prompt:)` and `CatalogExample.messages()` | Score titles, IDs and keywords from `catalog-index.json`, find the matching bundled file, and extract its `messages` array. [CatalogMatcher.swift](A2UI_SampleApp/Models/CatalogMatcher.swift), [CatalogExample.swift](A2UI_SampleApp/Models/CatalogExample.swift), [catalog-index.json](A2UI_SampleApp/SampleJSON/catalog-index.json) |
| `RemoteUIService.streamServer` and `streamGemini` | Use `streamServer` for the Node routes. Use `streamGemini` for a direct Google request when the app has a session API key. Direct Gemini output is assembled from provider response chunks into a JSON array. [RemoteUIService.swift](A2UI_SampleApp/Services/RemoteUIService.swift) |
| `A2UISurfaceStore.apply(_ json:)` | Parses each A2UI envelope with `MessageParser` and passes it to a per-reply `MessageProcessor` registered with `BasicCatalog.allCatalogs`. `ensureRenderable()` checks for a surface and a component with ID `root`. [A2UISurfaceStore.swift](A2UI_SampleApp/Rendering/A2UISurfaceStore.swift) |
| `A2UISurfaceContainer` | Renders each surface from `processor.surfaceGroupModel.surfacesMap` through the SDK's SwiftUI `Surface` and `BasicCatalogImplementation.allCatalogs`. `SurfaceEventHandler` displays action notices in the app. [A2UISurfaceContainer.swift](A2UI_SampleApp/Rendering/A2UISurfaceContainer.swift) |

In A2UI, `createSurface` identifies a surface and its catalogue, `updateComponents` describes a component tree whose children refer to component IDs, and `updateDataModel` supplies values for bound properties where used. The chat bubble and its reply options are ordinary SwiftUI views. The card or form inside the bubble is the A2UI surface.

## Local server architecture

[server.js](server/server.js) uses Node's HTTP server and defaults to `127.0.0.1:3000`. Opening `GET /` or `GET /chat` in a browser shows a reachability page. The app sends chat turns with POST.

| Route | Request body | Processing and output |
| --- | --- | --- |
| `POST /chat` | `{"prompt":"Hi","sessionId":"guide-demo"}` | Calls `respond(sessionId, prompt, selectExample, catalogIndex)`. Sends reply text and options, plus A2UI envelopes when the user confirms a supported demo. |
| `POST /gemini` | `{"prompt":"Explain the solar system in a short card"}` | Calls `generateA2UI(prompt, { apiKey, model, signal })` using the server key. Sends reply text and the validated generated A2UI envelopes. The app includes a `sessionId` in this request as well, but generation uses only the current prompt. |

### Guided chat on `/chat`

1. `respond()` looks up the current session in the in-memory `sessions` map. It tracks `stage`, the `pending` demo selection, and `cataloguePage`. Sessions expire after 30 minutes of inactivity and the map holds up to 500 sessions. Restarting the server clears them. [conversation.js](server/conversation.js)
2. A greeting returns menu options. A supported finance request or catalogue match sets `stage` to `confirm` and stores the selected demo in `pending`. `Yes` returns that selection, while `No` or `Main menu` clears it. Use **Explore UI catalogue** to browse example titles and **More examples** to page forward. [conversation.js](server/conversation.js)
3. When `result.finance` is set, `makeFinanceSurface(id)` builds a card from the predefined `examples` data, with text fields where applicable. When `result.example` is set, the server reads that example's `messages` array from `A2UI_SampleApp/SampleJSON/`. Finance forms and buttons are for local interaction with demo data. [finance-surfaces.js](server/finance-surfaces.js), [server.js](server/server.js)

The checked-in `local-agent.js` contains an Ollama helper. The active HTTP routes do not call it. Configuring `OLLAMA_MODEL` therefore leaves the guided `/chat` behavior unchanged. [local-agent.js](server/local-agent.js), [server.js](server/server.js)

### UI generation on `/gemini`

`generateA2UI()` sends the prompt and formatting instructions to Gemini's `generateContent` API. It parses the returned JSON and calls `validateMessages()`. The validator expects two v1.0 envelopes for surface `main` in order: `createSurface` for the Basic Catalog, then `updateComponents` with a `root` component. The server allows `Card`, `Column`, `Row`, `Text`, `Divider`, and `Icon`. The Swift SDK processes the validated envelopes when the app receives them. [gemini.js](server/gemini.js)

### How a server reply reaches the chat

| SSE event | Data | App behavior |
| --- | --- | --- |
| `reply` | `{"text":"Hello! What would you like to explore?"}` | Sets the assistant bubble text. |
| `options` | `{"items":["Yes","No","Main menu"]}` | Adds tappable reply options. |
| `a2ui` | One A2UI envelope | Applies it to the current reply's `A2UISurfaceStore`. |
| `done` | `{}` | Marks a successful turn complete. A reply without a surface is valid on `/chat`. |
| `error` | `{"message":"..."}` | Surfaces the failure in the assistant bubble. |

The server writes each event as a separate SSE frame. The current Swift client uses `URLSession.shared.data(for:)` in `readEvents`, so it waits for the HTTP body to finish before dispatching the frames in order. Users will see a loading state while the response is pending, followed by the reply and any surface.

To see the protocol without the app, run these commands against the running server. Reuse the same `sessionId` for both requests. The first returns confirmation options. The second returns the demo card.

```sh
curl -NsS http://127.0.0.1:3000/chat \
  -H 'Content-Type: application/json' \
  -d '{"prompt":"Check balance","sessionId":"guide-demo"}'

curl -NsS http://127.0.0.1:3000/chat \
  -H 'Content-Type: application/json' \
  -d '{"prompt":"Yes","sessionId":"guide-demo"}'
```

# iOS architecture: A2UI-powered customer experiences

**Status:** architecture and adoption guide for the Canvas Chat sample. Reviewed against the A2UI documentation available on 23 November 2026. The sample is a proof of concept; its iOS build and runtime have not yet been verified with Xcode. This document distinguishes framework capabilities, what the sample implements, and proposed production architecture.

## 1. What A2UI adds to an iOS app

A2UI is a JSON protocol for an agent to describe a UI using components the application already knows how to render. The iOS app owns the navigation, chat shell, authentication, design system, and permitted actions. The agent can select and arrange approved components inside a **surface**, such as a card within a chat response. SwiftUI renders that description as native views.

This can make an answer easier to act on: a customer asking about spending might receive a categorized summary and suggested next questions, while a shopper asking for a gift could receive a comparison of available products. The value comes from combining a natural-language entry point with structured, contextual UI. A2UI itself is neither an LLM nor a source of financial or product truth.

## 2. Architecture at a glance

```mermaid
flowchart LR
    User[Customer] --> Shell[Native SwiftUI chat and navigation]
    Shell --> Coordinator[Conversation coordinator]
    Coordinator --> Provider[Response provider]
    Provider --> Static[Static A2UI JSON]
    Provider --> Local[Local agent endpoint]
    Provider --> LLM[Model or agent service]
    Static --> Messages[A2UI messages]
    Local --> Messages
    LLM --> Messages
    Messages --> Processor[A2UI MessageProcessor]
    Processor --> State[Surface state and data model]
    State --> Surface[SwiftUI Surface and catalog]
    Surface --> User
    Surface -. proposed action routing .-> Coordinator
```

The dashed action path is a **future integration**, not a feature of this sample. Production deployments should normally put an authenticated backend between the app and model, with policy checks and access to trusted domain services.

### Current sample flow

1. `ContentView` displays the conversation, composer and connection settings, including the source selector. `ChatViewModel` accepts one question and requests a response from the selected source.
2. Static mode matches chat text to one of four bundled upstream Basic Catalog examples. Local mode posts `{ "prompt": "..." }` to `/chat`; the supplied Node server matches the question to a bundled example and streams its messages over SSE. Gemini mode calls Google's API directly and asks for JSON using a small subset of the Basic Catalog.
3. `A2UISurfaceStore` creates an A2UI `MessageProcessor`, parses each message and applies it; demo actions show a local notice. `A2UISurfaceContainer` mounts the resulting surface using the official SwiftUI Basic Catalog.
4. Each response gets its own processor and surface state. The chat text around the surface is native application UI.

Implementation: [ContentView.swift](A2UI_SampleApp/ContentView.swift), [sample server](server/server.js), and [run instructions](README.md).

## 3. What the Swift SDK provides

The official [Swift implementation](https://github.com/a2ui-project/a2ui/tree/main/swift) supports iOS/iPadOS 17+ and macOS 14+; the existing sample project currently targets iOS 27.2. SDK support for an OS version does not itself verify this project's build or deployment settings. The [SDK overview](https://a2ui.org/concepts/sdks/) describes these layers:

| Package product | Responsibility | How the iOS app uses it |
| --- | --- | --- |
| `A2UISwiftCore` | Protocol models, parsing, message processing, surface state, data bindings and expression evaluation. The product exposes `A2UICore` and `A2UIJSON` modules. | Parse and apply received messages with `MessageParser` and `MessageProcessor`. |
| `BasicCatalog` | Definitions and functions for the standard component catalog. | Register supported catalog definitions with the processor. |
| `A2UISwiftUI` | SwiftUI adapter, including `Surface` and component rendering infrastructure. | Mount a surface in the app's view hierarchy. |
| `BasicCatalogSwiftUI` | SwiftUI implementations of Basic Catalog components. | Supply the matching renderer catalog to `Surface`. |

The Basic Catalog includes layout and content components such as `Row`, `Column`, `List`, `Card`, `Text` and `Image`, along with controls such as `Button`, `TextField`, `CheckBox`, `ChoicePicker`, tabs and modal components. It also defines functions for formatting and validation. The [Basic Catalog guide](https://a2ui.org/specification/v1.0-basic-catalog/) and the SDK version in use are the source of truth for exact component properties and support. A component being available in the SDK does not mean the sample's model prompt uses it or that the sample handles its actions.

### Protocol and state

The v1.0 agent-to-renderer messages include `createSurface`, `updateComponents`, `updateDataModel`, and `deleteSurface`. Components reference other components by ID; a surface has a catalog and its own data model. Data bindings can keep displayed values in sync with state. The app processes local-server messages incrementally over SSE and creates a fresh processor per assistant response. Gemini text streams over SSE but is parsed after the complete JSON array arrives. See [messages](https://a2ui.org/concepts/messages/) and the [v1.0 specification](https://a2ui.org/specification/v1.0-a2ui/).

### Basic integration pattern

Add the official Swift package and its four products to the app target. The SDK documents version `0.11.0` with an up-to-next-minor requirement in its installation example; pin and test a release deliberately in production. On the main actor, register matching catalogs, parse each incoming message in order, and render the resulting `SurfaceViewModel` with `Surface`. The SDK's [core example](https://github.com/a2ui-project/a2ui/tree/main/swift/core#2-usage-example) and [SwiftUI example](https://github.com/a2ui-project/a2ui/tree/main/swift/swiftui#2-usage-example) show the supported APIs.

The host should also define surface lifecycle, handle parse and processing errors, route outbound events, and clean up state. Catalog registration is a contract: an agent must emit the version, catalog ID, component names and properties the app actually supports. A successful HTTP response or `createSurface` alone does not prove that a complete, valid UI rendered.

## 4. Injecting a custom model

“Model” can mean three different things in this architecture:

### A. A different language model or agent

A2UI does not require a particular LLM. In the sample, `RemoteUIService.requestGemini` is a hard-coded provider and the local endpoint is already an integration seam for a different agent. An alternative agent can accept the app's prompt and return the documented `reply` plus A2UI `messages` array. It must produce valid messages for the catalog the iOS app supports; changing the model name alone only selects a Gemini model, not an arbitrary provider.

For a maintainable app, extract the switch in `ChatViewModel` behind an injected provider interface, for example:

```swift
// Illustrative application abstraction, not an A2UI SDK API.
protocol UIResponseProvider {
    func respond(to request: ConversationRequest) async throws -> UIResponse
}
```

Implement a static provider, an authenticated agent provider, and test doubles. `ConversationRequest` should carry an opaque conversation ID, the user's text, and negotiated app/catalog capabilities; `UIResponse` can carry reply text and A2UI messages. Inject the provider into the conversation coordinator at composition time. Keep credentials and model-specific request formats in the backend in a customer-facing deployment. The backend can choose among providers, apply policy, retrieve authorized data, validate output, and return the same A2UI contract. An on-device model could also implement this interface if it can reliably produce the required messages and meet device, privacy and performance requirements; the current app does not implement one.

### B. Application or business data model

A Swift `Account`, `Transaction`, or `Product` is not automatically an A2UI data model. Map only the authorized, presentation-safe fields into a surface's JSON data model, then bind catalog component properties to paths in that model. Update it with `updateDataModel` messages or the SDK's supported state APIs. Keep authoritative balances, prices, inventory and entitlements in trusted services; do not treat a model-generated value as the system of record. Consider field-level access, stale data, currency precision and explicit refresh behavior.

### C. A custom visual component or design-system model

A catalog defines which components and functions an agent can request. To introduce a `ProductCard` or `AccountSummary`:

1. Define a versioned component schema and a stable catalog ID, including permitted properties and action semantics.
2. Implement its native SwiftUI rendering using the SDK's `ComponentImplementation`, backed by the existing iOS design system. Register the corresponding catalog with the processor and renderer.
3. Make the same catalog contract available to the agent and validate generated messages against it. Include examples and tests for valid and invalid payloads.
4. Route actions through an app-owned coordinator. Recheck authorization and business rules on the server before any consequential operation.

The [SwiftUI custom-component example](https://github.com/a2ui-project/a2ui/tree/main/swift/swiftui#3-creating-custom-swiftui-components), [Swift core catalog example](https://github.com/a2ui-project/a2ui/tree/main/swift/core#3-registering-custom-components-and-functions), and [catalog guide](https://a2ui.org/concepts/catalogs/) describe the SDK extension points. Decide catalog versioning and backwards compatibility before shipping; an installed app cannot render a component introduced only on the server.

## 5. Current limitations

### This sample

- **Not yet verified as a running iOS app:** Swift syntax was parsed and the Node endpoint was exercised, but package resolution, iOS compilation, rendering, device networking and Gemini responses have not been verified in Xcode.
- **Single-turn requests:** no conversation history, user-facing cancellation, retry strategy, or persistent chat. Local A2UI messages stream over SSE; Gemini response text is accumulated before rendering. A separate processor is created per assistant message; there is no shared conversation surface lifecycle.
- **Limited output and validation:** the Gemini prompt describes a small catalog subset; the model can return malformed or unsupported JSON. The sample catches parsing errors and checks that a surface exists, but does not implement a complete server-side schema, graph and business-policy validation pipeline or guarantee a visible root. The local server selects a bundled example by keyword; it is not an intelligent agent.
- **No action round trip:** the sample displays a local notice for surface actions; it does not forward them to an agent or map them to application workflows. Interactive components should not be assumed to complete a business operation.
- **Demo security:** direct Gemini calls use a user-entered key in memory; local HTTP server has no authentication and listens on the local network. There is no production identity, audit trail, consent, data minimization, rate limiting or sensitive-data policy.
- **UX and resilience:** no offline state, persisted sessions, structured error recovery, model/source attribution, accessibility audit or generated-layout quality evaluation. The app's layout and Dynamic Type support need device testing.

### SDK and protocol considerations

- The official repository currently describes SwiftUI as **alpha** in its [A2UI skill guidance](https://github.com/a2ui-project/a2ui/blob/main/skills/a2ui/SKILL.md). Assess the exact pinned release, compatibility, issue tracker and release notes before production adoption; do not assume every capability or behavior matches other renderers.
- The SwiftUI renderer README documents specific accessibility limitations, including SwiftUI behavior around group hints and hidden subtrees. Test VoiceOver, Dynamic Type, localization and focus with the exact components and OS versions you support. See [SwiftUI accessibility notes](https://github.com/a2ui-project/a2ui/tree/main/swift/swiftui#accessibility).
- A2UI constrains the vocabulary of UI, not whether the agent's content is factually correct, suitable for a customer, or authorized. The host and backend remain responsible for those decisions.
- Model-generated structures may fail validation, be slow or inconsistent, and change quality when model versions change. Schema validation is necessary but does not establish factual correctness or usability.
- Catalog changes and protocol versions require coordinated rollout, capability negotiation, fallbacks and regression tests across installed app versions. Measure large surfaces, incremental updates, memory and network behavior on real devices.

## 6. Customer use cases and value

| Area | Suitable initial experience | Customer value | Boundary |
| --- | --- | --- | --- |
| Banking | Explain a transaction or present an authenticated spending breakdown with filters and source dates. | Makes complex account information easier to explore. | Calculate figures from trusted services; do not let generated text invent balances or advice. |
| Banking | Guide a customer through finding card controls or preparing a support request. | Reduces navigation and helps customers describe their issue. | Open existing native flows; require explicit confirmation and authorization for changes. |
| Retail | Compare a small set of eligible products with real prices, availability and delivery estimates. | Turns a broad question into a useful, structured shortlist. | Retrieve fresh data; label availability and avoid unsupported claims. |
| Retail | Explain order status, returns eligibility and next steps. | Makes support information relevant to the customer's current order. | Check identity and policy in backend systems; do not promise an unverified refund. |
| Both | Adaptive onboarding, contextual help, education and discovery. | Surfaces the next useful step in the customer's own words. | Preserve accessible, predictable navigation and provide a human or standard flow. |

Start with read-only, grounded experiences where outcomes can be checked. Avoid allowing the model to independently initiate payments, trades, credit decisions, order cancellation or refunds. Those journeys need deterministic policy enforcement, authenticated native confirmation and auditable execution; legal, risk and product teams should decide suitability for their jurisdiction and service.

## 7. Recommended production architecture

1. **Native host:** authenticated SwiftUI shell, accessible chat, conversation coordinator, approved design-system components, explicit loading/error/fallback states, and a bounded action router. Keep critical confirmation and authentication screens under deterministic app control.
2. **Authenticated backend/orchestrator:** session and authorization checks, conversation state, catalog negotiation, model routing, prompt construction, policy enforcement, rate limits and observability. Separate tenant and customer data. Treat retrieved documents and user text as untrusted input.
3. **Trusted domain services:** fetch balances, transaction details, catalog, inventory or order state with least privilege. Apply business rules and generate authoritative action previews outside the LLM. Restrict what is sent to the model and redact sensitive fields where possible.
4. **A2UI generation and validation:** generate against the exact supported catalog, validate message envelopes, component schemas, references and allowed actions, and impose size/depth/time limits. Reject or repair invalid output and fall back to a safe native/text response. Test whether the chosen SDK validation settings meet these needs; the sample does not configure a full validation pipeline.
5. **Action boundary:** translate a user gesture to a typed intent; validate it server-side against the current user, data, policy and state. For consequential actions, present an app-owned preview and explicit confirmation, apply appropriate authentication, use idempotency, and record the outcome. The agent never gets direct authority to execute a transaction merely by emitting UI.
6. **Privacy and operations:** use HTTPS, managed credentials, short-lived session tokens, retention limits, redacted telemetry and an incident/rollback plan. Evaluate vendor data handling and applicable obligations with the organization's security, privacy, legal and compliance teams.

## 8. Path to onboard AI into the app

1. **Prove rendering:** resolve the SDK in Xcode, build for supported iOS versions, verify the three modes on simulator and device, and add automated tests for valid and invalid message streams. Correct any SDK API or rendering issues found.
2. **Choose one read-only journey:** select a measurable retail or finance question, define the trusted data sources and the baseline native experience, and involve design, accessibility, security and domain owners.
3. **Introduce a backend and provider abstraction:** replace direct customer-device model keys with authenticated orchestration; add conversation state, timeouts, retries and safe fallbacks. Keep model selection independent of the renderer.
4. **Build a small domain catalog:** start with a few approved, accessible components and typed actions. Version the contract, validate it on both sides, and test old app versions against new server releases.
5. **Evaluate before broad release:** create representative and adversarial test sets. Measure task completion, factual grounding, schema and render failures, latency, accessibility, customer satisfaction and human escalation. Review customer outcomes and error rates by relevant segments without collecting unnecessary personal data.
6. **Pilot and expand:** use a limited rollout, monitoring, kill switch and a conventional alternative. Add actions only after read-only quality is established; apply explicit confirmation, authorization and audit for every material state change.

Potential improvements include structured streaming with cancellation, better schema-driven prompts and repair, first-class surface/action lifecycle management, visual regression tests, richer design-system components, localization, model/provider substitution, and privacy-preserving analytics. These are recommendations, not capabilities already delivered by this sample.

## References

- [A2UI step-by-step walkthrough](https://a2ui.org/quickstart/step-by-step/)
- [A2UI SDK overview](https://a2ui.org/concepts/sdks/) and [official Swift implementation](https://github.com/a2ui-project/a2ui/tree/main/swift)
- [A2UI protocol v1.0](https://a2ui.org/specification/v1.0-a2ui/) and [catalogs](https://a2ui.org/concepts/catalogs/)
- [SwiftUI renderer](https://github.com/a2ui-project/a2ui/tree/main/swift/swiftui) and [Swift core](https://github.com/a2ui-project/a2ui/tree/main/swift/core)
- [A2UI Get Help](https://a2ui.org/get-help/)

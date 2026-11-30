# Local SSE chat: supported questions and responses

This guide describes the current **Local server** mode. The Node server uses a small rule-based conversation, with one in-memory state per session. It selects an existing A2UI catalogue example; it does not call an LLM, understand arbitrary questions, access accounts, or create reservations. Values and interactions in the examples are demonstrations.

## Start the chat

Run `node server/server.js`, select **Local server** in the iOS app's Connections, and send `Hi`, `Hello`, `Hey`, or `Start`. The server responds:

> Hello! What would you like to explore?

The app shows suggested choices: **Accounts & spending**, **Rewards**, **Schedule a meeting**, **Cards & payments**, and **Explore UI catalogue**. You may tap a choice or type a request.

## Supported conversations

The greeting offers these menus. You can tap a choice or type a recognized request directly.

| Choice or request | Follow-up choices or demo UI |
| --- | --- |
| Accounts & spending | Check balance, Recent transactions, Spending overview |
| Rewards, reward balance, points | Reward balance or Explore rewards; both lead to a rewards balance demo |
| Schedule a meeting, appointment, reservation | Meeting request form with preferred date and topic |
| Cards & payments | My cards, Transfer money, Pay a bill |
| Explore UI catalogue | Paged list of the bundled catalogue examples; use More examples or Previous examples to navigate |

After selecting a topic, the server asks **“Would you like me to show interactive details for [topic]?”** The choices are Yes, No, and Main menu. Yes returns an A2UI surface; No returns to the main menu. If an answer is not recognized, the server repeats the confirmation. At topic selection, an unrecognized request returns the main menu. Type `main menu`, `home`, `back`, or `cancel` to return to the main menu.

The server recognizes catalogue names and aliases via [catalog-index.json](A2UI_SampleApp/SampleJSON/catalog-index.json). In the catalogue menu, choose an exact displayed example; outside the menu, common financial keywords take priority. This is keyword matching, so requests outside the known vocabulary may not be understood.

### Example: rewards

```text
You:    Hi
Server: Hello! What would you like to explore?
        [Accounts & spending] [Rewards] [Schedule a meeting] ...
You:    Rewards
Server: What would you like to know about rewards?
        [Reward balance] [Explore rewards] [Main menu]
You:    Reward balance
Server: Would you like me to show interactive details for Rewards balance?
        [Yes] [No] [Main menu]
You:    Yes
Server: Here are the Rewards balance details. This is a demo; no real action is performed.
        [A2UI rewards balance surface]
```

The financial surfaces are created by [finance-surfaces.js](server/finance-surfaces.js) and use illustrative values. The meeting, transfer and payment forms accept local input only. Their buttons display a demo notice: they do not send actions to the server or schedule a meeting, transfer money, or make payments. Catalogue examples can include remote images and may need a network connection.

## Restart and session behavior

The app's **restart** button, or typing `restart`, `restart chat`, `restart session`, `start over`, or `reset`, clears the visible conversation and begins a new session with a greeting. The prior server-side session is no longer used and expires after 30 minutes of inactivity. The server also accepts a restart command for the current session directly. Sessions exist only in the Node process: restarting it clears them, and the server retains at most 500, evicting an older session when the limit is reached.

## SSE messages

The app sends `POST /chat` with JSON containing a nonempty `prompt` and a `sessionId`, and requests `text/event-stream`. The server sends one or more SSE events, each terminated by a blank line:

- `reply`: JSON object with a `text` field for the assistant's chat message.
- `options`: JSON object with an `items` array of suggested answers. The iOS app turns these into buttons that send the selected text in the same session.
- `a2ui`: one A2UI v1.0 message. On confirmation, the server sends the selected example's messages in order; the iOS SDK processes them into a native surface.
- `done`: marks a completed turn. A normal greeting or confirmation question can finish without any `a2ui` event.
- `error`: JSON object with a `message` field if the request cannot be completed.

The separate `/gemini` endpoint is used by Gemini API mode when the in-app key field is empty. It is not part of this guided local conversation.

## Running locally

For the iOS simulator, use `http://127.0.0.1:3000/chat`. Keep the Node server running and restart it after changing server code. On a physical iPhone, use the Mac's LAN address and configure `HOST=0.0.0.0` in `.env`; the development server has no authentication, so only expose it on a trusted network. See the [README](README.md) for setup and source options.

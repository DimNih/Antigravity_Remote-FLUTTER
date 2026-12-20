# Companion Bridge (`antigravity_bridge.py`)

Zero-dependency Python 3.10+ bridge that exposes your local Google Antigravity
`ConversationService`, live dev-server preview scanner, and SSE telemetry
stream to the **Antigravity Remote** Flutter client.

## Run

```bash
# Live mode (run inside an Antigravity environment where ANTIGRAVITY_LS_ADDRESS is set)
python3 bridge/antigravity_bridge.py --host 0.0.0.0 --port 8787 --mode desktop

# IDE extension host label
python3 bridge/antigravity_bridge.py --host 0.0.0.0 --port 8787 --mode ide-extension

# Demo mode (no live Antigravity LS required)
python3 bridge/antigravity_bridge.py --demo
```

## Endpoints

| Method | Path | Auth | Description |
| :--- | :--- | :--- | :--- |
| `GET` | `/api/health` | Public | Host metadata, surface mode, LS status |
| `GET` | `/api/conversations` | Bearer | List conversations (`includeArchived`, `pageSize`, `projectId`) |
| `GET` | `/api/conversations/<id>` | Bearer | Conversation state + parsed recent transcript steps |
| `POST` | `/api/conversations` | Bearer | Create a new conversation with optional initial prompt |
| `POST` | `/api/conversations/<id>/prompt` | Bearer | Send an interactive follow-up prompt |
| `PATCH` | `/api/conversations/<id>` | Bearer | Update title, pinned, starred, archived, or tags |
| `DELETE` | `/api/conversations/<id>` | Bearer | Permanently delete a conversation |
| `GET` | `/api/previews` | Bearer | Auto-scan running local dev servers (`3000`–`8888`) |
| `GET` | `/api/events` | Bearer | Server-Sent Events (SSE) realtime telemetry stream |
| `GET` | `/api/projects` | Bearer | List desktop project folders in `--workspace-root` |
| `POST` | `/api/projects/open` | Bearer | Open a project folder in Antigravity, VS Code, Cursor, or Files |
| `GET` | `/api/emulator/status` | Bearer | List available AVDs and running `adb` emulator devices |
| `POST` | `/api/emulator/launch` | Bearer | Launch an Android emulator AVD on the host desktop |
| `GET` | `/api/emulator/frame` | Bearer | Stream live PNG frame via `adb exec-out screencap -p` |

## Tests

```bash
python3 -m unittest discover -s bridge -v
```

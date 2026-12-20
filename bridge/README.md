# Companion Bridge (`antigravity_bridge.py`)

Zero-dependency Python 3.10+ bridge that exposes your local Google Antigravity
`ConversationService` to the **Antigravity Remote** Flutter client.

## Run

```bash
# Live mode (run inside an Antigravity environment where ANTIGRAVITY_LS_ADDRESS is set)
python3 bridge/antigravity_bridge.py --host 0.0.0.0 --port 8787 --mode desktop

# IDE extension label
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
| `PATCH` | `/api/conversations/<id>` | Bearer | Update title, pinned, starred, archived, or tags |
| `DELETE` | `/api/conversations/<id>` | Bearer | Permanently delete a conversation |

## Tests

```bash
python3 -m unittest discover -s bridge -v
```


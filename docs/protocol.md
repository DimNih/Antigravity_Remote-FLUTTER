# Bridge & Pairing Protocol

The **Antigravity Remote** companion bridge translates clean REST & SSE requests
from the Flutter client into local Connect HTTP+JSON calls to Google
Antigravity's `ConversationService` and dev-server preview probes.

## Authentication

- `GET /api/health` is intentionally unauthenticated for connectivity probes.
- All `/api/conversations*`, `/api/previews`, and `/api/events` endpoints require:
  ```http
  Authorization: Bearer <pairing-token>
  ```
- Tokens are validated using constant-time comparison (`secrets.compare_digest`).

## REST & Streaming Endpoints

### `GET /api/health`

```json
{
  "status": "ok",
  "bridgeVersion": "0.4.0",
  "hostName": "dimas-laptop",
  "platform": "linux",
  "mode": "desktop",
  "demo": false,
  "lsConfigured": true,
  "uptimeSec": 142
}
```

### `GET /api/account` &amp; `POST /api/account`

Returns Google account label, plan (`Google AI Pro`), active model, `512K` context window, and `Weekly`/`5h` usage groups for **Gemini Models** and **Claude and GPT models**. `POST /api/account` persists account label, plan, and optional Desktop baseline calibration in `~/.gemini/antigravity/remote_account.json`, and subsequent reads continue tracking live token deltas and countdown timers automatically.

### `GET /api/conversations?pageSize=25&includeArchived=false`

Proxies `product.v1.ConversationService/ListConversations`.

### `GET /api/conversations/<id>`

Proxies `GetConversation` and appends recent entries from
`~/.gemini/antigravity/brain/<id>/.system_generated/logs/transcript.jsonl`
when available on disk.

### `POST /api/conversations`

Creates a new conversation on the target host:

```json
{
  "title": "Fix login timeout",
  "model": "flash",
  "tags": ["bugfix"],
  "prompt": "Investigate and fix the 30s login timeout."
}
```

### `POST /api/conversations/<id>/prompt`

Dispatches an interactive follow-up prompt for an existing session:

```json
{
  "prompt": "Run unit tests and summarize failures"
}
```

Returns a queued simulated reply in `--demo` mode, or dispatches a tagged
follow-up conversation on the live `ConversationService`.

### `PATCH /api/conversations/<id>`

Updates annotations (`title`, `pinned`, `starred`, `archived`, `tags`).

### `DELETE /api/conversations/<id>`

Permanently deletes a conversation.

### `GET /api/previews`

Scans common localhost dev server ports (`3000`, `3001`, `4200`, `5000`, `5173`,
`5174`, `8000`, `8080`, `8081`, `8888`) and returns LAN + Android Emulator
(`10.0.2.2`) preview URLs:

```json
{
  "previews": [
    {
      "id": "prev-port-5173",
      "name": "Vite Dev Server",
      "kind": "web",
      "framework": "Vite Dev Server",
      "port": 5173,
      "url": "http://192.168.1.15:5173",
      "emulatorUrl": "http://10.0.2.2:5173",
      "localUrl": "http://127.0.0.1:5173",
      "status": "live",
      "latencyMs": 4
    }
  ],
  "lanIp": "192.168.1.15",
  "source": "live"
}
```

### `GET /api/events` (SSE)

Streams Server-Sent Events (`text/event-stream`) with live bridge heartbeat
payloads (`timestamp`, `uptimeSec`, `previewsCount`, `lsConfigured`).

## LAN Auto-Discovery (Optional)

The bridge listens on UDP port `8788` for probes containing:

```text
ANTIGRAVITY_REMOTE_DISCOVER_V1
```

and responds with a compact JSON beacon containing `hostName`, `platform`,
`mode`, and `port` (never the pairing token).

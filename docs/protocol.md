# Bridge & Pairing Protocol

The **Antigravity Remote** companion bridge translates clean REST requests from
the Flutter client into local Connect HTTP+JSON calls to Google Antigravity's
`ConversationService`.

## Authentication

- `GET /api/health` is intentionally unauthenticated for connectivity probes.
- All `/api/conversations*` endpoints require:
  ```http
  Authorization: Bearer <pairing-token>
  ```
- Tokens are validated using constant-time comparison (`secrets.compare_digest`).

## REST Endpoints

### `GET /api/health`

```json
{
  "status": "ok",
  "bridgeVersion": "0.1.0",
  "hostName": "dimas-laptop",
  "platform": "linux",
  "mode": "desktop",
  "demo": false,
  "lsConfigured": true,
  "uptimeSec": 142
}
```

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

### `PATCH /api/conversations/<id>`

Updates annotations (`title`, `pinned`, `starred`, `archived`, `tags`).

### `DELETE /api/conversations/<id>`

Permanently deletes a conversation.

## LAN Auto-Discovery (Optional)

The bridge listens on UDP port `8788` for probes containing:

```text
ANTIGRAVITY_REMOTE_DISCOVER_V1
```

and responds with a compact JSON beacon containing `hostName`, `platform`,
`mode`, and `port` (never the pairing token).


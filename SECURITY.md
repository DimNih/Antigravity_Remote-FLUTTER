# Security Policy

## Scope

Antigravity Remote connects mobile, web, and desktop clients to a user's own local Google Antigravity instance via the companion bridge (`bridge/antigravity_bridge.py`).

## Built-in Security Safeguards

- **Bearer Token Authentication:** Every bridge endpoint except `/api/health` requires an explicit `Authorization: Bearer <token>` header validated using constant-time comparison (`secrets.compare_digest`).
- **Local-Only LS Credentials:** `ANTIGRAVITY_CSRF_TOKEN` and `ANTIGRAVITY_LS_ADDRESS` never leave the host machine; the Flutter client only holds the bridge pairing token.
- **Path Traversal Guard:** Transcript loading normalizes `conversation_id` via `Path.name` before reading from `~/.gemini/antigravity/brain/`.
- **Human-in-the-Loop Controls:** Destructive or high-risk actions are surfaced with amber/red risk badges in the client UI.
- **No Cloud Relay:** All traffic stays on your LAN, localhost, or private VPN (e.g., Tailscale / WireGuard). Do **not** expose the bridge directly to the public internet without TLS and a reverse proxy.

## Reporting a Vulnerability

Please report security issues privately via **GitHub Security Advisories** or by opening a minimal non-sensitive issue asking for a private contact channel. Do not post pairing tokens, CSRF tokens, or private transcripts in public issues.


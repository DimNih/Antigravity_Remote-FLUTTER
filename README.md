<div align="center">
  <img src="docs/banner.jpg" alt="Antigravity Remote Banner" width="100%" />

  <br />
  <br />
  <img src="docs/logo.png" alt="Antigravity Remote Logo" width="84" />
  <h1>Antigravity Remote — Desktop, IDE &amp; Mobile</h1>
  <p>
    Open-source cross-platform Flutter client &amp; zero-dependency companion bridge to remotely monitor and control
    <strong>Google Antigravity</strong> sessions running on your laptop, workstation, or IDE extension.
  </p>

  <p>
    <a href="https://github.com/DimNih/Antigravity_Remote/actions/workflows/ci.yml">
      <img src="https://github.com/DimNih/Antigravity_Remote/actions/workflows/ci.yml/badge.svg" alt="CI" />
    </a>
    <a href="https://github.com/DimNih/Antigravity_Remote/releases">
      <img src="https://img.shields.io/badge/release-v0.3.0-5e6ad2" alt="Release v0.3.0" />
    </a>
    <a href="LICENSE">
      <img src="https://img.shields.io/badge/license-MIT-4cb782" alt="MIT License" />
    </a>
    <img src="https://img.shields.io/badge/flutter-3.50%2B-02569B" alt="Flutter 3.50+" />
    <img src="https://img.shields.io/badge/python-3.10%2B-5e6ad2" alt="Python 3.10+" />
    <img src="https://img.shields.io/badge/platforms-Linux%20%7C%20Windows%20%7C%20Web%20%7C%20Android-4cb782" alt="Platforms" />
  </p>
</div>

---

**Antigravity Remote** gives developers a focused, non-generic mission-control interface to check running builds, triage agent checkpoints, inspect semantic diffs, and launch new tasks from **Android**, **Web**, **Linux**, or **Windows**. Designed with restrained obsidian surfaces (`#08090A`), hairline borders, tabular numerals, and Linear/Termius/GitHub Mobile interaction patterns—zero visual clutter.

## Features

| Area | Capabilities |
| :--- | :--- |
| **Triage-First Inbox** | Surfaces pending human-approval checkpoints and failed runs at the top, followed by live active runs and compact inline metrics (`Needs Review`, `Running`, `Sessions`, `Online Hosts`). |
| **Plan-Ahead Roadmap** | Step-by-step execution timeline (`Done`, `Active`, `Blocked`, `Pending`) instead of endless spinners. |
| **Nested Tool Trace** | Collapsible parent-child accordion for commands, file edits, and test runs with monospace output and millisecond durations. |
| **Semantic Diffs & Action Dock** | File-level intent summaries with colored `+/-` diff snippets and a thumb-zone mobile action bar (`Reject`, `Prompt`, `Approve`). |
| **Risk-Tiered Safety Guards** | Explicit `AUTO`, `REVIEW`, and `CRITICAL` badges with confirmation dialogs before approving critical checkpoints. |
| **Adaptive Multi-Platform UI** | Bottom `NavigationBar` on phones, `NavigationRail` on tablet/desktop, and split-pane master-detail view on wide screens (`>= 1040px`). |
| **Desktop & IDE Companion Bridge** | Zero-dependency Python bridge (`bridge/antigravity_bridge.py`) proxying local `ConversationService` Connect HTTP+JSON endpoints with Bearer auth and optional UDP LAN discovery. |
| **Interactive AI Prompt Chat** | Inline prompt composer (`Ask Antigravity to edit, test, or fix…`) inside every session with live conversation bubbles, tool labels, checkpoint logs, and `POST /api/conversations/<id>/prompt`. |
| **Custom Brand & Responsive UI** | Custom emerald-to-indigo app logo across Android, Web, Windows `.ico`, and in-app headers; `ResponsiveFrame` (`maxWidth: 1120`) with adaptive 2-column grids on tablet/desktop/web. |
| **Built-in Simulator** | Explore the complete monitoring and approval workflow immediately without pairing a live laptop. |
| **Live Device Previews** | Auto-scans running local dev servers (`3000`, `5173`, `8000`, `8080`, etc.) via `GET /api/previews` and launches Web, API, or Android URLs directly from your phone (`10.0.2.2` toggle for Android Emulator). |
| **Desktop Projects & Emulator Viewer** | Browse local project folders (`GET /api/projects`), open them in Antigravity/VS Code (`POST /api/projects/open`), launch Android AVDs on the host desktop (`POST /api/emulator/launch`), and view live PNG frames (`GET /api/emulator/frame`). |
| **Realtime Telemetry** | Live pulsing heartbeat indicators, ticking elapsed timers on running tasks, smooth `AnimatedSwitcher` transitions, and SSE `/api/events` streaming from the companion bridge. |

---

## Android 13 Screenshots

| Home Dashboard (v0.3) | Session Detail &amp; Inline Chat (v0.3) |
| :---: | :---: |
| <img src="docs/screenshots/android_home_v2.png" width="260" alt="Home Dashboard" /> | <img src="docs/screenshots/android_chat_v3.png" width="260" alt="Inline AI Chat" /> |

| Live Device Previews | Devices &amp; Pairing |
| :---: | :---: |
| <img src="docs/screenshots/android_previews_v2.png" width="260" alt="Live Previews" /> | <img src="docs/screenshots/android_devices.png" width="260" alt="Devices Screen" /> |

| Sessions (Dark) | Session Detail (Light) |
| :---: | :---: |
| <img src="docs/screenshots/android_sessions.png" width="260" alt="Sessions Screen" /> | <img src="docs/screenshots/android_detail.png" width="260" alt="Session Detail Screen" /> |

---

## Quick Start

### 1. Clone & install Flutter dependencies

```bash
git clone https://github.com/DimNih/Antigravity_Remote.git
cd Antigravity_Remote
flutter pub get
```

### 2. Run the app

```bash
flutter run -d linux      # Linux desktop
flutter run -d windows    # Windows desktop
flutter run -d chrome     # Web app
flutter run -d android    # Android device / emulator
```

### 3. Start the companion bridge on your laptop

Run the lightweight bridge inside an active Antigravity terminal session (Desktop App or IDE extension):

```bash
# Live mode (uses ANTIGRAVITY_LS_ADDRESS & ANTIGRAVITY_CSRF_TOKEN locally)
python3 bridge/antigravity_bridge.py --host 0.0.0.0 --port 8787 --mode desktop

# IDE extension host label
python3 bridge/antigravity_bridge.py --host 0.0.0.0 --port 8787 --mode ide-extension

# Demo mode (no live Antigravity LS required)
python3 bridge/antigravity_bridge.py --demo
```

Open **Devices → Pair Host** in the app, paste the bridge URL (e.g. `http://192.168.1.15:8787`, or `http://10.0.2.2:8787` from the Android Emulator) and the printed pairing **Token**.

> **Note:** Keep the bridge on your LAN or private VPN (e.g., Tailscale). Do not expose it directly to the public internet without TLS and a reverse proxy.

## Documentation

- [Architecture](docs/architecture.md) — system flow, Flutter package layering, and anti-AI-slop design principles.
- [Bridge & Pairing Protocol](docs/protocol.md) — REST endpoints, Bearer authentication, and UDP LAN discovery.
- [Troubleshooting](docs/troubleshooting.md) — common pairing, firewall, emulator, and build fixes.
- [Companion Bridge Guide](bridge/README.md) — CLI flags, endpoint table, and unit tests.

## Project Structure

```text
Antigravity_Remote/
├── .github/
│   ├── ISSUE_TEMPLATE/        # Bug report & feature request templates
│   └── workflows/ci.yml       # Flutter analyze/test/web build + Python bridge tests
├── assets/
│   └── logo.png               # Bundled app icon for header & chat bubbles
├── bridge/
│   ├── antigravity_bridge.py  # Zero-dependency ConversationService, preview & SSE bridge
│   ├── test_bridge.py         # Bridge HTTP, auth, previews & prompt unit tests
│   └── README.md
├── docs/
│   ├── banner.jpg             # Repository hero banner
│   ├── logo.png               # 512px logo mark
│   ├── architecture.md
│   ├── protocol.md
│   ├── troubleshooting.md
│   └── screenshots/           # Verified Android 13 emulator captures
├── lib/
│   ├── core/                  # Theme tokens (Dark/Light) & tabular formatters
│   ├── models/                # HostNode, RemoteSession, ChatMessage, LivePreview
│   ├── providers/             # RemoteController (ChangeNotifier + realtime ticker)
│   ├── services/              # BridgeApiClient & built-in SimulatorData
│   ├── ui/
│   │   ├── screens/           # Home, Sessions, SessionDetail, Previews, Devices, Settings
│   │   └── widgets/           # PulseDot, ResponsiveFrame, Status widgets, ActionDock, Sheet
│   └── main.dart
├── android/ linux/ web/ windows/
├── test/widget_test.dart      # Core widget & flow tests
├── CHANGELOG.md
├── CONTRIBUTING.md
├── LICENSE
├── Makefile
└── SECURITY.md
```

## Development

```bash
make get          # flutter pub get
make analyze      # flutter analyze
make test         # Python bridge unit tests + flutter test
make bridge-demo  # Start bridge in demo mode
make build-web    # Build release web bundle
make build-linux  # Build release Linux desktop bundle
```

## Disclaimer & License

Antigravity Remote is an independent open-source companion tool built on the documented local Antigravity `ConversationService` interface. It is not affiliated with or officially endorsed by Google.

Released under the [MIT License](LICENSE).

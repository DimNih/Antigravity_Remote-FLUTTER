<div align="center">
  <img src="docs/banner.jpg" alt="Antigravity Remote Banner" width="100%" />

  <br />
  <br />
  <img src="docs/logo.png" alt="Antigravity Remote Logo" width="84" />
  <h1>Antigravity Remote — Desktop, IDE &amp; Mobile</h1>
  <p>
    Open-source cross-platform Flutter client &amp; zero-dependency Python companion bridge to remotely monitor, chat with, and control
    <strong>Google Antigravity</strong> sessions running on <strong>Linux</strong>, <strong>macOS</strong>, <strong>Windows</strong>, and <strong>Android</strong>.
  </p>

  <p>
    <a href="https://github.com/DimNih/Antigravity_Remote/actions/workflows/ci.yml">
      <img src="https://github.com/DimNih/Antigravity_Remote/actions/workflows/ci.yml/badge.svg" alt="CI" />
    </a>
    <a href="https://github.com/DimNih/Antigravity_Remote/releases">
      <img src="https://img.shields.io/badge/release-v0.4.0-e85d22" alt="Release v0.4.0" />
    </a>
    <a href="LICENSE">
      <img src="https://img.shields.io/badge/license-MIT-4cb782" alt="MIT License" />
    </a>
    <img src="https://img.shields.io/badge/flutter-3.50%2B-02569B" alt="Flutter 3.50+" />
    <img src="https://img.shields.io/badge/python-3.10%2B-5e6ad2" alt="Python 3.10+" />
    <img src="https://img.shields.io/badge/platforms-Android%20%7C%20Linux%20%7C%20macOS%20%7C%20Windows%20%7C%20Web-4cb782" alt="Platforms" />
  </p>
</div>

---

**Antigravity Remote** connects your phone or browser directly to a live **Google Antigravity** session on your computer over LAN or Tailscale.

## Screenshots (Android 13 — v0.4.0)

| Pairing | Home |
| :---: | :---: |
| <img src="docs/screenshots/v04_pairing.png" width="260" alt="Pairing Screen" /> | <img src="docs/screenshots/v04_home.png" width="260" alt="Home Dashboard" /> |

| Live Chat | Settings &amp; Usage |
| :---: | :---: |
| <img src="docs/screenshots/v04_chat.png" width="260" alt="Live AI Chat" /> | <img src="docs/screenshots/v04_settings.png" width="260" alt="Settings Google Account & Usage" /> |

---

## Quick Start

### 1. Start the Companion Bridge (Linux / macOS / Windows)

Run inside an active **Antigravity Desktop** or **IDE Extension** terminal session so `ANTIGRAVITY_LS_ADDRESS` and `ANTIGRAVITY_CSRF_TOKEN` are available:

```bash
# Linux / macOS
python3 bridge/antigravity_bridge.py --host 0.0.0.0 --port 8787 --mode desktop

# Windows (PowerShell)
py bridge\antigravity_bridge.py --host 0.0.0.0 --port 8787 --mode desktop

# Optional: IDE extension mode or custom token
python3 bridge/antigravity_bridge.py --host 0.0.0.0 --port 8787 --mode ide-extension --token YOUR_TOKEN
```

The bridge prints a pairing URL and Bearer **Token**.

### 2. Run or Install the Flutter App

Download the latest **`antigravity-remote-v0.4.0.apk`** from [GitHub Releases](https://github.com/DimNih/Antigravity_Remote/releases), or build from source:

```bash
git clone https://github.com/DimNih/Antigravity_Remote.git
cd Antigravity_Remote
flutter pub get

flutter run -d android    # Android device / emulator
flutter run -d linux      # Linux desktop
flutter run -d windows    # Windows desktop
flutter run -d chrome     # Web app
```

### 3. Pair &amp; Sync Usage

- **Android Emulator**: use `http://10.0.2.2:8787`
- **Physical Phone (LAN / Tailscale)**: use `http://<YOUR_PC_LAN_IP>:8787`
- Enter the printed **Token** and tap **Connect**.
- Open **Settings → Google Account &amp; Usage** and tap the **Sync (`tune`)** icon to save your Google email, plan (`Google AI Pro`), and initial `% left` baseline from Antigravity Desktop.

> **Security Note:** Keep the bridge on your local LAN or private VPN (such as Tailscale). Never expose it directly to the public internet without TLS and a reverse proxy.

---

## Environment Variables (Optional)

| Variable | Default | Purpose |
| :--- | :--- | :--- |
| `ANTIGRAVITY_BRIDGE_TOKEN` | random | Fixed Bearer pairing token |
| `ANTIGRAVITY_ACCOUNT_NAME` | `Google Account` | Default Google account label |
| `ANTIGRAVITY_PLAN_NAME` | `Google AI Pro` | Default subscription tier label |
| `ANTIGRAVITY_GEMINI_WEEKLY_LIMIT` | `40000000` | Weekly token budget for Gemini Models |
| `ANTIGRAVITY_GEMINI_5H_LIMIT` | `10000000` | 5h token budget for Gemini Models |
| `ANTIGRAVITY_OTHER_WEEKLY_LIMIT` | `20000000` | Weekly token budget for Claude &amp; GPT models |
| `ANTIGRAVITY_OTHER_5H_LIMIT` | `5000000` | 5h token budget for Claude &amp; GPT models |

---

## Documentation &amp; Development

- [Architecture](docs/architecture.md) · [Bridge &amp; Pairing Protocol](docs/protocol.md) · [Troubleshooting](docs/troubleshooting.md) · [Bridge Guide](bridge/README.md) · [Changelog](CHANGELOG.md)

```bash
python3 -m unittest discover -s bridge -p "test_*.py" -v   # Bridge unit tests
flutter analyze                                             # Static analysis
flutter test                                                # Widget & regression tests
flutter build apk --release                                 # Build Android release APK
```

## Disclaimer &amp; License

Antigravity Remote is an independent open-source companion tool built on the documented local Antigravity `ConversationService` interface. Because `ConversationService` does not expose cloud OAuth email or Google billing quota APIs, account label and quota baselines can be synced once in Settings while live token deltas and reset countdowns update automatically from local `transcript.jsonl`.

Released under the [MIT License](LICENSE).

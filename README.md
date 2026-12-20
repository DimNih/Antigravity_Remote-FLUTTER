<div align="center">
  <img src="docs/banner.jpg" alt="Antigravity Remote" width="100%" />
  <br /><br />
  <img src="docs/logo.png" alt="Antigravity Remote Logo" width="76" />
  <h1>Antigravity Remote</h1>
  <p>Flutter client and Python bridge for monitoring and controlling Google Antigravity sessions from Android, desktop, or the browser.</p>
  <p>
    <a href="https://github.com/DimNih/Antigravity_Remote/actions/workflows/ci.yml"><img src="https://github.com/DimNih/Antigravity_Remote/actions/workflows/ci.yml/badge.svg" alt="CI" /></a>
    <a href="https://github.com/DimNih/Antigravity_Remote/releases/tag/v0.4.0"><img src="https://img.shields.io/badge/release-v0.4.0-e85d22" alt="Release v0.4.0" /></a>
    <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-4cb782" alt="MIT License" /></a>
  </p>
</div>

## Screenshots

| Pairing | Home | Settings & Usage |
| :---: | :---: | :---: |
| <img src="docs/screenshots/v04_pairing.png" width="240" alt="Pairing" /> | <img src="docs/screenshots/v04_home.png" width="240" alt="Home" /> | <img src="docs/screenshots/v04_settings.png" width="240" alt="Settings & Usage" /> |

## Requirements

- Python 3.10+ (stdlib only, no `pip install` required)
- Flutter 3.50+ (only if building from source)
- A running Google Antigravity Desktop or IDE extension session on your host machine

## Setup

### 1. Start the bridge

Run `bridge/antigravity_bridge.py` from inside an Antigravity terminal so `ANTIGRAVITY_LS_ADDRESS` and `ANTIGRAVITY_CSRF_TOKEN` are present in the environment.

```bash
# Linux / macOS
python3 bridge/antigravity_bridge.py --host 0.0.0.0 --port 8787 --mode desktop

# Windows
py bridge\antigravity_bridge.py --host 0.0.0.0 --port 8787 --mode desktop
```

Pass `--mode ide-extension` if you are running from the IDE extension, or `--token YOUR_TOKEN` to pin a fixed Bearer token.

### 2. Install the app

Download `antigravity-remote-v0.4.0.apk` from [Releases](https://github.com/DimNih/Antigravity_Remote/releases/tag/v0.4.0), or run from source:

```bash
git clone https://github.com/DimNih/Antigravity_Remote.git
cd Antigravity_Remote
flutter pub get

flutter run -d android
flutter run -d linux
flutter run -d windows
flutter run -d chrome
```

### 3. Pair

- Android Emulator: `http://10.0.2.2:8787`
- Physical phone on LAN or Tailscale: `http://<HOST_IP>:8787`

Paste the token printed by the bridge and tap Connect. Only run the bridge on a local network or private VPN (like Tailscale); do not expose it directly to the public internet without TLS.

## Syncing account and usage

The documented local `ConversationService` API does not return your Google account email, subscription tier, or cloud quota counters. Open **Settings → Google Account & Usage**, tap the sync icon, and save your account label, plan, and current `% left` values from Antigravity Desktop. The bridge stores that baseline in `~/.gemini/antigravity/remote_account.json` and continues subtracting new tokens from local `transcript.jsonl` files along with updating the reset countdowns.

## Configuration

| Env variable | Default | Description |
| :--- | :--- | :--- |
| `ANTIGRAVITY_BRIDGE_TOKEN` | random | Fixed Bearer token |
| `ANTIGRAVITY_ACCOUNT_NAME` | `Google Account` | Account label shown in Settings |
| `ANTIGRAVITY_PLAN_NAME` | `Google AI Pro` | Plan label shown in Settings |
| `ANTIGRAVITY_GEMINI_WEEKLY_LIMIT` | `40000000` | Weekly token budget for Gemini models |
| `ANTIGRAVITY_GEMINI_5H_LIMIT` | `10000000` | 5h token budget for Gemini models |
| `ANTIGRAVITY_OTHER_WEEKLY_LIMIT` | `20000000` | Weekly token budget for Claude and GPT models |
| `ANTIGRAVITY_OTHER_5H_LIMIT` | `5000000` | 5h token budget for Claude and GPT models |

## Development

```bash
python3 -m unittest discover -s bridge -p "test_*.py" -v
flutter analyze
flutter test
flutter build apk --release
```

Further notes:
- [docs/architecture.md](docs/architecture.md)
- [docs/protocol.md](docs/protocol.md)
- [docs/troubleshooting.md](docs/troubleshooting.md)
- [bridge/README.md](bridge/README.md)
- [CHANGELOG.md](CHANGELOG.md)

## License

[MIT](LICENSE). Not affiliated with or endorsed by Google.

# Changelog

All notable changes to **Antigravity Remote** will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [0.3.0] - 2026-12-20

### Added
- **Interactive Inline AI Prompt Composer** inside `SessionDetailScreen` (`Ask Antigravity to edit, test, or fix…`) with keyboard submit, send button, and live `Conversation` bubble stream (user prompts, Antigravity responses with tool labels, and checkpoint system events).
- **`POST /api/conversations/<id>/prompt`** endpoint in `bridge/antigravity_bridge.py` with unit test coverage (6/6 bridge tests passing).
- **Custom Geometric App Logo** (`assets/logo.png`, `docs/logo.png`) generated and applied across all platforms: Android `mipmap-mdpi`–`xxxhdpi`, Web `favicon.png` & PWA/maskable icons, Windows multi-size `app_icon.ico`, in-app header/AppBar, and README hero.
- **`ResponsiveFrame`** layout constraint (`maxWidth: 1120`) with adaptive horizontal padding and responsive 2-column grids for hero cards and `Live Previews` on tablet/desktop/web (`>= 780px`).
- Expanded end-to-end widget test suite verifying Home dashboard, dark/light theme toggle, Previews `10.0.2.2` toggle, approve checkpoint, inline AI prompt chat, New Task bottom sheet, and Devices tab.

### Verified
- `python3 -m unittest discover -s bridge -v` (6/6 OK)
- `flutter analyze` (`No issues found!`)
- `flutter test` (4/4 OK)
- `flutter build apk --release --target-platform android-x64` (`19.2 MB`, live on Android 13 emulator `emulator-5554`)

## [0.2.0] - 2026-12-20

### Added
- Redesigned **Home** dashboard inspired by modern bento-grid mobile UX paired with Linear/Termius precision: monogram header with pulsing sync dot, 3-column summary bar (`Active`, `Review`, `Previews`) with flush emerald `+ Run` block, pill search bar, quick-action circular shortcuts, peeking hero carousel, and horizontal `Live Previews` cards.
- **Live Device Previews** tab powered by `url_launcher` and bridge auto-port scanning (`GET /api/previews`), supporting LAN URLs, Android Emulator (`10.0.2.2`) toggle, copy link, bookmarking, and custom URL entries.
- **Realtime Telemetry**: `PulseDot` breathing animation, `Timer.periodic` live elapsed counters on active sessions, smooth `AnimatedSwitcher`/`PageRouteBuilder` transitions, and Server-Sent Events endpoint (`GET /api/events`).
- 5-tab navigation (`Home`, `Sessions`, `Previews`, `Devices`, `Settings`).

## [0.1.0] - 2026-12-20

### Added
- Initial multi-platform Flutter client targeting **Linux**, **Windows**, **Web**, and **Android**.
- Layered architecture (`core`, `models`, `services`, `providers`, `ui`).
- Zero-dependency Python companion bridge (`bridge/antigravity_bridge.py`) proxying local `ConversationService` Connect HTTP+JSON endpoints with Bearer token auth and UDP LAN discovery (`:8788`).
- Built-in Simulator mode for offline exploration.
- GitHub Actions CI workflow, issue templates, `CONTRIBUTING.md`, `SECURITY.md`, `Makefile`, and MIT `LICENSE`.

# Changelog

All notable changes to **Antigravity Remote** will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [0.4.0] - 2026-12-20

### Added
- **Live Session Continuity (`ThreadStore`)**: persists root↔active thread mappings in `~/.gemini/antigravity/remote_threads.json`, carries recent conversation history context forward on follow-up prompts, archives superseded bridge continuations, and collapses multi-turn threads into a single unified session card.
- **Realtime Transcript Parser & SSE Streaming**: parses real Antigravity `transcript.jsonl` entries (`USER_INPUT`, `PLANNER_RESPONSE`, `tool_calls`, `GENERIC`, tokens, model), merges thread history chronologically, and streams `event: session_update` over `GET /api/events?conversationId=<id>`.
- **Full Remake of `SessionDetailScreen`**: bottom-anchored `ListView(reverse: true)` that opens instantly at the latest message, compact collapsible header with `512K` context bar and live active model name, inline `Stop/Pause`, `Resume/Approve`, `Reply`, and `Traces (N)` bottom-sheet pills, plus a zero-dependency Markdown renderer (headings, bullet lists, bold, inline code, fenced code blocks with copy button).
- **Google Account & Calibrated Live Usage (`GET`/`POST /api/account`)**: displays `Google Account · Google AI Pro` with `Weekly limit` & `5h limit` ring gauges for both `Gemini Models` and `Claude and GPT models`. Baseline calibration persists in `remote_account.json` and continues subtracting new local token deltas + counting down reset timers in real time.
- **Full Antigravity Model Picker** in `New Remote Task` supporting `Gemini Helium`, `Gemini Hydrogen`, `Gemini Neon`, `Gemini Carbon`, `Orchestrator`, and tier aliases (`flash_lite`, `flash`, `pro`) with effort selectors.
- **Cross-Platform Bridge Hardening**: automatic `adb`, `emulator`, and file-manager resolution for **Linux**, **macOS**, and **Windows** (including `ANDROID_HOME` / `ANDROID_SDK_ROOT` / `LOCALAPPDATA`).

### Changed
- **Removed Demo Mode & Dummy Data** from production `lib/`; moved test fixtures to `test/fixtures/test_data.dart`.
- Simplified Sessions filter chips to **`All`**, **`Running`**, **`Selesai`**, and **`Pin`**.
- Moved active model display from Settings into the Session header bar.
- Bumped app and bridge version to **`0.4.0`**.

### Fixed
- Fixed `_realtimeTimer` wiping `messages`, `threadId`, `activeConversationId`, and `progress` every 2 seconds while a session was running.
- Fixed tool trace labels displaying literal JSON quotes around `CommandLine` / `Path` arguments.
- Filtered noisy `<SYSTEM_MESSAGE>` / `MESSAGE_PRIORITY_` / `Task id "` XML dumps from the chat stream.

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

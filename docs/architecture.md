# Architecture

**Antigravity Remote** uses a strict layered architecture so the Flutter client
stays fast, responsive, testable, and decoupled from the transport layer.

## High-Level System Flow

```text
┌───────────────────────────┐        LAN / Tailscale        ┌────────────────────────────┐
│  Flutter Remote Client    │  ◄────────────────────────►  │  Companion Bridge (Python) │
│  Linux / Windows / Web /  │    REST (Bearer Token)       │  bridge/antigravity_       │
│  Android                  │    + SSE /api/events         │  bridge.py                 │
│                           │    + UDP Discovery :8788     │                            │
└────────────┬──────────────┘                              └─────────────┬──────────────┘
             │                                                           │
             │  url_launcher                                             │  Connect HTTP+JSON
             ▼                                                           ▼
┌───────────────────────────┐                              ┌────────────────────────────┐
│  Live Dev Server Preview  │                              │  Google Antigravity LS     │
│  Vite / Next / Flutter    │  ◄─── Port Scan /api/previews│  • Desktop App             │
│  Web / FastAPI / Android  │                              │  • IDE Extension           │
└───────────────────────────┘                              │  ConversationService       │
                                                           └────────────────────────────┘
```

## Flutter Package Structure (`lib/`)

```text
lib/
├── core/
│   ├── theme.dart                  # Emerald + indigo + obsidian dark/light ThemeExtension
│   └── formatters.dart             # Elapsed time, relative time, tabular helpers
├── models/
│   └── antigravity_models.dart     # HostNode, RemoteSession, ChatMessage, LivePreview, RoadmapStep
├── services/
│   ├── bridge_api_client.dart      # HTTP client for bridge REST API & /api/previews
│   └── simulator_data.dart         # Built-in realistic sessions, messages & live previews
├── providers/
│   └── remote_controller.dart      # ChangeNotifier + realtime ticker + interactive prompt engine
├── ui/
│   ├── screens/
│   │   ├── app_shell.dart          # Adaptive 5-tab BottomNav / NavigationRail shell
│   │   ├── inbox_screen.dart       # Bento Home dashboard, quick actions, hero & preview carousels
│   │   ├── sessions_screen.dart    # Searchable session list with filters & split-pane view
│   │   ├── session_detail_screen.dart # Roadmap, diffs, tool traces, conversation & inline prompt
│   │   ├── previews_screen.dart    # Live Device Previews grid with 10.0.2.2 emulator toggle
│   │   ├── devices_screen.dart     # Desktop & IDE bridge nodes, pairing dialog & probe
│   │   └── settings_screen.dart    # Theme mode, critical guard & sync interval
│   └── widgets/
│       ├── pulse_dot.dart          # Animated breathing live status indicator
│       ├── responsive_frame.dart   # Centered maxWidth container & adaptive padding
│       ├── status_widgets.dart     # StatusDot, StatusBadge, RiskBadge, MetricTile
│       ├── session_row.dart        # Compact high-density developer session row
│       ├── new_task_sheet.dart     # Modal composer for launching remote tasks
│       └── thumb_action_dock.dart  # Sticky mobile Reject / Prompt / Approve bar
└── main.dart
```

## Design Principles

- **Tactile & Precision-First UI:** Combines clean rounded bento structure, peeking carousels, and emerald (`#10B981`) + amber (`#F59E0B`) hierarchy with obsidian surfaces (`#0A0D12`), `1px` hairline borders, and monospace tabular numerals.
- **Responsive by Default:** Single codebase scales seamlessly from compact phones (`< 780px`), tablets (`780–1039px`, 2-column grids + `NavigationRail`), to wide desktop/web viewports (`>= 1040px`, split-pane master-detail + centered `ResponsiveFrame`).
- **Zero Code-Gen Overhead:** Standard Flutter `ChangeNotifier` + `ListenableBuilder` keeps CI and local builds fast.

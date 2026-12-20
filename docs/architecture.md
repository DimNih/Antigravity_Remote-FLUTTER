# Architecture

**Antigravity Remote** uses a strict layered architecture so the Flutter client
stays fast, testable, and decoupled from the transport layer.

## High-Level System Flow

```text
┌───────────────────────────┐        LAN / Tailscale        ┌────────────────────────────┐
│  Flutter Remote Client    │  ◄────────────────────────►  │  Companion Bridge (Python) │
│  Linux / Windows / Web /  │    REST (Bearer Token)       │  bridge/antigravity_       │
│  Android                  │    + UDP Discovery :8788     │  bridge.py                 │
└───────────────────────────┘                              └─────────────┬──────────────┘
                                                                         │
                                              Connect HTTP+JSON          │  Local only
                                              + x-antigravity-csrf-token │
                                                                         ▼
                                                           ┌────────────────────────────┐
                                                           │  Google Antigravity LS     │
                                                           │  • Desktop App             │
                                                           │  • IDE Extension           │
                                                           │  ConversationService       │
                                                           └────────────────────────────┘
```

## Flutter Package Structure (`lib/`)

```text
lib/
├── core/
│   ├── theme.dart             # Linear-inspired dark & light themes + tokens
│   └── formatters.dart        # Elapsed time, relative time, tabular helpers
├── models/
│   └── antigravity_models.dart # HostNode, RemoteSession, RoadmapStep, ToolTrace, DiffHunk
├── services/
│   ├── bridge_api_client.dart # HTTP client talking to bridge/antigravity_bridge.py
│   └── simulator_data.dart    # Built-in realistic sessions for offline demo mode
├── providers/
│   └── remote_controller.dart # Central ChangeNotifier managing hosts, sessions, actions
├── ui/
│   ├── screens/
│   │   ├── app_shell.dart     # Adaptive BottomNav (mobile) / NavigationRail (desktop/web)
│   │   ├── inbox_screen.dart  # Triage-first overview: pending approvals + active runs
│   │   ├── sessions_screen.dart # Searchable session list with filters & master-detail
│   │   ├── session_detail_screen.dart # Plan-Ahead Stepper, Tool Trace Accordion, Diffs, Dock
│   │   ├── devices_screen.dart # Desktop & IDE bridge nodes, pairing form, simulator toggle
│   │   └── settings_screen.dart # Theme mode, polling interval, safety toggles
│   └── widgets/
│       ├── status_widgets.dart # StatusDot, RiskBadge, LatencyPill, MetricChip
│       ├── session_row.dart   # Compact high-density developer session row
│       ├── new_task_sheet.dart # Modal composer for launching remote tasks
│       └── thumb_action_dock.dart # Mobile sticky Reject / Prompt / Approve bar
└── main.dart
```

## Design Principles

- **Zero AI-Slop UI:** Restrained obsidian canvas (`#08090A`), elevated surfaces (`#111316` / `#16181D`), `1px` hairline borders, `#5E6AD2` indigo accent, and semantic status colors (`#4CB782`, `#38BDF8`, `#F2994A`, `#EB5757`).
- **Triage First:** Actionable checkpoints (pending approvals and failed runs) appear at the top of the Inbox view.
- **No Unnecessary Code-Gen:** Uses standard Flutter `ChangeNotifier` + `ListenableBuilder` so builds and CI stay instant with zero `build_runner` step.


# Changelog

All notable changes to **Antigravity Remote** will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [0.1.0] - 2026-12-20

### Added
- Multi-platform Flutter client targeting **Linux**, **Windows**, **Web**, and **Android**.
- Restrained dark/light developer UI inspired by Linear Mobile, GitHub Mobile, and Termius (`#08090A` obsidian canvas, `#5E6AD2` indigo accent, `#4CB782` emerald status, hairline borders, tabular numerals).
- Adaptive navigation shell: bottom navigation bar on mobile, `NavigationRail` + master-detail split layout on desktop/web.
- **Inbox / Monitor** screen surfacing active runs, pending approval gates, quick filter chips, and host latency pill.
- **Sessions** screen with search, pinned/active filters, project tags, and quick swipe/menu actions.
- **Live Session Detail** with Plan-Ahead Roadmap Stepper, collapsible Nested Tool Trace Accordion, semantic diff cards, and thumb-zone action dock (`Reject`, `Prompt`, `Approve`).
- **Devices & Pairing** screen supporting Desktop App and IDE Extension bridges, LAN URL + token pairing, and built-in Simulator mode.
- **New Task Composer** modal/screen for launching new conversations on any connected Antigravity host.
- Zero-dependency Python companion bridge (`bridge/antigravity_bridge.py`) proxying local `ConversationService` Connect HTTP+JSON endpoints with Bearer auth, optional transcript step loading, and UDP LAN discovery.
- Unit and widget test suites plus GitHub Actions CI workflow (Flutter analyze/test + Python bridge tests).


# Contributing to Antigravity Remote

Thank you for contributing! We aim to keep the codebase clean, fast, and free of unnecessary dependencies or visual clutter.

## Prerequisites

- **Flutter** `3.24+` (tested on `3.50.1` / Dart `3.14.0`)
- **Python** `3.10+` (standard library only for `bridge/`)
- Optional platform toolchains: Linux desktop (`cmake`, `ninja`, `clang++`), Windows MSVC, Android SDK, or Chrome for Web.

## Local Development

```bash
# Install dependencies
flutter pub get

# Run static analysis
flutter analyze

# Run Flutter unit & widget tests
flutter test

# Run companion bridge tests
python3 -m unittest discover -s bridge -v

# Start the bridge in demo mode
python3 bridge/antigravity_bridge.py --demo
```

Or use the `Makefile` shortcuts: `make test`, `make analyze`, `make bridge-demo`.

## Architectural Guidelines

- Keep **UI**, **state**, **services**, and **models** strictly separated (`lib/core`, `lib/models`, `lib/services`, `lib/providers`, `lib/ui`).
- Maintain the restrained developer UI aesthetic (hairline borders, tabular numerals, semantic status dots, no heavy shadows or decorative gradients).
- Keep the Python companion bridge dependency-free (stdlib only) so it runs on any Linux, Windows, or macOS workstation without virtualenv setup.
- All new features or bug fixes should include unit or widget tests.

## Pull Requests

1. Fork the repository and create a feature branch (`feat/short-name` or `fix/short-name`).
2. Keep commits focused and descriptive.
3. Ensure `flutter analyze`, `flutter test`, and `python3 -m unittest discover -s bridge` pass before opening a PR.


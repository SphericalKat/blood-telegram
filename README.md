<p align="left">
  <img src="assets/icons/blood-telegram.png" width="96" height="96" alt="Blood Telegram icon" />
</p>

# Blood Telegram

Blood Telegram is a native cross-platform Telegram desktop client written in Blood with TDLib.

## Features

- Full TDLib authentication flow (API credentials, phone number, verification code, and two-step verification password).
- Real-time chat list, archived chats, chat folders, unread counts, read receipts, and typing indicators.
- Message history pagination with sticky-bottom auto-scroll and scroll preservation when loading older messages.
- Replies, message editing, reactions, message pinning, in-chat search, chat info drawer, and context menus.
- Inline photo media and profile avatar downloading and GPU texture upload.
- Light and dark themes with platform-native design systems.

## Native Platform Design Systems

Blood Telegram adapts its chrome, spacing, and materials to each desktop platform:

- **macOS**: Liquid Glass styling with a unified toolbar, translucent floating capsules, and live window vibrancy.
- **Windows**: Fluent 2 styling with crisp surfaces, neutral borders, and standard desktop chrome.
- **Linux**: Adwaita/GNOME styling with clean flat headers and balanced contrast.

## 5-Layer Architecture

Source files follow a strict 5-layer package graph defined in `architecture.json`:

1. `foundation/`: Shared domain models, time formatting, and runtime configuration (`domain.blood`, `config.blood`).
2. `protocol/`: TDLib FFI bindings, JSON request builders, and event parsers (`td_ffi.blood`, `protocol.blood`, `media.blood`). Depends only on `foundation`.
3. `state/`: Pure application state, chat/message stores, and selectors (`state.blood`, `chat_store.blood`). Depends only on `foundation`.
4. `ui/`: Pure rendering, theme tokens, and reusable components (`theme.blood`, `components.blood`, `rich_components.blood`, `tahoe_components.blood`, `ui_app.blood`). Depends only on `foundation` and `state`.
5. `app/`: Event loop, TDLib orchestration, image upload pipeline, and thin entrypoint (`controller.blood`, `main.blood`). Coordinates all lower layers.

## Prerequisites

- Blood toolchain (`blood 0.0.26` or compatible)
- TDLib (`libtdjson`) installed on your system:
  - macOS: `brew install tdlib`
  - Linux: install `libtdjson` into `/usr/local/lib`
  - Windows: place `tdjson.dll` on `PATH`

## Configuration (`.env`)

Create a `.env` file in the project root with your Telegram API credentials from [my.telegram.org](https://my.telegram.org):

```env
TELEGRAM_API_ID=12345678
TELEGRAM_API_HASH=your_api_hash_here
```

You can also enter credentials directly in the app on first launch.
The `.env` file is ignored by git and never committed.

## Build and Run

```sh
# Type-check, lint, and run tests
blood check
blood lint
blood test

# Build the native binary
blood build -o blood-telegram

# Run the client
./blood-telegram
```

On macOS you can package a double-clickable app bundle instead:

```sh
./scripts/bundle-macos.sh
open "dist/Blood Telegram.app"
```

## Local Development and Testing

Use `just` for one-command local workflows.
Run `just` with no arguments to list every recipe.
You can run the same workflows with `./scripts/dev.sh`.

| Command | What it does | `dev.sh` equivalent |
| --- | --- | --- |
| `just check` | Run architecture checks, type checks, and lint. | `./scripts/dev.sh check` |
| `just test` | Run the full test suite. | `./scripts/dev.sh test` |
| `just test "copy toast"` | Run tests that match a filter. | `./scripts/dev.sh test "copy toast"` |
| `just verify` | Run all checks and tests, build the release binary, and assemble the macOS app bundle. | `./scripts/dev.sh verify` |
| `just run` | Build a dev binary, bundle the app, and relaunch it. | `./scripts/dev.sh run --dev` |
| `just release` | Build an optimized release binary, bundle the app, and relaunch it. | `./scripts/dev.sh run --release` |
| `just logs` | Build a dev binary and stream logs in the foreground. | `./scripts/dev.sh logs --dev` |
| `just logs --release` | Build a release binary and stream logs in the foreground. | `./scripts/dev.sh logs --release` |
| `just watch` | Rebuild and relaunch the app when source files change. | `./scripts/dev.sh watch --dev` |
| `just watch --release` | Watch and relaunch using release builds. | `./scripts/dev.sh watch --release` |
| `just install` | Build the release bundle and copy it to `/Applications/Blood Telegram.app`. | `./scripts/dev.sh install` |
| `just bundle` | Rebuild the release binary and assemble `dist/Blood Telegram.app`. | `./scripts/bundle-macos.sh --build` |
| `just stop` | Stop the running Blood Telegram process. | `./scripts/dev.sh stop` |

`watch` uses `watchexec` or `fswatch` when installed.
Without either tool it falls back to a one-second file snapshot loop.
A failed check or build prints the error and leaves the running app alone.
`logs` inherits environment variables, so you can run `BLOOD_TELEGRAM_TRACE_SCROLL=1 just logs`.
Run `./scripts/dev.sh help` to see usage for every subcommand.

# Local development and testing recipes for Blood Telegram.

default:
    @just --list

# Run architecture check, typecheck, and lint
check:
    ./scripts/dev.sh check

# Run all tests or filter by substring
test filter="":
    ./scripts/dev.sh test {{quote(filter)}}

# Run all checks, tests, release build, and macOS bundle
verify:
    ./scripts/dev.sh verify

# Fast dev build, bundle, and relaunch the app
run:
    ./scripts/dev.sh run --dev

# Optimized Metal release build, bundle, and relaunch the app
release:
    ./scripts/dev.sh run --release

# Build and run attached to the terminal for live logs
logs mode="--dev":
    ./scripts/dev.sh logs {{quote(mode)}}

# Watch source files and auto-rebuild/relaunch on save
watch mode="--dev":
    ./scripts/dev.sh watch {{quote(mode)}}

# Build the release .app bundle and install to /Applications
install:
    ./scripts/dev.sh install

# Rebuild the release binary and assemble dist/Blood Telegram.app
bundle:
    ./scripts/bundle-macos.sh --build

# Stop the running Blood Telegram instance
stop:
    ./scripts/dev.sh stop

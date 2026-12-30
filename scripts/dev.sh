#!/bin/sh
# Local development and testing workflow for Blood Telegram.
#
# Usage: ./scripts/dev.sh <command> [options]
# Run ./scripts/dev.sh help for details.
set -eu

SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
ROOT=$(CDPATH= cd -- "$SCRIPT_DIR/.." && pwd)
SELF="$ROOT/scripts/dev.sh"
EXEC_NAME="blood-telegram"
APP_NAME="Blood Telegram"
BUNDLE="$ROOT/dist/$APP_NAME.app"
OS=$(uname -s)

cd "$ROOT"

BLOOD=""
if command -v blood >/dev/null 2>&1; then
    BLOOD=blood
elif [ -x "$HOME/.blood/bin/blood" ]; then
    BLOOD="$HOME/.blood/bin/blood"
fi

ARCHITECTURE=""
if command -v architecture >/dev/null 2>&1; then
    ARCHITECTURE=architecture
fi

case "$OS" in
    Darwin|*BSD) STAT_STYLE=bsd ;;
    *) STAT_STYLE=gnu ;;
esac

main() {
    cmd=${1:-help}
    if [ "$#" -gt 0 ]; then
        shift
    fi
    case "$cmd" in
        check) cmd_check "$@" ;;
        test) cmd_test "$@" ;;
        verify) cmd_verify "$@" ;;
        run) cmd_run "$@" ;;
        logs) cmd_logs "$@" ;;
        watch) cmd_watch "$@" ;;
        install) cmd_install "$@" ;;
        stop) cmd_stop "$@" ;;
        _snapshot) cmd_snapshot "$@" ;;
        _watch-once) cmd_watch_once "$@" ;;
        help|-h|--help) usage ;;
        *)
            printf 'error: unknown command: %s\n\n' "$cmd" >&2
            usage >&2
            exit 2
            ;;
    esac
}

cmd_check() {
    require_no_args "$@"
    require_blood
    require_architecture
    "$ARCHITECTURE" check
    "$BLOOD" check
    "$BLOOD" lint
}

cmd_test() {
    require_blood
    if [ "$#" -gt 1 ]; then
        printf 'error: test accepts at most one filter argument\n' >&2
        exit 2
    fi
    filter=${1:-}
    if [ -n "$filter" ]; then
        "$BLOOD" test -k "$filter"
    else
        "$BLOOD" test
    fi
}

cmd_verify() {
    require_no_args "$@"
    require_blood
    require_architecture
    "$ARCHITECTURE" check
    "$BLOOD" check
    "$BLOOD" lint
    "$BLOOD" test
    "$BLOOD" build --release -o "$EXEC_NAME"
    if is_macos; then
        ./scripts/bundle-macos.sh
    else
        printf '==> skipping macOS app bundle on %s\n' "$OS"
    fi
}

cmd_run() {
    require_max_one_arg "$@"
    require_blood
    set_mode "${1:-}"
    printf '==> building %s binary\n' "$MODE"
    build_binary "$MODE"
    if is_macos; then
        ./scripts/bundle-macos.sh
    fi
    stop_app
    if is_macos; then
        printf '==> opening dist/%s.app\n' "$APP_NAME"
        open "$BUNDLE"
    else
        printf '==> launching ./%s\n' "$EXEC_NAME"
        exec "$ROOT/$EXEC_NAME"
    fi
}

cmd_logs() {
    require_max_one_arg "$@"
    require_blood
    set_mode "${1:-}"
    printf '==> building %s binary\n' "$MODE"
    build_binary "$MODE"
    printf '==> running ./%s (Ctrl-C to stop)\n' "$EXEC_NAME"
    exec "$ROOT/$EXEC_NAME"
}

cmd_watch() {
    require_max_one_arg "$@"
    require_blood
    require_architecture
    set_mode "${1:-}"
    printf '==> watch: running initial check and build (%s)\n' "$MODE"
    watch_cycle "$MODE" || true
    if command -v watchexec >/dev/null 2>&1; then
        watch_with_watchexec
    elif command -v fswatch >/dev/null 2>&1; then
        watch_with_fswatch
    else
        watch_poll
    fi
}

cmd_watch_once() {
    require_max_one_arg "$@"
    require_blood
    require_architecture
    set_mode "${1:-}"
    watch_cycle "$MODE"
}

cmd_install() {
    require_no_args "$@"
    require_blood
    if ! is_macos; then
        printf 'error: install is only supported on macOS\n' >&2
        exit 1
    fi
    printf '==> building release binary\n'
    build_binary --release
    ./scripts/bundle-macos.sh
    rm -rf "/Applications/Blood Telegram.app" && cp -R "dist/Blood Telegram.app" "/Applications/Blood Telegram.app"
    printf 'Installed: /Applications/Blood Telegram.app\n'
    printf 'Launch it with: open "/Applications/Blood Telegram.app"\n'
}

cmd_stop() {
    require_no_args "$@"
    stop_app
}

cmd_snapshot() {
    require_no_args "$@"
    snapshot
}

watch_cycle() {
    watch_mode=$1
    printf '\n==> checking sources\n'
    if ! "$BLOOD" check; then
        printf 'watch: blood check failed. Keeping the current app running and waiting for changes.\n' >&2
        return 1
    fi
    printf '==> building %s binary\n' "$watch_mode"
    if ! build_binary "$watch_mode"; then
        printf 'watch: build failed. Keeping the current app running and waiting for changes.\n' >&2
        return 1
    fi
    if is_macos; then
        if ! ./scripts/bundle-macos.sh; then
            printf 'watch: bundle failed. Keeping the current app running and waiting for changes.\n' >&2
            return 1
        fi
    fi
    stop_app
    if is_macos; then
        printf '==> relaunching dist/%s.app\n' "$APP_NAME"
        if ! open "$BUNDLE"; then
            printf 'watch: failed to open %s\n' "$BUNDLE" >&2
            return 1
        fi
    else
        printf '==> relaunching ./%s\n' "$EXEC_NAME"
        launch_background
    fi
}

watch_with_watchexec() {
    printf '==> watching for changes with watchexec (Ctrl-C to stop)\n'
    exec watchexec \
        --watch "$ROOT/foundation" \
        --watch "$ROOT/protocol" \
        --watch "$ROOT/state" \
        --watch "$ROOT/ui" \
        --watch "$ROOT/app" \
        --watch "$ROOT/assets" \
        --watch "$ROOT/package.blood" \
        --watch "$ROOT/architecture.json" \
        --restart \
        --postpone \
        -- "$SELF" _watch-once "$MODE"
}

watch_with_fswatch() {
    printf '==> watching for changes with fswatch (Ctrl-C to stop)\n'
    fswatch -o \
        "$ROOT/foundation" \
        "$ROOT/protocol" \
        "$ROOT/state" \
        "$ROOT/ui" \
        "$ROOT/app" \
        "$ROOT/assets" \
        "$ROOT/package.blood" \
        "$ROOT/architecture.json" |
        while IFS= read -r watch_event; do
            watch_cycle "$MODE" || true
        done
}

watch_poll() {
    previous=$(snapshot)
    printf '==> watching for changes with 1s polling (Ctrl-C to stop)\n'
    while :; do
        sleep 1
        current=$(snapshot)
        if [ "$current" != "$previous" ]; then
            previous=$current
            watch_cycle "$MODE" || true
        fi
    done
}

snapshot() {
    for watch_entry in foundation protocol state ui app assets package.blood architecture.json; do
        watch_target="$ROOT/$watch_entry"
        if [ -d "$watch_target" ]; then
            find "$watch_target" -type f -print 2>/dev/null || true
        elif [ -f "$watch_target" ]; then
            printf '%s\n' "$watch_target"
        fi
    done | LC_ALL=C sort | while IFS= read -r watch_file; do
        if [ -f "$watch_file" ]; then
            if [ "$STAT_STYLE" = bsd ]; then
                stat -f '%m %N' "$watch_file" 2>/dev/null || true
            else
                stat -c '%Y %n' "$watch_file" 2>/dev/null || true
            fi
            cksum "$watch_file" 2>/dev/null || true
        fi
    done | LC_ALL=C cksum
}

build_binary() {
    build_mode=$1
    if [ "$build_mode" = "--release" ]; then
        "$BLOOD" build --release -o "$EXEC_NAME"
    else
        "$BLOOD" build --dev -o "$EXEC_NAME"
    fi
}

launch_background() {
    if command -v setsid >/dev/null 2>&1; then
        setsid "$ROOT/$EXEC_NAME" >/dev/null 2>&1 &
    else
        nohup "$ROOT/$EXEC_NAME" >/dev/null 2>&1 &
    fi
}

stop_app() {
    pkill -x blood-telegram 2>/dev/null || true
}

set_mode() {
    MODE=${1:---dev}
    case "$MODE" in
        --dev|--release) ;;
        *)
            printf 'error: expected --dev or --release, got: %s\n' "$MODE" >&2
            exit 2
            ;;
    esac
}

require_blood() {
    if [ -z "$BLOOD" ]; then
        printf 'error: blood not found on PATH or at %s/.blood/bin/blood\n' "$HOME" >&2
        exit 1
    fi
}

require_architecture() {
    if [ -z "$ARCHITECTURE" ]; then
        printf 'error: architecture not found on PATH\n' >&2
        exit 1
    fi
}

require_no_args() {
    if [ "$#" -gt 0 ]; then
        printf 'error: unexpected argument: %s\n' "$1" >&2
        exit 2
    fi
}

require_max_one_arg() {
    if [ "$#" -gt 1 ]; then
        printf 'error: expected at most one argument, got: %s\n' "$*" >&2
        exit 2
    fi
}

is_macos() {
    [ "$OS" = "Darwin" ]
}

usage() {
    cat <<'EOF'
Usage: ./scripts/dev.sh <command> [options]

Commands:
  check                   Run architecture check, blood check, and blood lint
  test [filter]           Run all tests, or tests matching a substring
  verify                  Run all checks, tests, release build, and macOS bundle
  run [--dev|--release]   Build, bundle, stop the old app, and launch (default --dev)
  logs [--dev|--release]  Build and run in the foreground for live logs
  watch [--dev|--release] Rebuild and relaunch on file changes (default --dev)
  install                 Build release bundle and install to /Applications
  stop                    Stop the running blood-telegram process
  help, -h, --help        Show this help

Just recipes: just --list
EOF
}

main "$@"

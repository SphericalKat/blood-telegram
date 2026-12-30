#!/bin/sh
# Build a lightweight macOS .app bundle for Blood Telegram.
#
# Usage: ./scripts/bundle-macos.sh [--build]
#   --build   rebuild the release binary even if one already exists
#
# The bundle lands in dist/Blood Telegram.app. Credentials are read from the
# data-dir .env, never from inside the bundle.
set -eu

SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
ROOT=$(CDPATH= cd -- "$SCRIPT_DIR/.." && pwd)

APP_NAME="Blood Telegram"
EXEC_NAME="blood-telegram"
BUNDLE="$ROOT/dist/$APP_NAME.app"
CONTENTS="$BUNDLE/Contents"
DATA_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/blood-telegram"

force_build=0
for arg in "$@"; do
    case "$arg" in
        --build) force_build=1 ;;
        -h|--help)
            echo "usage: $0 [--build]"
            exit 0
            ;;
        *)
            echo "unknown option: $arg" >&2
            exit 2
            ;;
    esac
done

if command -v blood >/dev/null 2>&1; then
    BLOOD=blood
elif [ -x "$HOME/.blood/bin/blood" ]; then
    BLOOD="$HOME/.blood/bin/blood"
else
    BLOOD=""
fi

cd "$ROOT"

if [ "$force_build" -eq 1 ] || [ ! -x "$ROOT/$EXEC_NAME" ]; then
    if [ -z "$BLOOD" ]; then
        echo "error: $EXEC_NAME is missing and the blood toolchain was not found on PATH or in ~/.blood/bin" >&2
        exit 1
    fi
    echo "==> building release binary"
    "$BLOOD" build --release -o "$EXEC_NAME"
fi

if [ ! -x "$ROOT/$EXEC_NAME" ]; then
    echo "error: $EXEC_NAME was not produced" >&2
    exit 1
fi

echo "==> assembling $BUNDLE"
rm -rf "$BUNDLE"
mkdir -p "$CONTENTS/MacOS" "$CONTENTS/Resources"

cp "$ROOT/$EXEC_NAME" "$CONTENTS/MacOS/$EXEC_NAME"
chmod +x "$CONTENTS/MacOS/$EXEC_NAME"

if [ -f "$ROOT/assets/icons/AppIcon.icns" ]; then
    cp "$ROOT/assets/icons/AppIcon.icns" "$CONTENTS/Resources/AppIcon.icns"
else
    echo "warning: assets/icons/AppIcon.icns is missing" >&2
fi

if [ -d "$ROOT/assets/sounds" ]; then
    cp -R "$ROOT/assets/sounds" "$CONTENTS/Resources/sounds"
else
    echo "warning: assets/sounds is missing" >&2
fi

cat > "$CONTENTS/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key>
    <string>Blood Telegram</string>
    <key>CFBundleDisplayName</key>
    <string>Blood Telegram</string>
    <key>CFBundleIdentifier</key>
    <string>org.blood-lang.telegram</string>
    <key>CFBundleExecutable</key>
    <string>blood-telegram</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>0.1.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>NSSupportsAutomaticGraphicsSwitching</key>
    <true/>
</dict>
</plist>
PLIST

# Seed the data-dir .env so a Finder/Dock launch (CWD is /) still finds the
# credentials. The .env never goes inside the bundle.
if [ -f "$ROOT/.env" ] && [ ! -f "$DATA_DIR/.env" ]; then
    echo "==> seeding $DATA_DIR/.env"
    mkdir -p "$DATA_DIR"
    cp "$ROOT/.env" "$DATA_DIR/.env"
    chmod 600 "$DATA_DIR/.env"
fi

echo "==> done: $BUNDLE"

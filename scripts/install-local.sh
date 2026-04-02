#!/bin/bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
BUILD_DIR="$PROJECT_DIR/build/local-install"
DERIVED_DATA_DIR="$BUILD_DIR/DerivedData"
CONFIGURATION="${CONFIGURATION:-Release}"
APP_NAME="FineTune by Goniszewski"
APP_BUNDLE_NAME="$APP_NAME.app"
BUILT_APP="$DERIVED_DATA_DIR/Build/Products/$CONFIGURATION/$APP_BUNDLE_NAME"
TARGET_DIR="${TARGET_DIR:-/Applications}"
TARGET_APP="$TARGET_DIR/$APP_BUNDLE_NAME"
LAUNCH_AFTER_INSTALL=1

usage() {
    cat <<EOF
Usage: $(basename "$0") [--debug] [--no-launch] [--target-dir PATH]

Builds the local fork without distribution signing and installs it to:
  /Applications/FineTune by Goniszewski.app

Options:
  --debug            Build the Debug configuration instead of Release
  --no-launch        Do not reopen the app after installation
  --target-dir PATH  Install into a different directory
EOF
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --debug)
            CONFIGURATION="Debug"
            BUILT_APP="$DERIVED_DATA_DIR/Build/Products/$CONFIGURATION/$APP_BUNDLE_NAME"
            shift
            ;;
        --no-launch)
            LAUNCH_AFTER_INSTALL=0
            shift
            ;;
        --target-dir)
            TARGET_DIR="$2"
            TARGET_APP="$TARGET_DIR/$APP_BUNDLE_NAME"
            shift 2
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            echo "Unknown argument: $1" >&2
            usage >&2
            exit 1
            ;;
    esac
done

run_install_cmd() {
    if [[ -w "$TARGET_DIR" ]] || [[ ! -e "$TARGET_DIR" && -w "$(dirname "$TARGET_DIR")" ]]; then
        "$@"
    else
        sudo "$@"
    fi
}

echo "==> Building $APP_NAME ($CONFIGURATION)..."
rm -rf "$BUILD_DIR"
mkdir -p "$BUILD_DIR"

xcodebuild \
    -project "$PROJECT_DIR/FineTune.xcodeproj" \
    -scheme FineTune \
    -configuration "$CONFIGURATION" \
    -derivedDataPath "$DERIVED_DATA_DIR" \
    build \
    CODE_SIGNING_ALLOWED=NO

if [[ ! -d "$BUILT_APP" ]]; then
    echo "Built app not found at $BUILT_APP" >&2
    exit 1
fi

echo "==> Installing to $TARGET_APP..."
pkill -x "$APP_NAME" >/dev/null 2>&1 || true
run_install_cmd mkdir -p "$TARGET_DIR"
run_install_cmd rm -rf "$TARGET_APP"
run_install_cmd ditto "$BUILT_APP" "$TARGET_APP"

echo "==> Installed $APP_NAME"

if [[ "$LAUNCH_AFTER_INSTALL" -eq 1 ]]; then
    echo "==> Launching $APP_NAME..."
    open "$TARGET_APP"
fi

echo "==> Done"

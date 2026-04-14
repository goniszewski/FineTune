#!/bin/bash
set -euo pipefail

# FineTune DMG Build Script
# Requires: Xcode, Node.js 18+, GraphicsMagick, ImageMagick
# Install dependencies: brew install graphicsmagick imagemagick

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
BUILD_DIR="$PROJECT_DIR/build"
APP_NAME="FineTune by Goniszewski"
APP_BUNDLE_NAME="$APP_NAME.app"
EXPORT_OPTIONS_PLIST="$PROJECT_DIR/ExportOptions.plist"
DERIVED_DATA_DIR="$BUILD_DIR/DerivedData"
BUILT_APP="$DERIVED_DATA_DIR/Build/Products/Release/$APP_BUNDLE_NAME"
DMG_NAME="${APP_NAME}.dmg"

use_local_signing() {
    [[ ! -f "$EXPORT_OPTIONS_PLIST" ]] || grep -q "TEAM_ID_PLACEHOLDER" "$EXPORT_OPTIONS_PLIST"
}

echo "==> Cleaning build directory..."
rm -rf "$BUILD_DIR"
mkdir -p "$BUILD_DIR"

if use_local_signing; then
    echo "==> Building locally signed release app..."
    xcodebuild -project "$PROJECT_DIR/FineTune.xcodeproj" \
        -scheme FineTune \
        -configuration Release \
        -derivedDataPath "$DERIVED_DATA_DIR" \
        build \
        CODE_SIGNING_ALLOWED=NO

    if [[ ! -d "$BUILT_APP" ]]; then
        echo "Built app not found at $BUILT_APP" >&2
        exit 1
    fi

    echo "==> Copying release app into build directory..."
    ditto "$BUILT_APP" "$BUILD_DIR/$APP_BUNDLE_NAME"

    echo "==> Applying ad-hoc local signature..."
    codesign --force --deep --sign - \
        --entitlements "$PROJECT_DIR/FineTune/FineTune.entitlements" \
        "$BUILD_DIR/$APP_BUNDLE_NAME"
else
    echo "==> Building release archive..."
    xcodebuild -project "$PROJECT_DIR/FineTune.xcodeproj" \
        -scheme FineTune \
        -configuration Release \
        -archivePath "$BUILD_DIR/FineTune.xcarchive" \
        archive

    echo "==> Exporting notarized app..."
    xcodebuild -exportArchive \
        -archivePath "$BUILD_DIR/FineTune.xcarchive" \
        -exportPath "$BUILD_DIR" \
        -exportOptionsPlist "$EXPORT_OPTIONS_PLIST"
fi

echo "==> Creating DMG..."
if command -v npx >/dev/null 2>&1; then
    # create-dmg auto-generates professional layout with:
    # - App icon composited onto disk icon
    # - "Drag to Applications" layout
    # - Code signing
    npx create-dmg "$BUILD_DIR/$APP_BUNDLE_NAME" "$BUILD_DIR" --overwrite
else
    echo "npx not found; creating a simple DMG with hdiutil instead..."
    STAGING_DIR="$BUILD_DIR/dmg-staging"
    rm -rf "$STAGING_DIR"
    mkdir -p "$STAGING_DIR"
    ditto "$BUILD_DIR/$APP_BUNDLE_NAME" "$STAGING_DIR/$APP_BUNDLE_NAME"
    ln -s /Applications "$STAGING_DIR/Applications"
    rm -f "$BUILD_DIR/$DMG_NAME"
    hdiutil create \
        -volname "$APP_NAME" \
        -srcfolder "$STAGING_DIR" \
        -ov \
        -format UDZO \
        "$BUILD_DIR/$DMG_NAME"
fi

echo "==> Done!"
echo "DMG created at: $BUILD_DIR/"
ls -la "$BUILD_DIR"/*.dmg

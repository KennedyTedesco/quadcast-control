#!/bin/bash
# Usage: ./build.sh            build "build/QuadCast Control.app"
#        ./build.sh install    also copy the app to /Applications and start it
#        ./build.sh dmg        also package the app as "build/QuadCast-Control-<version>.dmg"
#
# Environment:
#   UNIVERSAL=1|0      build for arm64 and x86_64, or for this Mac only (default: 1 for dmg, 0 otherwise)
#   VERSION=<semver>   version of the built app (default: the version in Info.plist)
set -euo pipefail
cd "$(dirname "$0")"

COMMAND="${1:-}"
NAME="QuadCast Control"
EXECUTABLE="QuadCastControl"
APP="build/$NAME.app"
VERSION="${VERSION:-$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" Info.plist)}"

if [[ "$COMMAND" == "dmg" ]]; then
    UNIVERSAL="${UNIVERSAL:-1}"
fi

BUILD_ARGS=(-c release --product "$EXECUTABLE")
if [[ "${UNIVERSAL:-0}" == "1" ]]; then
    BUILD_ARGS+=(--arch arm64 --arch x86_64)
fi

swift build "${BUILD_ARGS[@]}"
BIN_DIR="$(swift build "${BUILD_ARGS[@]}" --show-bin-path)"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN_DIR/$EXECUTABLE" "$APP/Contents/MacOS/"
cp Resources/AppIcon.icns "$APP/Contents/Resources/"
# SwiftPM resource bundles of the dependencies. Bundle.module looks for them in Contents/Resources.
shopt -s nullglob
for bundle in "$BIN_DIR"/*.bundle; do
    cp -R "$bundle" "$APP/Contents/Resources/"
done
cp Info.plist "$APP/Contents/"
/usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $VERSION" "$APP/Contents/Info.plist"
codesign --force --sign - "$APP"
codesign --verify --deep --strict "$APP"
echo "Built $APP ($VERSION)"

if [[ "$COMMAND" == "install" ]]; then
    pkill -x "$EXECUTABLE" || true
    rm -rf "/Applications/$NAME.app"
    cp -R "$APP" /Applications/
    open "/Applications/$NAME.app"
    echo "Installed /Applications/$NAME.app"
fi

if [[ "$COMMAND" == "dmg" ]]; then
    DMG_NAME="QuadCast-Control-$VERSION.dmg"
    DMG="build/$DMG_NAME"
    STAGING="$(mktemp -d)"
    trap 'rm -rf "$STAGING"' EXIT

    cp -R "$APP" "$STAGING/"
    ln -s /Applications "$STAGING/Applications"
    # Spotlight or XProtect can lock the new volume for a moment: "hdiutil: create failed - Resource busy".
    MAX_ATTEMPTS=5
    for ((attempt = 1; ; attempt++)); do
        rm -f "$DMG"
        if hdiutil create -volname "$NAME" -srcfolder "$STAGING" -format UDZO -imagekey zlib-level=9 "$DMG"; then
            break
        fi
        if ((attempt == MAX_ATTEMPTS)); then
            rm -f "$DMG"
            echo "hdiutil create failed after $MAX_ATTEMPTS attempts" >&2
            exit 1
        fi
        echo "hdiutil create failed (attempt $attempt of $MAX_ATTEMPTS), retrying" >&2
        sleep $((attempt * 2))
    done
    hdiutil verify "$DMG"
    # The checksum file holds a bare filename, so that `shasum -c` works in the download folder.
    (cd build && shasum -a 256 "$DMG_NAME" > "$DMG_NAME.sha256")
    echo "Packaged $DMG"
    echo "Checksum $DMG.sha256"
fi

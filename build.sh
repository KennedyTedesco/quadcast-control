#!/bin/bash
# Usage: ./build.sh            build "build/QuadCast Control.app"
#        ./build.sh install    also copy the app to /Applications and start it
set -euo pipefail
cd "$(dirname "$0")"

NAME="QuadCast Control"
EXECUTABLE="QuadCastControl"
APP="build/$NAME.app"

swift build -c release --product "$EXECUTABLE"
BIN_DIR="$(swift build -c release --product "$EXECUTABLE" --show-bin-path)"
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
codesign --force --sign - "$APP"
echo "Built $APP"

if [[ "${1:-}" == "install" ]]; then
    pkill -x "$EXECUTABLE" || true
    rm -rf "/Applications/$NAME.app"
    cp -R "$APP" /Applications/
    open "/Applications/$NAME.app"
    echo "Installed /Applications/$NAME.app"
fi

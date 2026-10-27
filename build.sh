#!/bin/bash
# Usage: ./build.sh            build "build/QuadCast Control.app"
#        ./build.sh install    also copy the app to /Applications and start it
set -euo pipefail
cd "$(dirname "$0")"

NAME="QuadCast Control"
EXECUTABLE="QuadCastControl"
APP="build/$NAME.app"

swift build -c release
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp ".build/release/$EXECUTABLE" "$APP/Contents/MacOS/"
# SwiftPM resource bundles of the dependencies. Bundle.module looks for them in Contents/Resources.
cp -R .build/release/*.bundle "$APP/Contents/Resources/"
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

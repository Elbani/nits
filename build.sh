#!/bin/sh
# Builds build/Nits.app. The version comes from Info.plist.
#   ./build.sh           build the app
#   ./build.sh install   build, then copy it to /Applications
#   ./build.sh dmg       build, then package build/Nits-<version>.dmg
set -eu
cd "$(dirname "$0")"

VERSION=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" Info.plist)

swift build -c release
APP=build/Nits.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$(swift build -c release --show-bin-path)/Nits" "$APP/Contents/MacOS/Nits"
cp Info.plist "$APP/Contents/Info.plist"
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
codesign --force --sign - "$APP"
echo "Built $APP ($VERSION)"

case "${1:-}" in
install)
    rm -rf /Applications/Nits.app
    cp -R "$APP" /Applications/Nits.app
    echo "Installed /Applications/Nits.app"
    ;;
dmg)
    DMG="build/Nits-$VERSION.dmg"
    STAGE=$(mktemp -d)
    trap 'rm -rf "$STAGE"' EXIT
    cp -R "$APP" "$STAGE/Nits.app"
    ln -s /Applications "$STAGE/Applications"
    rm -f "$DMG"
    hdiutil create -volname "Nits $VERSION" -srcfolder "$STAGE" -format UDZO -ov "$DMG" >/dev/null
    echo "Built $DMG"
    ;;
esac

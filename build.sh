#!/bin/sh
# Builds build/Nits.app. The version comes from Info.plist.
#   ./build.sh           build the app
#   ./build.sh install   build, then copy it to /Applications
#   ./build.sh dmg       build, then package build/Nits-<version>.dmg
#   ./build.sh notarize  as dmg, then notarize and staple it
#
# Signing is ad-hoc unless NITS_SIGN_IDENTITY names a Developer ID
# certificate. Notarizing also needs a notarytool keychain profile, named
# by NITS_NOTARY_PROFILE (default: nits-notary).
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
SIGN_ID="${NITS_SIGN_IDENTITY:--}"
if [ "$SIGN_ID" = "-" ]; then
    codesign --force --sign - "$APP"
else
    codesign --force --options runtime --timestamp --sign "$SIGN_ID" "$APP"
fi
echo "Built $APP ($VERSION)"

case "${1:-}" in
install)
    rm -rf /Applications/Nits.app
    cp -R "$APP" /Applications/Nits.app
    echo "Installed /Applications/Nits.app"
    ;;
dmg|notarize)
    DMG="build/Nits-$VERSION.dmg"
    STAGE=$(mktemp -d)
    trap 'rm -rf "$STAGE"' EXIT
    cp -R "$APP" "$STAGE/Nits.app"
    ln -s /Applications "$STAGE/Applications"
    rm -f "$DMG"
    hdiutil create -volname "Nits $VERSION" -srcfolder "$STAGE" -format UDZO -ov "$DMG" >/dev/null
    if [ "$SIGN_ID" != "-" ]; then
        codesign --force --timestamp --sign "$SIGN_ID" "$DMG"
    fi
    echo "Built $DMG"
    if [ "$1" = "notarize" ]; then
        if [ "$SIGN_ID" = "-" ]; then
            echo "Set NITS_SIGN_IDENTITY to a Developer ID certificate to notarize." >&2
            exit 1
        fi
        xcrun notarytool submit "$DMG" --keychain-profile "${NITS_NOTARY_PROFILE:-nits-notary}" --wait
        xcrun stapler staple "$DMG"
        echo "Notarized $DMG"
    fi
    ;;
esac

#!/bin/sh
# Builds Leech.app from the built program: make-app.sh [FOLDER], ~/Applications unless told otherwise.
# LEECH_SIGN="Developer ID Application" signs it for other Macs. Without it the app is signed for this Mac only.
set -eu
cd "$(dirname "$0")"
app="${1:-$HOME/Applications}/Leech.app"
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources/Fonts"
cp leech "$app/Contents/MacOS/Leech"
cp design/Leech.icns LICENSE "$app/Contents/Resources/"
cp fonts/Archivo.ttf fonts/OFL.txt "$app/Contents/Resources/Fonts/"
cat > "$app/Contents/Info.plist" <<'P'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleName</key><string>Leech</string>
<key>CFBundleIdentifier</key><string>design.cello.leech</string>
<key>CFBundleExecutable</key><string>Leech</string>
<key>CFBundleIconFile</key><string>Leech</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>0.2.2</string>
<key>CFBundleVersion</key><string>3</string>
<key>LSMinimumSystemVersion</key><string>15.0</string>
<key>ATSApplicationFontsPath</key><string>Fonts</string>
<key>NSAppleEventsUsageDescription</key><string>Leech asks Finder to move apps that belong to the system to the Trash. macOS asks for your password.</string>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
P
# The menu bar item is its own small app inside, so opening Leech still opens the window.
menu="$app/Contents/Library/LoginItems/Leech Menu.app"
mkdir -p "$menu/Contents/MacOS"
cp leech "$menu/Contents/MacOS/Leech Menu"
sed -e 's/<string>Leech<\/string>/<string>Leech Menu<\/string>/' -e 's/design.cello.leech/design.cello.leech.menu/' \
    -e 's/<key>NSHighResolutionCapable/<key>LSUIElement<\/key><true\/>\n&/' "$app/Contents/Info.plist" > "$menu/Contents/Info.plist"
sign() {
    if [ -n "${LEECH_SIGN:-}" ]; then codesign --force --options runtime --timestamp --entitlements leech.entitlements --sign "$LEECH_SIGN" "$1"
    else codesign --force --sign - "$1"; fi
}
sign "$menu"
sign "$app"
codesign --verify --deep --strict "$app"

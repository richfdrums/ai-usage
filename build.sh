#!/bin/zsh
# Builds ".build/AI Usage.app". Pass --install to also copy it to ~/Applications.
set -euo pipefail
cd "${0:A:h}"
swift build -c release
app=".build/AI Usage.app" # hidden folder, so launchers only list the installed copy
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp icon/AppIcon.icns "$app/Contents/Resources/"
cp "$(swift build -c release --show-bin-path)/AIUsage" "$app/Contents/MacOS/AIUsage"
cat > "$app/Contents/Info.plist" <<'P'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>AIUsage</string>
<key>CFBundleIconFile</key><string>AppIcon</string>
<key>CFBundleIdentifier</key><string>local.ai-usage</string>
<key>CFBundleName</key><string>AI Usage</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>1.0</string>
<key>CFBundleVersion</key><string>1</string>
<key>LSMinimumSystemVersion</key><string>26.0</string>
<key>LSUIElement</key><true/>
</dict></plist>
P
# A certificate keeps the app's identity the same across builds, so macOS keeps trusting it
# with the saved key. Without one, fall back to an ad hoc signature.
identity="${SIGN_IDENTITY:-$(security find-identity -v -p codesigning | awk '/Apple Development/ {print $2; exit}')}"
codesign --force --sign "${identity:--}" "$app"
if [[ "${1:-}" == --install ]]; then
  mkdir -p ~/Applications
  rm -rf ~/Applications/"AI Usage.app"
  cp -R "$app" ~/Applications/
fi

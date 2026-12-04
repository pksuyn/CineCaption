#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
version=0.8.168
app="build/CineCaption-${version}.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
sources=()
while IFS= read -r file; do sources+=("$file"); done < <(find Sources -name '*.swift' | sort)
swiftc -module-cache-path "${TMPDIR:-/tmp}/cinecaption-swift-cache" "${sources[@]}" -o "$app/Contents/MacOS/CineCaption" -framework SwiftUI -framework AppKit -framework Security
cp Assets/CineCaption-fresh.icns "$app/Contents/Resources/CineCaption.icns"
cp Resources/SidebarLogo.png Resources/transcribe.py "$app/Contents/Resources/"
cat > "$app/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>CineCaption</string>
<key>CFBundleIdentifier</key><string>local.cinecaption.studio</string>
<key>CFBundleName</key><string>CineCaption</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>$version</string>
<key>CFBundleVersion</key><string>180</string>
<key>CFBundleIconFile</key><string>CineCaption.icns</string>
<key>LSMinimumSystemVersion</key><string>14.0</string>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
EOF
codesign --force --sign - "$app"
echo "$app"

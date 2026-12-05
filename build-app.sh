#!/bin/bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")" && pwd)"
XCODE="/Applications/Xcode.app/Contents/Developer"
TOOLCHAIN="$XCODE/Toolchains/XcodeDefault.xctoolchain/usr/bin"
SDK="$XCODE/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk"
APP="$ROOT/Engraving.app"
ICONSET="$ROOT/.build/AppIcon.iconset"
mkdir -p "$ROOT/.build/ModuleCache" "$ICONSET" "$APP/Contents/MacOS" "$APP/Contents/Resources"

for spec in "16 16x16" "32 16x16@2x" "32 32x32" "64 32x32@2x" \
            "128 128x128" "256 128x128@2x" "256 256x256" \
            "512 256x256@2x" "512 512x512" "1024 512x512@2x"; do
  size="${spec%% *}"
  name="${spec#* }"
  sips -z "$size" "$size" "$ROOT/Assets/AppIcon.png" --out "$ICONSET/icon_${name}.png" >/dev/null
done
iconutil -c icns "$ICONSET" -o "$ROOT/.build/AppIcon.icns"
"$TOOLCHAIN/swiftc" \
  -parse-as-library -O -sdk "$SDK" -target arm64-apple-macosx14.0 \
  -module-cache-path "$ROOT/.build/ModuleCache" \
  -framework SwiftUI -framework AppKit -framework UniformTypeIdentifiers -framework ImageIO -framework CoreImage \
  "$ROOT/EngravingApp.swift" -o "$APP/Contents/MacOS/Engraving"
cp "$ROOT/AppInfo.plist" "$APP/Contents/Info.plist"
cp "$ROOT/.build/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"
printf 'APPL????' > "$APP/Contents/PkgInfo"
codesign --force --deep --sign - "$APP"
echo "App created: $APP"

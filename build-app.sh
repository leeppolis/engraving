#!/bin/bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")" && pwd)"
XCODE="/Applications/Xcode.app/Contents/Developer"
TOOLCHAIN="$XCODE/Toolchains/XcodeDefault.xctoolchain/usr/bin"
SDK="$XCODE/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk"
APP="$ROOT/banknotes.app"
mkdir -p "$ROOT/.build/ModuleCache" "$APP/Contents/MacOS"
"$TOOLCHAIN/swiftc" \
  -parse-as-library -O -sdk "$SDK" -target arm64-apple-macosx14.0 \
  -module-cache-path "$ROOT/.build/ModuleCache" \
  -framework SwiftUI -framework AppKit -framework UniformTypeIdentifiers -framework ImageIO \
  "$ROOT/BanknotesApp.swift" -o "$APP/Contents/MacOS/banknotes"
cp "$ROOT/AppInfo.plist" "$APP/Contents/Info.plist"
printf 'APPL????' > "$APP/Contents/PkgInfo"
codesign --force --deep --sign - "$APP"
echo "App created: $APP"

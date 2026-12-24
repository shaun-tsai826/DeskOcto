#!/bin/bash
# 編譯並包成 build/DeskOcto.app 和 build/DeskOcto.zip（只需要 Command Line Tools，不用 Xcode）
set -euo pipefail
cd "$(dirname "$0")/.."

# 分別編 Intel 和 Apple Silicon，再合併成通用版（兩種 Mac 都能直接跑）
# 各用獨立的資料夾：新版 Swift 會把兩種架構輸出到同一個位置，互相覆蓋
X86=(-c release --triple x86_64-apple-macosx13.0 --scratch-path .build/x86_64)
ARM=(-c release --triple arm64-apple-macosx13.0 --scratch-path .build/arm64)
swift build "${X86[@]}" & X86_PID=$!
swift build "${ARM[@]}" & ARM_PID=$!
wait "$X86_PID"
wait "$ARM_PID"
X86_BIN=$(swift build "${X86[@]}" --show-bin-path)
ARM_BIN=$(swift build "${ARM[@]}" --show-bin-path)
APP=build/DeskOcto.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
lipo -create \
  "$X86_BIN/DeskOcto" \
  "$ARM_BIN/DeskOcto" \
  -output "$APP/Contents/MacOS/DeskOcto"
# 移除除錯資訊，避免執行檔帶有本機路徑
strip -S "$APP/Contents/MacOS/DeskOcto"
cp Resources/AppIcon.icns "$APP/Contents/Resources/"
cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>DeskOcto</string>
  <key>CFBundleDisplayName</key><string>DeskOcto</string>
  <key>CFBundleIdentifier</key><string>local.deskocto</string>
  <key>CFBundleExecutable</key><string>DeskOcto</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>0.10.0</string>
  <key>CFBundleVersion</key><string>11</string>
  <key>LSMinimumSystemVersion</key><string>13.0</string>
  <key>LSUIElement</key><true/>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSCalendarsFullAccessUsageDescription</key><string>讀取行事曆，讓小廢物在行程開始前提醒你。</string>
  <key>NSCalendarsUsageDescription</key><string>讀取行事曆，讓小廢物在行程開始前提醒你。</string>
</dict>
</plist>
PLIST
codesign --force --sign - "$APP" >/dev/null 2>&1 || true

# 把 App 和授權檔一起打包成分享用的壓縮檔
ZIP=build/DeskOcto.zip
STAGE=$(mktemp -d)
trap 'rm -rf "$STAGE"' EXIT
ditto "$APP" "$STAGE/DeskOcto.app"
cp LICENSE "$STAGE/"
rm -f "$ZIP"
ditto -c -k "$STAGE" "$ZIP"

echo "完成：$APP"
echo "完成：$ZIP"

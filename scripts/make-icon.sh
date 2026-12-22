#!/bin/bash
# 重新產生 Resources/AppIcon.icns（只有修改 scripts/icon/main.swift 的圖案後才需要執行）
set -euo pipefail
cd "$(dirname "$0")/.."

WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
mkdir -p "$WORK/AppIcon.iconset" Resources
swiftc -o "$WORK/make-icon" scripts/icon/main.swift \
  Sources/DeskOcto/PetArt.swift Sources/DeskOcto/Species.swift Sources/DeskOcto/Strings.swift
"$WORK/make-icon" "$WORK/AppIcon.iconset"
iconutil -c icns "$WORK/AppIcon.iconset" -o Resources/AppIcon.icns
echo "完成：Resources/AppIcon.icns"

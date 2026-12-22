#!/bin/bash
# 編譯、打包並發佈到 GitHub Release。版本號取自 scripts/build.sh。
#   ./scripts/release.sh                 發佈，送出前會先確認
#   ./scripts/release.sh --dry-run       只檢查和打包，不發佈
#   ./scripts/release.sh --notes 檔案    自己寫這一版的內容（預設列出上一版之後的提交）
set -euo pipefail
cd "$(dirname "$0")/.."

REPO=shaun-tsai826/DeskOcto
BRANCH=main
ZIP=build/DeskOcto.zip

# 提示文字
MSG_USAGE="用法：./scripts/release.sh [--dry-run] [--notes 檔案]"
MSG_NO_NOTES="找不到說明檔。"
MSG_NO_GH="需要先安裝 GitHub CLI（gh）。"
MSG_NO_AUTH="GitHub 尚未登入，請先執行：gh auth login"
MSG_BRANCH="請先切換到 ${BRANCH} 分支。"
MSG_DIRTY="還有未提交的修改，請先提交。"
MSG_SYNC="本機和 GitHub 的 ${BRANCH} 不一致，請先推送或更新。"
MSG_NO_VERSION="無法從 scripts/build.sh 讀到版本號。"
MSG_EXISTS="這個版本已經發佈過，請先修改 scripts/build.sh 裡的版本號："
MSG_MISMATCH="打包出來的版本號和 scripts/build.sh 不一致。"
MSG_CONFIRM="確定要公開發佈嗎？輸入 y 繼續："
MSG_CANCEL="已取消，沒有發佈。"
MSG_DRY="試跑完成，沒有發佈。"

die() { echo "錯誤：$1" >&2; exit 1; }

DRY=0
NOTES=""
while [ $# -gt 0 ]; do
  case "$1" in
    --dry-run) DRY=1; shift ;;
    --notes) [ $# -ge 2 ] || die "$MSG_USAGE"; NOTES="$2"; shift 2 ;;
    *) die "$MSG_USAGE" ;;
  esac
done

# 發佈前檢查
[ -z "$NOTES" ] || [ -f "$NOTES" ] || die "$MSG_NO_NOTES"
command -v gh >/dev/null || die "$MSG_NO_GH"
gh auth status >/dev/null 2>&1 || die "$MSG_NO_AUTH"
[ "$(git branch --show-current)" = "$BRANCH" ] || die "$MSG_BRANCH"
[ -z "$(git status --porcelain)" ] || die "$MSG_DIRTY"
git fetch --quiet --tags origin "$BRANCH"
COMMIT=$(git rev-parse HEAD)
[ "$COMMIT" = "$(git rev-parse FETCH_HEAD)" ] || die "$MSG_SYNC"
VERSION=$(sed -n 's#.*<key>CFBundleShortVersionString</key><string>\([0-9.]*\)</string>.*#\1#p' scripts/build.sh)
[ -n "$VERSION" ] || die "$MSG_NO_VERSION"
TAG="v${VERSION}"
if git rev-parse -q --verify "refs/tags/${TAG}" >/dev/null; then die "${MSG_EXISTS}${TAG}"; fi

./scripts/build.sh
[ "$(plutil -extract CFBundleShortVersionString raw build/DeskOcto.app/Contents/Info.plist)" = "$VERSION" ] || die "$MSG_MISMATCH"
codesign --verify --deep --strict build/DeskOcto.app

# 下載頁說明
BODY=$(mktemp)
trap 'rm -f "$BODY"' EXIT
{
  echo "## 這一版的內容"
  echo
  if [ -n "$NOTES" ]; then
    cat "$NOTES"
  else
    LAST=$(git describe --tags --abbrev=0 2>/dev/null || true)
    git log --reverse --format='- %s' "${LAST:+${LAST}..}HEAD"
  fi
  cat <<'TEXT'

## 安裝

需要 macOS 13 以上，Intel 和 Apple Silicon 都能用。下載 `DeskOcto.zip`，解壓縮後打開 `DeskOcto.app`。

這個 App 沒有經過 Apple 公證，第一次打開會被 macOS 擋下。請到「系統設定 > 隱私權與安全性」，按「強制打開」。
TEXT
} > "$BODY"

echo
echo "版本：${TAG}　儲存庫：${REPO}"
echo "----------"
cat "$BODY"
echo "----------"
if [ "$DRY" = 1 ]; then echo "$MSG_DRY"; exit 0; fi
printf '%s' "$MSG_CONFIRM"
read -r ANSWER || ANSWER=""
case "$ANSWER" in y|Y) ;; *) echo "$MSG_CANCEL"; exit 0 ;; esac

gh release create "$TAG" "$ZIP" --repo "$REPO" --target "$COMMIT" --title "DeskOcto ${TAG}" --notes-file "$BODY"

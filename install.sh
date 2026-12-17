#!/bin/bash
# TodoWidget 설치 / 업데이트 (같은 명령으로 최신 버전으로 덮어씀)
#   curl -fsSL https://raw.githubusercontent.com/Yoon-sua/todo-widget/main/install.sh | bash
set -euo pipefail
REPO="${TODO_WIDGET_REPO:-Yoon-sua/todo-widget}"
URL="https://github.com/$REPO/releases/latest/download/TodoWidget.zip"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT

echo "▸ TodoWidget 내려받는 중… ($REPO)"
curl -fL --progress-bar "$URL" -o "$TMP/TodoWidget.zip"
ditto -x -k "$TMP/TodoWidget.zip" "$TMP"

DEST=/Applications
[ -w "$DEST" ] || DEST="$HOME/Applications"
mkdir -p "$DEST"
pkill -x TodoWidget 2>/dev/null && sleep 1 || true      # 실행 중이면 종료 (데이터는 그대로)
rm -rf "$DEST/TodoWidget.app"
ditto "$TMP/TodoWidget.app" "$DEST/TodoWidget.app"
xattr -dr com.apple.quarantine "$DEST/TodoWidget.app" 2>/dev/null || true
open "$DEST/TodoWidget.app"

echo "✓ 설치 완료: $DEST/TodoWidget.app"
echo "  바탕화면 오른쪽 위에 위젯이 뜹니다. 메뉴 막대의 체크리스트 아이콘 → '로그인 시 자동 실행'을 켜 두세요."

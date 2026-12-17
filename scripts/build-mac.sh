#!/bin/bash
# 맥 앱 빌드: dist/TodoWidget.app + dist/TodoWidget-<버전>.dmg + dist/TodoWidget.zip
# Xcode 없이 Command Line Tools(swiftc) 만으로 빌드. 인텔·애플 실리콘 모두 동작(유니버설).
#   사용: scripts/build-mac.sh            (VERSION 파일의 버전)
#        REPO_URL=https://github.com/<owner>/<repo> scripts/build-mac.sh
set -euo pipefail
cd "$(dirname "$0")/.."
VERSION="${VERSION:-$(cat VERSION)}"
REPO_URL="${REPO_URL:-$(git remote get-url origin 2>/dev/null | sed -E 's#^git@github.com:#https://github.com/#; s#\.git$##' || true)}"
BUNDLE_ID="${BUNDLE_ID:-io.github.todowidget}"
APP=dist/TodoWidget.app
BUILD=build

rm -rf "$BUILD" dist && mkdir -p "$BUILD" "$APP/Contents/MacOS" "$APP/Contents/Resources"

echo "▸ 컴파일 (arm64 + x86_64)"
for arch in arm64 x86_64; do
  swiftc -O -target "$arch-apple-macos13.0" -o "$BUILD/TodoWidget-$arch" mac/Sources/*.swift
done
lipo -create -output "$APP/Contents/MacOS/TodoWidget" "$BUILD"/TodoWidget-arm64 "$BUILD"/TodoWidget-x86_64

echo "▸ 리소스"
sed -e "s#__VERSION__#$VERSION#g" -e "s#__REPO_URL__#$REPO_URL#g" -e "s#__BUNDLE_ID__#$BUNDLE_ID#g" mac/Info.plist > "$APP/Contents/Info.plist"
# 화면 = 프로토타입 그대로. 앱은 글꼴을 내장하므로 Google Fonts 링크는 뺀다
grep -v 'fonts.googleapis.com\|fonts.gstatic.com' prototype/index.html > "$APP/Contents/Resources/index.html"
cp mac/Resources/GowunDodum-Regular.ttf mac/Resources/OFL.txt "$APP/Contents/Resources/"

ICONSET="$BUILD/AppIcon.iconset"; mkdir -p "$ICONSET"
for s in 16 32 128 256 512; do
  sips -z $s $s mac/Resources/AppIcon-1024.png --out "$ICONSET/icon_${s}x${s}.png" >/dev/null
  sips -z $((s*2)) $((s*2)) mac/Resources/AppIcon-1024.png --out "$ICONSET/icon_${s}x${s}@2x.png" >/dev/null
done
iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/AppIcon.icns"

echo "▸ 서명"
if [ -n "${DEVELOPER_ID:-}" ]; then
  # Apple 개발자 계정이 있으면: DEVELOPER_ID="Developer ID Application: 이름 (TEAMID)"
  codesign --force --options runtime --timestamp -s "$DEVELOPER_ID" "$APP"
else
  codesign --force -s - "$APP"   # ad-hoc (무료). 처음 열 때 한 번 허용 필요 — README 참고
fi
codesign --verify --strict "$APP"

echo "▸ 패키지"
ditto -c -k --keepParent "$APP" dist/TodoWidget.zip
DMGDIR="$BUILD/dmg"; mkdir -p "$DMGDIR"
cp -R "$APP" "$DMGDIR/" && ln -s /Applications "$DMGDIR/Applications"
hdiutil create -quiet -volname "TodoWidget $VERSION" -srcfolder "$DMGDIR" -ov -format UDZO "dist/TodoWidget-$VERSION.dmg"
if [ -n "${DEVELOPER_ID:-}" ] && [ -n "${NOTARY_PROFILE:-}" ]; then
  # 공증: xcrun notarytool store-credentials 로 만든 프로필 이름
  codesign --force --timestamp -s "$DEVELOPER_ID" "dist/TodoWidget-$VERSION.dmg"
  xcrun notarytool submit "dist/TodoWidget-$VERSION.dmg" --keychain-profile "$NOTARY_PROFILE" --wait
  xcrun stapler staple "dist/TodoWidget-$VERSION.dmg"
fi
ls -lh dist

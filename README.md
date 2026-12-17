# TodoWidget — 맥 바탕화면 할 일 위젯

바탕화면에 붙어 있는 할 일 + 캘린더 위젯. 마감일을 정해 할 일을 넣고, 체크하면 목록에서 빠져 **체크한 날의 기록**으로 남습니다.

## 설치

**터미널 한 줄 (권장)** — 경고 없이 바로 설치·실행됩니다. 업데이트도 같은 명령.

```sh
curl -fsSL https://raw.githubusercontent.com/Yoon-sua/todo-widget/main/install.sh | bash
```

**DMG로 설치** — [Releases](https://github.com/Yoon-sua/todo-widget/releases/latest) 에서 `TodoWidget-x.y.z.dmg` 를 받아 TodoWidget 을 응용 프로그램 폴더로 드래그.
처음 열 때 "확인되지 않은 개발자" 경고가 뜨면 **시스템 설정 → 개인정보 보호 및 보안 → 맨 아래 '그래도 열기'** 를 한 번 눌러 주세요.
(아직 Apple 개발자 서명이 없어서 생기는 경고입니다.)

- macOS 13 Ventura 이상, Apple 실리콘·인텔 모두 지원
- 나라 설정이 한국이면 한국어, 그 밖에는 영어. 공휴일은 나라에 맞춰 빨간색으로 표시

## 사용법

| | |
|---|---|
| 추가 | 오른쪽 위 **＋ 추가**, 또는 위젯을 클릭해 둔 상태에서 **Enter** |
| 마감일 | 입력 줄의 날짜를 눌러 달력에서 선택 (같은 날을 다시 누르면 마감 없음) |
| 수정 | 남은 할 일 제목을 클릭 |
| 완료 | ○ 체크 → 목록에서 빠지고 오늘 기록으로 |
| 기록 보기 | 캘린더에서 날짜 클릭 → 그날 완료한 일. 되돌리기 가능 |
| 위젯 옮기기 | 빈 곳(제목·캘린더 머리 등)을 잡고 끌기 |

메뉴 막대의 체크리스트 아이콘: 위젯 보이기/숨기기 · 항상 위에 표시 · 위치 초기화 · **로그인 시 자동 실행** · 데이터 폴더 열기 · 업데이트 확인 · 종료

**업데이트**: 새 버전이 나오면 위젯 맨 위에 **[업데이트]** 버튼이 뜹니다. 누르면 받아서 다시 실행까지 자동 (데이터는 그대로). 실행할 때와 6시간마다 확인하고, 메뉴의 '업데이트 확인…'으로 바로 확인할 수도 있습니다.

데이터는 이 Mac 에만 저장됩니다: `~/Library/Application Support/TodoWidget/data.json`

### 삭제

```sh
pkill -x TodoWidget; rm -rf /Applications/TodoWidget.app
rm -rf ~/Library/Application\ Support/TodoWidget   # 데이터까지 지우려면
```

---

## 개발

| 경로 | 내용 |
|---|---|
| `prototype/index.html` | 위젯 화면 (HTML 프로토타입). 브라우저로 열면 체험용, 앱 안에서는 실제 화면 |
| `prototype/check.mjs` | 화면 동작 자동 점검 (헤드리스 Chrome) — `node prototype/check.mjs "$PWD/prototype/index.html"` |
| `mac/Sources/main.swift` | 맥 앱 껍데기: 테두리 없는 바탕화면 창, 데이터 저장, 메뉴 막대 메뉴 |
| `mac/Sources/Updater.swift` | 자동 업데이트: GitHub 최신 릴리스 확인 → zip 받아 제자리 교체 → 다시 실행 |
| `mac/Resources` | 내장 글꼴(고운돋움, SIL OFL), 앱 아이콘 |
| `scripts/build-mac.sh` | 앱 빌드 → `dist/` 에 `.app`, `.dmg`, `.zip` (Xcode 없이 Command Line Tools 만으로) |
| `install.sh` | 한 줄 설치 스크립트 (최신 릴리스 zip 을 받아 설치) |
| `.github/workflows/release.yml` | `v*` 태그를 올리면 빌드해서 Release 에 DMG·zip 업로드 |
| `docs/PLAN.md` | 기획 설계서 |
| `app/` | (이전 설계) SwiftUI + WidgetKit 네이티브 버전 — 위젯 갤러리용 위젯을 붙일 때 참고 |

```sh
open prototype/index.html                          # 화면 보기
scripts/build-mac.sh && open dist/TodoWidget.app   # 앱 빌드·실행
dist/TodoWidget.app/Contents/MacOS/TodoWidget --selftest   # 빌드한 앱 자체 점검
```

### 새 버전 배포

```sh
echo 1.0.1 > VERSION && git commit -am "v1.0.1"
git tag v1.0.1 && git push origin main v1.0.1   # → GitHub Actions 가 빌드해서 Release 생성
```

Apple 개발자 계정이 생기면 `DEVELOPER_ID`·`NOTARY_PROFILE` 환경변수로 서명·공증까지 됩니다 (`scripts/build-mac.sh` 참고) — 그러면 DMG 경고도 사라집니다.

---

**English** — A desktop to-do + calendar widget for macOS 13+. Install: `curl -fsSL https://raw.githubusercontent.com/Yoon-sua/todo-widget/main/install.sh | bash`, or download the DMG from Releases (first launch: System Settings → Privacy & Security → Open Anyway). Check a task and it moves to that day's record; click a date on the calendar to see what you finished.

Font: [Gowun Dodum](https://github.com/yangheeryu/Gowun-Dodum) — SIL Open Font License 1.1 (`mac/Resources/OFL.txt`).

// Xcode 없이(Command Line Tools 만으로) 핵심 로직을 검증하는 간단한 체크 실행기.
//   cd app/Packages/TodoCore && swift run TodoCoreChecks
import Foundation
import TodoCore

var failures = 0
func check(_ cond: @autoclosure () -> Bool, _ msg: String, line: Int = #line) {
    if cond() { print("  ✓ \(msg)") } else { failures += 1; print("  ✗ \(msg) (line \(line))") }
}

var cal = Calendar(identifier: .gregorian)
cal.timeZone = TimeZone(identifier: "Asia/Seoul")!
let today = Day(year: 2026, month: 12, day: 17)
func at(_ d: Day, _ h: Int, _ m: Int = 0) -> Date {
    cal.date(from: DateComponents(year: d.year, month: d.month, day: d.day, hour: h, minute: m))!
}

print("Day")
check(Day(string: "2026-12-17") == today, "문자열 파싱")
check(Day(string: "2026-13-01") == nil, "잘못된 월 거부")
check(today.adding(days: 15, calendar: cal) == Day(year: 2027, month: 1, day: 1), "연도 넘김")
check(today.days(to: Day(year: 2026, month: 12, day: 20), calendar: cal) == 3, "날짜 차이")

print("DueStatus")
check(DueStatus(due: nil, today: today, calendar: cal) == .none, "마감 없음")
check(DueStatus(due: today, today: today, calendar: cal).badge == "D-Day", "오늘 마감 → D-Day")
check(DueStatus(due: today.adding(days: -2, calendar: cal), today: today, calendar: cal) == .overdue(days: 2), "지남 → overdue")
check(DueStatus(due: today.adding(days: -2, calendar: cal), today: today, calendar: cal).badge == "D+2", "지남 배지 D+2")
check(DueStatus(due: today.adding(days: 2, calendar: cal), today: today, calendar: cal) == .soon(days: 2), "2일 남음 → soon")
check(DueStatus(due: today.adding(days: 3, calendar: cal), today: today, calendar: cal) == .later(days: 3), "3일 남음 → later")

print("완료 흐름")
var doc = TodoDocument()
let a = doc.add(title: "보고서 제출", createdOn: today.adding(days: -3, calendar: cal), dueOn: today.adding(days: 1, calendar: cal))!
let b = doc.add(title: "  ", createdOn: today, dueOn: nil)
let c = doc.add(title: "장보기", createdOn: today, dueOn: nil)!
let d = doc.add(title: "세금 납부", createdOn: today.adding(days: -10, calendar: cal), dueOn: today.adding(days: -1, calendar: cal))!
check(b == nil, "빈 제목은 추가 안 됨")
check(TodoLogic.activeList(doc.items).map(\.id) == [d.id, a.id, c.id], "정렬: 지난 마감 → 임박 → 마감 없음")

check(doc.complete(a.id, at: at(today, 9, 30)), "체크 성공")
check(!doc.complete(a.id, at: at(today, 10)), "중복 체크 무시 (완료 시각 유지)")
check(doc.complete(d.id, at: at(today.adding(days: -1, calendar: cal), 23, 59)), "어제 밤 체크")
check(doc.complete(c.id, at: at(today, 18)), "오늘 저녁 체크")
check(TodoLogic.activeList(doc.items).isEmpty, "체크하면 할 일 목록에서 사라짐")

let h = TodoLogic.history(doc.items, calendar: cal)
check(h.map(\.day) == [today, today.adding(days: -1, calendar: cal)], "기록: 체크한 날짜별, 최근 날짜 먼저")
check(h.first?.items.map(\.id) == [c.id, a.id], "같은 날 안에서는 늦게 체크한 것 먼저")
check(TodoLogic.doneCount(on: today, in: doc.items, calendar: cal) == 2, "오늘 완료 2건")

check(doc.reopen(a.id), "완료 취소")
check(TodoLogic.activeList(doc.items).map(\.id) == [a.id], "취소하면 목록으로 복귀")

print("저장소")
let dir = FileManager.default.temporaryDirectory.appendingPathComponent("todocore-\(UUID().uuidString)")
let store = TodoStore(fileURL: dir.appendingPathComponent("todos.json"))
check((try? store.load().items.isEmpty) == true, "파일 없으면 빈 문서")
try store.save(doc)
let loaded = try store.load()
check(loaded.items == doc.items, "저장 → 읽기 왕복 동일")
try store.mutate { $0.complete(a.id, at: at(today, 20)) }
let afterMutate = try store.load()
check(afterMutate.items.first { $0.id == a.id }?.isDone == true, "mutate 로 완료 반영")
let json = try String(contentsOf: store.fileURL, encoding: .utf8)
check(json.contains("\"dueOn\" : \"2026-12-18\""), "날짜는 yyyy-MM-dd 문자열로 저장")
try? FileManager.default.removeItem(at: dir)

print(failures == 0 ? "\n모두 통과" : "\n실패 \(failures)건")
exit(failures == 0 ? 0 : 1)

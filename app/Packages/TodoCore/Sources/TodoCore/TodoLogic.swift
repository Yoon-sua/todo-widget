import Foundation

/// 마감일 기준 상태. 위젯·앱의 색/배지 표시에 쓴다.
public enum DueStatus: Equatable, Sendable {
    case none              // 마감일 없음
    case overdue(days: Int) // 지남 (days > 0)
    case today
    case soon(days: Int)   // 1~2일 남음
    case later(days: Int)  // 3일 이상 남음

    public init(due: Day?, today: Day, calendar: Calendar = .current) {
        guard let due else { self = .none; return }
        let d = today.days(to: due, calendar: calendar)
        switch d {
        case ..<0: self = .overdue(days: -d)
        case 0: self = .today
        case 1...2: self = .soon(days: d)
        default: self = .later(days: d)
        }
    }

    /// "D-3", "D-Day", "D+2" 형식. 마감일이 없으면 nil.
    public var badge: String? {
        switch self {
        case .none: return nil
        case .overdue(let d): return "D+\(d)"
        case .today: return "D-Day"
        case .soon(let d), .later(let d): return "D-\(d)"
        }
    }
}

/// 완료 기록의 하루치 묶음.
public struct DoneDay: Identifiable, Hashable, Sendable {
    public var id: Day { day }
    public let day: Day
    public let items: [TodoItem]
}

public enum TodoLogic {
    /// 할 일 목록: 미완료만, 마감일 빠른 순 → 마감일 없는 것은 뒤 → 같으면 생성일 순.
    public static func activeList(_ items: [TodoItem]) -> [TodoItem] {
        items.filter { !$0.isDone }.sorted { a, b in
            switch (a.dueOn, b.dueOn) {
            case let (x?, y?) where x != y: return x < y
            case (_?, nil): return true
            case (nil, _?): return false
            default:
                if a.createdOn != b.createdOn { return a.createdOn < b.createdOn }
                return a.title.localizedStandardCompare(b.title) == .orderedAscending
            }
        }
    }

    /// 완료 기록: 체크한 날짜별로 묶고 최근 날짜가 위. 같은 날 안에서는 늦게 체크한 것이 위.
    public static func history(_ items: [TodoItem], calendar: Calendar = .current) -> [DoneDay] {
        let done = items.filter(\.isDone)
        let grouped = Dictionary(grouping: done) { Day($0.completedAt!, calendar: calendar) }
        return grouped.keys.sorted(by: >).map { day in
            DoneDay(day: day, items: grouped[day]!.sorted { $0.completedAt! > $1.completedAt! })
        }
    }

    /// 특정 날짜에 완료한 개수.
    public static func doneCount(on day: Day, in items: [TodoItem], calendar: Calendar = .current) -> Int {
        items.filter { $0.completedAt.map { Day($0, calendar: calendar) } == day }.count
    }
}

/// 저장된 전체 데이터. 버전 필드를 둬서 나중에 형식이 바뀌어도 마이그레이션할 수 있게 한다.
public struct TodoDocument: Codable, Sendable {
    public var version: Int = 1
    public var items: [TodoItem] = []

    public init(items: [TodoItem] = []) { self.items = items }

    public mutating func add(title: String, note: String? = nil, createdOn: Day, dueOn: Day?) -> TodoItem? {
        let t = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return nil }
        let item = TodoItem(title: t, note: note, createdOn: createdOn, dueOn: dueOn)
        items.append(item)
        return item
    }

    /// 체크 → 할 일 목록에서 빠지고 `at` 날짜의 기록으로 남는다. 이미 완료된 건 그대로 둔다(위젯 중복 탭 방지).
    @discardableResult
    public mutating func complete(_ id: UUID, at: Date) -> Bool {
        guard let i = items.firstIndex(where: { $0.id == id }), items[i].completedAt == nil else { return false }
        items[i].completedAt = at
        return true
    }

    /// 완료 취소 → 다시 할 일 목록으로.
    @discardableResult
    public mutating func reopen(_ id: UUID) -> Bool {
        guard let i = items.firstIndex(where: { $0.id == id }), items[i].completedAt != nil else { return false }
        items[i].completedAt = nil
        return true
    }

    public mutating func update(_ item: TodoItem) {
        guard let i = items.firstIndex(where: { $0.id == item.id }) else { return }
        items[i] = item
    }

    public mutating func delete(_ id: UUID) {
        items.removeAll { $0.id == id }
    }
}

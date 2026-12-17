import Foundation

/// 할 일 한 건.
/// - `createdOn` / `dueOn` 은 "날짜" 단위(시각 없음)라서 `Day` 로 저장한다. 시간대가 바뀌어도 날짜가 밀리지 않게 하려는 것.
/// - `completedAt` 은 체크한 실제 시각. `nil` 이면 아직 할 일 목록에 있고, 값이 있으면 그날의 기록으로 옮겨진다.
public struct TodoItem: Codable, Identifiable, Hashable, Sendable {
    public var id: UUID
    public var title: String
    public var note: String?
    public var createdOn: Day
    public var dueOn: Day?
    public var completedAt: Date?

    public init(
        id: UUID = UUID(),
        title: String,
        note: String? = nil,
        createdOn: Day,
        dueOn: Day? = nil,
        completedAt: Date? = nil
    ) {
        self.id = id
        self.title = title
        self.note = note
        self.createdOn = createdOn
        self.dueOn = dueOn
        self.completedAt = completedAt
    }

    public var isDone: Bool { completedAt != nil }
}

/// 시각 없는 날짜 (예: 2026-12-17). JSON 에는 "2026-12-17" 문자열로 들어간다.
public struct Day: Codable, Hashable, Comparable, Sendable, CustomStringConvertible {
    public let year: Int
    public let month: Int
    public let day: Int

    public init(year: Int, month: Int, day: Int) {
        self.year = year
        self.month = month
        self.day = day
    }

    public init(_ date: Date, calendar: Calendar = .current) {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        self.init(year: c.year!, month: c.month!, day: c.day!)
    }

    /// "yyyy-MM-dd" 파싱. 형식이 틀리면 nil.
    public init?(string: String) {
        let parts = string.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3, (1...12).contains(parts[1]), (1...31).contains(parts[2]) else { return nil }
        self.init(year: parts[0], month: parts[1], day: parts[2])
    }

    public var description: String { String(format: "%04d-%02d-%02d", year, month, day) }

    public func date(calendar: Calendar = .current) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day))!
    }

    /// self 에서 other 까지 며칠인지 (other 가 미래면 양수).
    public func days(to other: Day, calendar: Calendar = .current) -> Int {
        calendar.dateComponents([.day], from: date(calendar: calendar), to: other.date(calendar: calendar)).day!
    }

    public func adding(days n: Int, calendar: Calendar = .current) -> Day {
        Day(calendar.date(byAdding: .day, value: n, to: date(calendar: calendar))!, calendar: calendar)
    }

    public static func < (a: Day, b: Day) -> Bool {
        (a.year, a.month, a.day) < (b.year, b.month, b.day)
    }

    public init(from decoder: Decoder) throws {
        let s = try decoder.singleValueContainer().decode(String.self)
        guard let d = Day(string: s) else {
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "잘못된 날짜: \(s)"))
        }
        self = d
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        try c.encode(description)
    }
}

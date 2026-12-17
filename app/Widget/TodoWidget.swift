import AppIntents
import SwiftUI
import TodoCore
import WidgetKit

// MARK: - Timeline

struct TodoEntry: TimelineEntry {
    let date: Date
    let today: Day
    let active: [TodoItem]
    let doneToday: [TodoItem]
}

struct TodoProvider: TimelineProvider {
    func placeholder(in context: Context) -> TodoEntry { .sample }

    func getSnapshot(in context: Context, completion: @escaping (TodoEntry) -> Void) {
        completion(context.isPreview ? .sample : load(at: Date()))
    }

    /// 데이터가 바뀌면 앱/인텐트가 reload 를 요청하므로, 여기서는 "날짜가 바뀌는 순간"만 예약한다.
    /// 자정이 지나면 D-day 와 '오늘 완료' 가 새 날짜 기준으로 다시 계산된다.
    func getTimeline(in context: Context, completion: @escaping (Timeline<TodoEntry>) -> Void) {
        let now = Date()
        let midnight = Calendar.current.startOfDay(for: now.addingTimeInterval(86_400))
        completion(Timeline(entries: [load(at: now), load(at: midnight)], policy: .after(midnight)))
    }

    private func load(at date: Date) -> TodoEntry {
        let items = (try? AppConfig.store.load().items) ?? []
        let today = Day(date)
        let doneToday = TodoLogic.history(items).first { $0.day == today }?.items ?? []
        return TodoEntry(date: date, today: today, active: TodoLogic.activeList(items), doneToday: doneToday)
    }
}

// MARK: - Views

struct TodoWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: TodoEntry

    private var maxRows: Int {
        switch family {
        case .systemSmall: return 4
        case .systemMedium: return 3
        case .systemLarge: return 9
        default: return 12 // systemExtraLarge
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            header
            if entry.active.isEmpty {
                Spacer()
                Text("할 일을 모두 끝냈어요 🎉")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
                Spacer()
            } else {
                ForEach(entry.active.prefix(maxRows)) { item in
                    TodoRow(item: item, today: entry.today, compact: family == .systemSmall)
                }
                if entry.active.count > maxRows {
                    Text("외 \(entry.active.count - maxRows)개")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }
            if family != .systemSmall { footer }
        }
        .widgetURL(URL(string: "\(AppConfig.urlScheme)://open"))
    }

    private var header: some View {
        HStack {
            Text("할 일").font(.headline)
            Text("\(entry.active.count)").font(.headline).foregroundStyle(.secondary)
            Spacer()
            // 위젯에서는 텍스트 입력이 불가능 → '+' 는 앱의 추가 화면을 연다.
            Link(destination: URL(string: "\(AppConfig.urlScheme)://new")!) {
                Image(systemName: "plus.circle.fill").font(.title3)
            }
        }
    }

    private var footer: some View {
        HStack(spacing: 4) {
            Image(systemName: "checkmark.seal.fill").foregroundStyle(.green)
            Text("오늘 완료 \(entry.doneToday.count)")
            if let last = entry.doneToday.first {
                Spacer()
                Button(intent: ReopenTodoIntent(id: last.id)) {
                    Text("되돌리기")
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
            }
        }
        .font(.caption)
    }
}

struct TodoRow: View {
    let item: TodoItem
    let today: Day
    let compact: Bool

    var body: some View {
        HStack(spacing: 6) {
            Button(intent: CompleteTodoIntent(id: item.id)) {
                Image(systemName: "circle")
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)

            Text(item.title)
                .font(compact ? .caption : .callout)
                .lineLimit(1)
            Spacer(minLength: 2)
            DueBadge(due: item.dueOn, today: today)
        }
    }
}

// MARK: - Widget

struct TodoListWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: AppConfig.widgetKind, provider: TodoProvider()) { entry in
            TodoWidgetView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("할 일")
        .description("마감일 순으로 할 일을 보고, 바로 체크해서 오늘의 기록으로 남깁니다.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .systemExtraLarge])
    }
}

@main
struct TodoWidgetBundle: WidgetBundle {
    var body: some Widget {
        TodoListWidget()
    }
}

// MARK: - Sample

extension TodoEntry {
    static var sample: TodoEntry {
        let today = Day(Date())
        return TodoEntry(
            date: Date(),
            today: today,
            active: [
                TodoItem(title: "세금 납부", createdOn: today.adding(days: -5), dueOn: today.adding(days: -1)),
                TodoItem(title: "주간 보고서 제출", createdOn: today.adding(days: -2), dueOn: today),
                TodoItem(title: "치과 예약", createdOn: today, dueOn: today.adding(days: 2)),
                TodoItem(title: "책 반납", createdOn: today, dueOn: nil),
            ],
            doneToday: [TodoItem(title: "메일 회신", createdOn: today, completedAt: Date())]
        )
    }
}

#Preview(as: .systemMedium) {
    TodoListWidget()
} timeline: {
    TodoEntry.sample
}

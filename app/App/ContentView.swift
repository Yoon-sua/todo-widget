import SwiftUI
import TodoCore

struct ContentView: View {
    enum Tab: String, CaseIterable { case todo = "할 일", history = "기록" }

    let compact: Bool
    @EnvironmentObject private var model: TodoModel
    @State private var tab: Tab = .todo
    @FocusState private var titleFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            Picker("", selection: $tab) {
                ForEach(Tab.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .padding(10)

            switch tab {
            case .todo:
                AddTodoForm(titleFocused: $titleFocused)
                Divider()
                TodoListView()
            case .history:
                HistoryView()
            }
        }
        .onOpenURL { url in
            tab = .todo
            if url.host == "new" { titleFocused = true }
        }
        .onAppear { model.reload() }
    }
}

// MARK: - 추가

struct AddTodoForm: View {
    @EnvironmentObject private var model: TodoModel
    var titleFocused: FocusState<Bool>.Binding

    @State private var title = ""
    @State private var createdOn = Date()
    @State private var hasDue = true
    @State private var dueOn = Calendar.current.date(byAdding: .day, value: 1, to: Date())!

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            TextField("할 일을 입력하고 Enter", text: $title)
                .textFieldStyle(.roundedBorder)
                .focused(titleFocused)
                .onSubmit(submit)
            HStack {
                DatePicker("생성일", selection: $createdOn, displayedComponents: .date)
                Spacer()
                Toggle("마감", isOn: $hasDue).toggleStyle(.checkbox)
                DatePicker("", selection: $dueOn, in: createdOn..., displayedComponents: .date)
                    .labelsHidden()
                    .disabled(!hasDue)
            }
            .font(.caption)
        }
        .padding(.horizontal, 10)
        .padding(.bottom, 10)
    }

    private func submit() {
        if model.add(title: title, createdOn: Day(createdOn), dueOn: hasDue ? Day(dueOn) : nil) {
            title = ""
            createdOn = Date()
        }
    }
}

// MARK: - 목록

struct TodoListView: View {
    @EnvironmentObject private var model: TodoModel

    var body: some View {
        if model.active.isEmpty {
            ContentUnavailableView("할 일이 없어요", systemImage: "checkmark.circle", description: Text("위에서 새 할 일을 추가하세요."))
        } else {
            List(model.active) { item in
                HStack(spacing: 8) {
                    Button { withAnimation { model.complete(item) } } label: {
                        Image(systemName: "circle").foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.title)
                        Text("생성 \(item.createdOn.short)" + (item.dueOn.map { " · 마감 \($0.short)" } ?? ""))
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    DueBadge(due: item.dueOn, today: model.today)
                }
                .contextMenu {
                    Button("완료") { model.complete(item) }
                    Button("삭제", role: .destructive) { model.delete(item) }
                }
            }
            .listStyle(.inset)
        }
    }
}

// MARK: - 기록

struct HistoryView: View {
    @EnvironmentObject private var model: TodoModel

    var body: some View {
        if model.history.isEmpty {
            ContentUnavailableView("아직 기록이 없어요", systemImage: "calendar", description: Text("할 일을 체크하면 그날의 기록으로 남습니다."))
        } else {
            List {
                ForEach(model.history) { day in
                    Section {
                        ForEach(day.items) { item in
                            HStack {
                                Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.title)
                                    Text(detail(item)).font(.caption2).foregroundStyle(.secondary)
                                }
                                Spacer()
                                Text(item.completedAt!, format: .dateTime.hour().minute())
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }
                            .contextMenu {
                                Button("되돌리기 (할 일로)") { model.reopen(item) }
                                Button("삭제", role: .destructive) { model.delete(item) }
                            }
                        }
                    } header: {
                        Text("\(day.day.long) · \(day.items.count)건")
                    }
                }
            }
            .listStyle(.inset)
        }
    }

    private func detail(_ item: TodoItem) -> String {
        var s = "생성 \(item.createdOn.short)"
        if let due = item.dueOn {
            let done = Day(item.completedAt!)
            s += " · 마감 \(due.short)"
            if done > due { s += " · \(due.days(to: done))일 늦음" }
        }
        return s
    }
}

// MARK: - 날짜 표시

extension Day {
    var short: String { "\(month)/\(day)" }
    var long: String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "ko_KR")
        f.dateFormat = "M월 d일 (E)"
        return f.string(from: date())
    }
}

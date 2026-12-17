import AppKit
import Combine
import Foundation
import TodoCore
import WidgetKit

/// 앱 화면 상태. 모든 변경은 TodoStore 에 저장하고 위젯을 새로고침한다.
@MainActor
final class TodoModel: ObservableObject {
    @Published private(set) var items: [TodoItem] = []
    @Published var lastError: String?

    private let store = AppConfig.store
    private var observers: [Any] = []

    init() {
        reload()
        // 위젯에서 체크하면 파일이 바뀌므로, 앱이 앞으로 올 때마다 다시 읽는다.
        observers.append(NotificationCenter.default.addObserver(
            forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.reload() }
        })
    }

    var today: Day { Day(Date()) }
    var active: [TodoItem] { TodoLogic.activeList(items) }
    var history: [DoneDay] { TodoLogic.history(items) }

    func reload() {
        do { items = try store.load().items } catch { lastError = error.localizedDescription }
    }

    func add(title: String, createdOn: Day, dueOn: Day?) -> Bool {
        var added = false
        change { added = $0.add(title: title, createdOn: createdOn, dueOn: dueOn) != nil }
        return added
    }

    func complete(_ item: TodoItem) { change { $0.complete(item.id, at: Date()) } }
    func reopen(_ item: TodoItem) { change { $0.reopen(item.id) } }
    func delete(_ item: TodoItem) { change { $0.delete(item.id) } }
    func update(_ item: TodoItem) { change { $0.update(item) } }

    private func change(_ body: (inout TodoDocument) -> Void) {
        do {
            let doc = try store.mutate { doc -> TodoDocument in body(&doc); return doc }
            items = doc.items
            WidgetCenter.shared.reloadTimelines(ofKind: AppConfig.widgetKind)
        } catch {
            lastError = error.localizedDescription
        }
    }
}

import AppIntents
import Foundation
import TodoCore
import WidgetKit

/// 위젯의 체크 버튼이 실행하는 인텐트 (macOS 14+ 인터랙티브 위젯).
/// 앱을 열지 않고 위젯 프로세스 안에서 바로 실행된다. 실행 후 WidgetKit 이 타임라인을 다시 불러온다.
struct CompleteTodoIntent: AppIntent {
    static var title: LocalizedStringResource = "할 일 완료"
    static var isDiscoverable = false

    @Parameter(title: "할 일 ID") var todoID: String

    init() {}
    init(id: UUID) { todoID = id.uuidString }

    func perform() async throws -> some IntentResult {
        guard let id = UUID(uuidString: todoID) else { return .result() }
        try AppConfig.store.mutate { $0.complete(id, at: Date()) }
        return .result()
    }
}

/// 방금 체크한 것을 되돌리는 인텐트 (위젯 하단 "되돌리기").
struct ReopenTodoIntent: AppIntent {
    static var title: LocalizedStringResource = "완료 취소"
    static var isDiscoverable = false

    @Parameter(title: "할 일 ID") var todoID: String

    init() {}
    init(id: UUID) { todoID = id.uuidString }

    func perform() async throws -> some IntentResult {
        guard let id = UUID(uuidString: todoID) else { return .result() }
        try AppConfig.store.mutate { $0.reopen(id) }
        return .result()
    }
}

import Foundation
import TodoCore

/// 앱·위젯 양쪽 타깃에 모두 포함되는 공통 설정.
enum AppConfig {
    /// project.yml 의 APP_GROUP 과 같아야 한다. (macOS 는 "<TeamID>.<식별자>" 형식)
    static let appGroup = Bundle.main.object(forInfoDictionaryKey: "AppGroupIdentifier") as? String
        ?? "TEAMID.com.example.todowidget"

    static let widgetKind = "TodoListWidget"
    static let urlScheme = "todowidget"

    static var store: TodoStore { TodoStore.shared(appGroup: appGroup) }
}

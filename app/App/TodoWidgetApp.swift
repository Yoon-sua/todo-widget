import ServiceManagement
import SwiftUI
import TodoCore

/// 메뉴 막대 앱 + 메인 창.
/// - 메뉴 막대 아이콘: 빠른 추가와 목록 확인 (Dock 아이콘 없음, Info.plist LSUIElement)
/// - 메인 창: 위젯을 클릭하거나 '+' 를 누르면 열린다 (todowidget://open, todowidget://new)
@main
struct TodoWidgetApp: App {
    @StateObject private var model = TodoModel()

    var body: some Scene {
        MenuBarExtra {
            ContentView(compact: true)
                .environmentObject(model)
                .frame(width: 340, height: 460)
        } label: {
            Label("\(model.active.count)", systemImage: "checklist")
        }
        .menuBarExtraStyle(.window)

        Window("할 일", id: "main") {
            ContentView(compact: false)
                .environmentObject(model)
                .frame(minWidth: 420, minHeight: 520)
        }
        .handlesExternalEvents(matching: ["open", "new"])

        Settings {
            SettingsView()
        }
    }
}

struct SettingsView: View {
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled

    var body: some View {
        Form {
            Toggle("로그인 시 자동 실행", isOn: $launchAtLogin)
                .onChange(of: launchAtLogin) { _, on in
                    try? on ? SMAppService.mainApp.register() : SMAppService.mainApp.unregister()
                }
            Text("위젯 추가: 바탕화면 우클릭 → '위젯 편집…' → '할 일' 검색")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .padding()
        .frame(width: 360)
    }
}

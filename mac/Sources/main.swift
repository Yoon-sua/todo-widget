// TodoWidget — 바탕화면에 떠 있는 할 일 위젯 (macOS 13+)
//
// 화면은 prototype/index.html 을 그대로 씀 (빌드 때 번들 Resources 로 복사).
// 이 파일은 그 화면을 테두리 없는 창(NSPanel)에 띄우고, 데이터 저장·창 이동·메뉴 막대 메뉴를 맡는다.
// 데이터: ~/Library/Application Support/TodoWidget/data.json (페이지의 localStorage 내용을 그대로 저장)

import AppKit
import ServiceManagement
import WebKit

// 나라가 한국이면 한국어, 아니면 영어 (화면 쪽 규칙과 같음)
let isKorean = Locale.current.region?.identifier == "KR"
func L(_ ko: String, _ en: String) -> String { isKorean ? ko : en }

let appVersion = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "dev"
let repoURL = Bundle.main.infoDictionary?["TWRepoURL"] as? String ?? ""
let selfTest = CommandLine.arguments.contains("--selftest")

// MARK: - 저장소

final class Store {
    let url: URL
    init() {
        let dir: URL
        if let custom = ProcessInfo.processInfo.environment["TODO_WIDGET_DATA_DIR"] {
            dir = URL(fileURLWithPath: custom)
        } else {
            dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
                .appendingPathComponent("TodoWidget")
        }
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        url = dir.appendingPathComponent("data.json")
    }
    func load() -> [String: String] {
        guard let d = try? Data(contentsOf: url),
              let o = try? JSONDecoder().decode([String: String].self, from: d) else { return [:] }
        return o
    }
    func save(_ o: [String: String]) {
        let enc = JSONEncoder(); enc.outputFormatting = [.sortedKeys]
        if let d = try? enc.encode(o) { try? d.write(to: url, options: .atomic) }
    }
}

// MARK: - 창

final class WidgetPanel: NSPanel {
    override var canBecomeKey: Bool { true }   // 테두리 없어도 글자 입력 가능
    override var canBecomeMain: Bool { false }
}

final class WidgetWebView: WKWebView {
    // 앱이 비활성일 때도 첫 클릭이 바로 체크·버튼으로 먹히게
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

// MARK: - 앱

final class AppDelegate: NSObject, NSApplicationDelegate, WKScriptMessageHandler, WKNavigationDelegate, NSWindowDelegate, NSMenuDelegate {
    let store = Store()
    let defaults = UserDefaults.standard
    var panel: WidgetPanel!
    var web: WidgetWebView!
    var statusItem: NSStatusItem!
    var lastMouseDown: NSEvent?
    let updater = Updater()
    var pageReady = false
    let width: CGFloat = 340

    var onTop: Bool {
        get { defaults.bool(forKey: "onTop") }
        set { defaults.set(newValue, forKey: "onTop"); applyLevel() }
    }

    func applicationDidFinishLaunching(_ note: Notification) {
        makePanel()
        makeStatusItem()
        // 창 이동용: 마지막 마우스 누름을 기억 (페이지가 '빈 곳'이라고 알려 주면 그 이벤트로 창을 끈다)
        NSEvent.addLocalMonitorForEvents(matching: .leftMouseDown) { [weak self] e in
            if e.window === self?.panel { self?.lastMouseDown = e }
            return e
        }
        if selfTest { DispatchQueue.main.asyncAfter(deadline: .now() + 20) { print("SELFTEST TIMEOUT"); exit(1) } }
        // 새 버전 확인: 실행할 때 + 6시간마다 (점검·캡처 모드에서는 안 함)
        let quiet = selfTest || CommandLine.arguments.contains("--snapshot")
        if !quiet && appVersion != "dev" {
            updater.onChange = { [weak self] in self?.pushUpdateState() }
            updater.start()
        }
        // --update-now: 테스트용. 새 버전이 있으면 바로 설치
        if CommandLine.arguments.contains("--update-now") {
            updater.check { _ in
                print("UPDATE available=\(self.updater.available?.version ?? "none") current=\(appVersion)")
                self.updater.install { print("UPDATE failed: \($0)"); exit(1) }
            }
        }
    }

    // 위젯 맨 위 [업데이트] 띠
    func pushUpdateState(_ state: String = "") {
        guard pageReady else { return }
        let v = updater.available.map { "'\($0.version)'" } ?? "null"
        web.evaluateJavaScript("setUpdate(\(v), '\(state)')")
    }

    func startUpdate() {
        guard updater.available != nil else { return }
        pushUpdateState("busy")
        updater.install { [weak self] msg in
            self?.pushUpdateState("fail")
            let a = NSAlert()
            a.messageText = L("업데이트하지 못했어요", "Update failed")
            a.informativeText = msg + "\n\n" + L("터미널에서 설치 명령을 다시 실행하거나 Releases 에서 받아 주세요.", "Re-run the install command or download it from Releases.")
            a.addButton(withTitle: L("Releases 열기", "Open Releases")); a.addButton(withTitle: L("닫기", "Close"))
            NSApp.activate(ignoringOtherApps: true)
            if a.runModal() == .alertFirstButtonReturn { self?.openReleases() }
        }
    }

    // Finder 에서 앱을 다시 열면 위젯을 보여 줌
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showPanel(); return false
    }

    // MARK: 창 만들기

    func makePanel() {
        let ucc = WKUserContentController()
        ucc.add(self, name: "todo")
        // 페이지 시작 전에: 앱 모드 표시 + 저장된 데이터를 localStorage 로 넣고, 바뀔 때마다 앱으로 보내기
        let initJSON = String(data: (try? JSONEncoder().encode(store.load())) ?? Data("{}".utf8), encoding: .utf8) ?? "{}"
        let boot = """
        window.__APP__ = true;
        document.documentElement.classList.add('app');
        (function () {
          var init = \(initJSON);
          try { localStorage.clear(); for (var k in init) localStorage.setItem(k, init[k]); } catch (e) {}
          var post = function () {
            var o = {};
            for (var i = 0; i < localStorage.length; i++) { var k = localStorage.key(i); o[k] = localStorage.getItem(k); }
            window.webkit.messageHandlers.todo.postMessage({ type: 'store', data: o });
          };
          var P = Storage.prototype, set = P.setItem, rem = P.removeItem, clr = P.clear;
          P.setItem = function (k, v) { set.call(this, k, v); post(); };
          P.removeItem = function (k) { rem.call(this, k); post(); };
          P.clear = function () { clr.call(this); post(); };
        })();
        """
        ucc.addUserScript(WKUserScript(source: boot, injectionTime: .atDocumentStart, forMainFrameOnly: true))

        let cfg = WKWebViewConfiguration()
        cfg.userContentController = ucc
        cfg.websiteDataStore = .nonPersistent()   // 진짜 저장은 data.json

        panel = WidgetPanel(contentRect: NSRect(x: 0, y: 0, width: width, height: 640),
                            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenNone]
        panel.delegate = self

        web = WidgetWebView(frame: panel.contentView!.bounds, configuration: cfg)
        web.autoresizingMask = [.width, .height]
        web.setValue(false, forKey: "drawsBackground")   // 둥근 모서리 바깥은 투명
        web.navigationDelegate = self
        panel.contentView = web

        let res = Bundle.main.resourceURL!
        web.loadFileURL(res.appendingPathComponent("index.html"), allowingReadAccessTo: res)

        applyLevel()
        placeInitially()
        if defaults.object(forKey: "visible") as? Bool ?? true { panel.orderFrontRegardless() }
    }

    func applyLevel() {
        // 기본: 바탕화면 바로 위(다른 창 뒤). 옵션: 항상 위
        panel.level = onTop ? .floating
            : NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)
    }

    func placeInitially() {
        if let s = defaults.string(forKey: "topLeft") {
            let p = NSPointFromString(s)
            if NSScreen.screens.contains(where: { $0.visibleFrame.insetBy(dx: -20, dy: -20).contains(p) }) {
                panel.setFrameTopLeftPoint(p); return
            }
        }
        resetPosition()
    }

    func resetPosition() {
        let v = (NSScreen.main ?? NSScreen.screens[0]).visibleFrame
        panel.setFrameTopLeftPoint(NSPoint(x: v.maxX - width - 24, y: v.maxY - 24))
        saveTopLeft()
    }

    func saveTopLeft() {
        let f = panel.frame
        defaults.set(NSStringFromPoint(NSPoint(x: f.minX, y: f.maxY)), forKey: "topLeft")
    }

    func windowDidMove(_ notification: Notification) { saveTopLeft() }

    func showPanel() {
        panel.orderFrontRegardless(); panel.makeKey()
        defaults.set(true, forKey: "visible")
    }

    // MARK: 페이지 → 앱

    func userContentController(_ ucc: WKUserContentController, didReceive message: WKScriptMessage) {
        guard let m = message.body as? [String: Any], let type = m["type"] as? String else { return }
        switch type {
        case "store":
            if let d = m["data"] as? [String: Any] { store.save(d.compactMapValues { $0 as? String }) }
        case "size":
            guard let h = m["h"] as? Double, h > 50 else { return }
            let top = panel.frame.maxY
            let maxH = (panel.screen ?? NSScreen.main)?.visibleFrame.height ?? 900
            let newH = min(CGFloat(h), maxH)
            if abs(panel.frame.height - newH) >= 1 {
                panel.setFrame(NSRect(x: panel.frame.minX, y: top - newH, width: width, height: newH), display: true)
                panel.invalidateShadow()
            }
        case "drag":
            if let e = lastMouseDown, ProcessInfo.processInfo.systemUptime - e.timestamp < 1,
               NSEvent.pressedMouseButtons & 1 == 1 {
                panel.performDrag(with: e)
            }
        case "update":
            startUpdate()
        case "ready":
            pageReady = true
            pushUpdateState()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { self.panel.invalidateShadow() }
            if selfTest { runSelfTest() }
            if let i = CommandLine.arguments.firstIndex(of: "--snapshot"), i + 1 < CommandLine.arguments.count {
                runSnapshot(CommandLine.arguments[i + 1])
            }
        default: break
        }
    }

    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        // 링크는 기본 브라우저로
        if action.navigationType == .linkActivated, let u = action.request.url {
            NSWorkspace.shared.open(u); decisionHandler(.cancel); return
        }
        decisionHandler(.allow)
    }

    // MARK: 메뉴 막대

    func makeStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        let img = NSImage(systemSymbolName: "checklist", accessibilityDescription: "TodoWidget")
        img?.isTemplate = true
        statusItem.button?.image = img
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        func add(_ title: String, _ sel: Selector?, on: Bool = false, key: String = "") {
            let i = NSMenuItem(title: title, action: sel, keyEquivalent: key)
            i.target = self; i.state = on ? .on : .off
            menu.addItem(i)
        }
        add(panel.isVisible ? L("위젯 숨기기", "Hide Widget") : L("위젯 보이기", "Show Widget"), #selector(toggleVisible))
        add(L("항상 위에 표시", "Keep on Top"), #selector(toggleOnTop), on: onTop)
        add(L("위치 초기화", "Reset Position"), #selector(resetPositionAction))
        menu.addItem(.separator())
        add(L("로그인 시 자동 실행", "Open at Login"), #selector(toggleLogin), on: SMAppService.mainApp.status == .enabled)
        add(L("데이터 폴더 열기", "Show Data Folder"), #selector(openDataFolder))
        if let r = updater.available {
            add(L("업데이트 설치 (v\(r.version))", "Install Update (v\(r.version))"), #selector(startUpdateAction))
        } else if !repoURL.isEmpty {
            add(L("업데이트 확인…", "Check for Updates…"), #selector(checkUpdatesAction))
        }
        menu.addItem(.separator())
        let v = NSMenuItem(title: "TodoWidget \(appVersion)", action: nil, keyEquivalent: ""); v.isEnabled = false
        menu.addItem(v)
        add(L("종료", "Quit"), #selector(quit), key: "q")
    }

    @objc func toggleVisible() {
        if panel.isVisible { panel.orderOut(nil); defaults.set(false, forKey: "visible") } else { showPanel() }
    }
    @objc func toggleOnTop() { onTop.toggle() }
    @objc func resetPositionAction() { resetPosition(); showPanel() }
    @objc func toggleLogin() {
        do {
            if SMAppService.mainApp.status == .enabled { try SMAppService.mainApp.unregister() }
            else { try SMAppService.mainApp.register() }
        } catch {
            let a = NSAlert()
            a.messageText = L("로그인 시 자동 실행을 바꾸지 못했어요", "Couldn't change Open at Login")
            a.informativeText = L("앱을 '응용 프로그램' 폴더로 옮긴 뒤 다시 시도해 주세요.\n", "Move the app to the Applications folder and try again.\n") + error.localizedDescription
            NSApp.activate(ignoringOtherApps: true); a.runModal()
        }
    }
    @objc func openDataFolder() { NSWorkspace.shared.activateFileViewerSelecting([store.url]) }
    @objc func openReleases() { if let u = URL(string: repoURL + "/releases/latest") { NSWorkspace.shared.open(u) } }
    @objc func startUpdateAction() { startUpdate() }
    @objc func checkUpdatesAction() {
        updater.check { [weak self] r in
            guard let self else { return }
            if self.updater.available != nil { self.showPanel(); return }   // 위젯에 [업데이트] 띠가 뜸
            let a = NSAlert()
            a.messageText = r == nil ? L("업데이트를 확인하지 못했어요", "Couldn't check for updates")
                                     : L("최신 버전이에요 (\(appVersion))", "You're up to date (\(appVersion))")
            NSApp.activate(ignoringOtherApps: true); a.runModal()
        }
    }
    @objc func quit() { NSApp.terminate(nil) }

    // MARK: 자체 점검 (--selftest): 빌드 후 실제 앱에서 저장·화면이 동작하는지 확인

    func runSelfTest() {
        let js = """
        const r = {};
        r.appMode = document.documentElement.classList.contains('app');
        r.panelOnly = getComputedStyle(document.querySelector('.panel')).display === 'none';
        r.comboH = Math.round(C.getBoundingClientRect().height);
        r.startEmpty = activeList().length === 0;
        items.push({ id: 'selftest', title: 'selftest', createdOn: today(), dueOn: null, completedAt: null }); save(); render();
        r.rendered = !!document.querySelector('#combo .row[data-id=selftest]');
        await new Promise(res => document.fonts.ready.then(res));
        r.font = document.fonts.check("16px 'Gowun Dodum Adj'");
        r.lang = lang;
        return JSON.stringify(r);
        """
        web.callAsyncJavaScript(js, arguments: [:], in: nil, in: .page) { result in
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                let saved = (try? String(contentsOf: self.store.url, encoding: .utf8)) ?? ""
                print("SELFTEST page=\((try? result.get()) as? String ?? "\(result)")")
                print("SELFTEST saved=\(saved.contains("selftest"))")
                print("SELFTEST window=\(Int(self.panel.frame.width))x\(Int(self.panel.frame.height)) visible=\(self.panel.isVisible)")
                exit(0)
            }
        }
    }

    // --snapshot <png>: 화면 캡처 권한 없이 위젯 모습을 파일로 저장 (문서·릴리스용)
    func runSnapshot(_ path: String) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            self.web.takeSnapshot(with: nil) { img, _ in
                if let img, let tiff = img.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff),
                   let png = rep.representation(using: .png, properties: [:]) {
                    try? png.write(to: URL(fileURLWithPath: path))
                    print("SNAPSHOT \(path)")
                }
                exit(0)
            }
        }
    }
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)   // Dock 아이콘 없이 메뉴 막대에만
let delegate = AppDelegate()
app.delegate = delegate
app.run()

// 자동 업데이트: GitHub 최신 릴리스를 확인 → 새 버전이면 위젯에 [업데이트] 버튼 →
// 누르면 zip 을 받아 지금 앱 자리에 덮어쓰고 다시 실행 (데이터는 그대로)

import AppKit

struct Release: Decodable {
    let tag_name: String
    let assets: [Asset]
    struct Asset: Decodable { let name: String; let browser_download_url: String }
    var version: String { tag_name.hasPrefix("v") ? String(tag_name.dropFirst()) : tag_name }
    var zipURL: URL? { assets.first { $0.name == "TodoWidget.zip" }.flatMap { URL(string: $0.browser_download_url) } }
}

/// "1.0.10" > "1.0.9" 처럼 숫자 단위로 비교
func isNewer(_ a: String, than b: String) -> Bool {
    let x = a.split(separator: ".").map { Int($0) ?? 0 }, y = b.split(separator: ".").map { Int($0) ?? 0 }
    for i in 0..<max(x.count, y.count) {
        let p = i < x.count ? x[i] : 0, q = i < y.count ? y[i] : 0
        if p != q { return p > q }
    }
    return false
}

final class Updater {
    /// 새 버전이 있으면 들어 있음
    private(set) var available: Release?
    var onChange: (() -> Void)?
    private var timer: Timer?
    private(set) var busy = false

    private var apiURL: URL? {
        // https://github.com/<owner>/<repo> → https://api.github.com/repos/<owner>/<repo>/releases/latest
        guard repoURL.hasPrefix("https://github.com/") else { return nil }
        return URL(string: "https://api.github.com/repos/" + repoURL.dropFirst("https://github.com/".count) + "/releases/latest")
    }

    func start() {
        check()
        timer = Timer.scheduledTimer(withTimeInterval: 6 * 3600, repeats: true) { [weak self] _ in self?.check() }
    }

    /// done(최신 릴리스 or nil=확인 실패)
    func check(done: ((Release?) -> Void)? = nil) {
        guard let api = apiURL else { done?(nil); return }
        var req = URLRequest(url: api, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
        req.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        req.setValue("TodoWidget-Updater", forHTTPHeaderField: "User-Agent")
        URLSession.shared.dataTask(with: req) { data, _, _ in
            let r = data.flatMap { try? JSONDecoder().decode(Release.self, from: $0) }
            DispatchQueue.main.async {
                if let r, r.zipURL != nil, isNewer(r.version, than: appVersion) { self.available = r }
                else if r != nil { self.available = nil }
                self.onChange?()
                done?(r)
            }
        }.resume()
    }

    /// 앱이 들어 있는 폴더에 쓸 수 있어야 제자리 교체 가능
    var canInstallInPlace: Bool {
        let app = Bundle.main.bundleURL
        return FileManager.default.isWritableFile(atPath: app.deletingLastPathComponent().path)
            && FileManager.default.isWritableFile(atPath: app.path)
    }

    /// 받아서 교체 → 다시 실행. 실패하면 failed() 호출
    func install(failed: @escaping (String) -> Void) {
        guard !busy, let r = available, let zip = r.zipURL else { return }
        guard canInstallInPlace else {
            failed(L("앱 폴더에 쓸 권한이 없어요", "No permission to write to the app folder")); return
        }
        busy = true
        URLSession.shared.downloadTask(with: zip) { tmp, resp, err in
            let fail = { (m: String) in DispatchQueue.main.async { self.busy = false; failed(m) } }
            guard let tmp, (resp as? HTTPURLResponse)?.statusCode == 200 else {
                fail(err?.localizedDescription ?? L("내려받기 실패", "Download failed")); return
            }
            let fm = FileManager.default
            let work = fm.temporaryDirectory.appendingPathComponent("TodoWidget-update-\(UUID().uuidString)")
            do {
                try fm.createDirectory(at: work, withIntermediateDirectories: true)
                let z = work.appendingPathComponent("u.zip")
                try fm.moveItem(at: tmp, to: z)
                let unzip = Process()
                unzip.executableURL = URL(fileURLWithPath: "/usr/bin/ditto")
                unzip.arguments = ["-x", "-k", z.path, work.path]
                try unzip.run(); unzip.waitUntilExit()
                let newApp = work.appendingPathComponent("TodoWidget.app")
                guard unzip.terminationStatus == 0, fm.fileExists(atPath: newApp.appendingPathComponent("Contents/MacOS/TodoWidget").path)
                else { fail(L("받은 파일이 올바르지 않아요", "Downloaded file is invalid")); return }

                // 이 앱이 종료되길 기다렸다가 교체하고 다시 실행 (별도 셸 프로세스)
                let dest = Bundle.main.bundleURL.path
                let script = """
                while kill -0 "$1" 2>/dev/null; do sleep 0.2; done
                # 새 앱을 옆에 먼저 복사한 뒤 바꿔치기 (복사가 실패하면 기존 앱은 그대로)
                rm -rf "$2.new" && /usr/bin/ditto "$3" "$2.new" && rm -rf "$2" && mv "$2.new" "$2"
                /usr/bin/xattr -dr com.apple.quarantine "$2" 2>/dev/null
                /usr/bin/open "$2"
                rm -rf "$4"
                """
                let sh = Process()
                sh.executableURL = URL(fileURLWithPath: "/bin/sh")
                sh.arguments = ["-c", script, "sh", String(ProcessInfo.processInfo.processIdentifier), dest, newApp.path, work.path]
                try sh.run()
                DispatchQueue.main.async { NSApp.terminate(nil) }
            } catch {
                fail(error.localizedDescription)
            }
        }.resume()
    }
}

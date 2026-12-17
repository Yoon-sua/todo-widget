import Foundation

/// 앱과 위젯 확장이 같은 JSON 파일을 읽고 쓴다.
/// 두 프로세스가 동시에 접근할 수 있어서 NSFileCoordinator 로 읽기/쓰기를 감싼다.
public final class TodoStore: @unchecked Sendable {
    public let fileURL: URL

    public init(fileURL: URL) {
        self.fileURL = fileURL
    }

    /// App Group 공유 컨테이너 안의 기본 저장 위치.
    /// App Group 을 못 찾으면(서명 안 된 개발 빌드 등) Application Support 로 대체한다.
    public static func shared(appGroup: String) -> TodoStore {
        let base = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup)
            ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
                .appendingPathComponent("TodoWidget", isDirectory: true)
        return TodoStore(fileURL: base.appendingPathComponent("todos.json"))
    }

    private static let encoder: JSONEncoder = {
        let e = JSONEncoder()
        e.outputFormatting = [.prettyPrinted, .sortedKeys]
        e.dateEncodingStrategy = .iso8601
        return e
    }()

    private static let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }()

    public func load() throws -> TodoDocument {
        var result: Result<TodoDocument, Error> = .success(TodoDocument())
        var coordError: NSError?
        NSFileCoordinator().coordinate(readingItemAt: fileURL, options: [], error: &coordError) { url in
            guard FileManager.default.fileExists(atPath: url.path) else { return }
            result = Result { try Self.decoder.decode(TodoDocument.self, from: Data(contentsOf: url)) }
        }
        if let coordError { throw coordError }
        return try result.get()
    }

    public func save(_ doc: TodoDocument) throws {
        try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        let data = try Self.encoder.encode(doc)
        var writeError: Error?
        var coordError: NSError?
        NSFileCoordinator().coordinate(writingItemAt: fileURL, options: .forReplacing, error: &coordError) { url in
            do { try data.write(to: url, options: .atomic) } catch { writeError = error }
        }
        if let coordError { throw coordError }
        if let writeError { throw writeError }
    }

    /// 읽고 → 수정하고 → 저장을 한 번에. 앱·위젯 양쪽에서 이걸로만 바꾼다.
    @discardableResult
    public func mutate<T>(_ body: (inout TodoDocument) -> T) throws -> T {
        var doc = try load()
        let r = body(&doc)
        try save(doc)
        return r
    }
}

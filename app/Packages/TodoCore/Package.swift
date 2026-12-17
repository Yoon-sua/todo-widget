// swift-tools-version:5.9
import PackageDescription

// 앱·위젯이 함께 쓰는 순수 로직(모델·정렬·완료 기록·저장).
// UI 의존성이 없어서 Xcode 없이 `swift run TodoCoreChecks` 로 검증할 수 있다.
let package = Package(
    name: "TodoCore",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "TodoCore", targets: ["TodoCore"]),
    ],
    targets: [
        .target(name: "TodoCore"),
        .executableTarget(name: "TodoCoreChecks", dependencies: ["TodoCore"]),
    ]
)

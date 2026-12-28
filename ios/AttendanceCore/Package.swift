// swift-tools-version:5.9
import PackageDescription

// The app's rules with no UI or Firebase in them, so they can be tested anywhere Swift runs.
let package = Package(
    name: "AttendanceCore",
    platforms: [.iOS(.v17), .macOS(.v13)],
    products: [.library(name: "AttendanceCore", targets: ["AttendanceCore"])],
    targets: [
        .target(name: "AttendanceCore"),
        .testTarget(name: "AttendanceCoreTests", dependencies: ["AttendanceCore"]),
    ]
)

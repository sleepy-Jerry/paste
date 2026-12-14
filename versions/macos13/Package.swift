// swift-tools-version: 6.0
import PackageDescription
let package = Package(name: "PasteHistory", platforms: [.macOS(.v13)], products: [.executable(name: "PasteHistory", targets: ["PasteHistory"])], targets: [.executableTarget(name: "PasteHistory")], swiftLanguageModes: [.v5])

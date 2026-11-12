import Foundation

enum AppVersion {
    static var label: String {
        guard let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String else {
            return "开发版"
        }
        return "v\(version)"
    }
    static var detail: String {
        guard let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String else { return label }
        return "\(label) (\(build))"
    }
}

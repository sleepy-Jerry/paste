import Foundation
import CryptoKit

struct Clip: Codable, Identifiable, Equatable {
    var id = UUID()
    var date = Date()
    var kind: String
    var text: String
    var image: Data?
    var source: String
    var pinned = false
    var fileURL: URL? = nil
    var fingerprint: String {
        SHA256.hash(data: image ?? Data(text.utf8)).map { String(format: "%02x", $0) }.joined()
    }
}

struct History: Codable {
    static let maximumCount = 100
    var clips: [Clip] = []
    mutating func insert(_ clip: Clip) {
        var next = clip
        if let old = clips.first(where: { $0.kind == clip.kind && $0.fingerprint == clip.fingerprint }) {
            next.id = old.id
            next.pinned = old.pinned
            clips.removeAll { $0.id == old.id }
        }
        clips.insert(next, at: 0)
        enforceLimits()
    }
    mutating func enforceLimits() {
        var count = 0
        clips = clips.filter { clip in
            if clip.pinned { return true }
            count += 1
            return count <= Self.maximumCount
        }
    }
    func filtered(query: String, pinned: Bool, kind: String) -> [Clip] {
        clips.filter {
            (!pinned || $0.pinned) && (kind == "全部" || $0.kind == kind) &&
            (query.isEmpty || ($0.text + " " + $0.source).localizedCaseInsensitiveContains(query))
        }
    }
}

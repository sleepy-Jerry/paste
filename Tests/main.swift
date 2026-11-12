import Foundation
import AppKit

var history = History()
let original = Clip(kind: "文本", text: "hello", source: "Test", pinned: true)
history.insert(original)
history.insert(Clip(kind: "文本", text: "world", source: "Test"))
history.insert(Clip(kind: "文本", text: "hello", source: "Other"))
precondition(history.clips.count == 2)
precondition(history.clips.first?.id == original.id)
precondition(history.clips.first?.pinned == true)
print("PASS: duplicate promotion preserves identity and pin")
for i in 0..<310 { history.insert(Clip(kind: "文本", text: String(i), source: "Test")) }
precondition(history.clips.count == 101)
precondition(history.clips.contains { $0.id == original.id })
precondition(!history.clips.contains { $0.text == "0" })
print("PASS: retention limits and pinned preservation")
var pinnedHistory = History(clips: (0..<120).map { Clip(kind: "文本", text: String($0), source: "Test", pinned: true) })
pinnedHistory.enforceLimits()
precondition(pinnedHistory.clips.count == 120)
pinnedHistory.insert(Clip(kind: "文本", text: "newest", source: "Test"))
precondition(pinnedHistory.clips.count == 121 && pinnedHistory.clips.first?.text == "newest")
for i in 0..<150 { pinnedHistory.insert(Clip(kind: "文本", text: "ordinary-\(i)", source: "Test")) }
precondition(pinnedHistory.clips.filter { !$0.pinned }.count == 100)
precondition(pinnedHistory.clips.filter { $0.pinned }.count == 120)
pinnedHistory.clips[pinnedHistory.clips.count - 1].pinned = false
pinnedHistory.enforceLimits()
precondition(pinnedHistory.clips.filter { !$0.pinned }.count == 100)
precondition(pinnedHistory.clips.filter { $0.pinned }.count == 119)
print("PASS: pinned items excluded from 100-item limit; unpin reapplies retention")
history.insert(Clip(kind: "链接", text: "https://apple.com", source: "Safari", pinned: true))
precondition(history.filtered(query: "SAFARI", pinned: true, kind: "链接").count == 1)
precondition(history.filtered(query: "apple", pinned: true, kind: "文本").isEmpty)
print("PASS: search and combined filters")
let restored = try JSONDecoder().decode(History.self, from: JSONEncoder().encode(history))
precondition(restored.clips == history.clips)
print("PASS: persistence round trip")
var images = History()
images.insert(Clip(kind: "图片", text: "one", image: Data([1, 2, 3]), source: "Test"))
images.insert(Clip(kind: "图片", text: "two", image: Data([1, 2, 3]), source: "Test"))
precondition(images.clips.count == 1)
print("PASS: image deduplication")

let board = NSPasteboard.withUniqueName()
defer { board.releaseGlobally() }
let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 2, pixelsHigh: 2, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .calibratedRGB, bitmapFormat: .alphaNonpremultiplied, bytesPerRow: 8, bitsPerPixel: 32)!
var pixel = [255, 0, 0, 128]
for x in 0..<2 { for y in 0..<2 { bitmap.setPixel(&pixel, atX: x, y: y) } }
let png = bitmap.representation(using: .png, properties: [:])!
precondition(ClipboardWriter.write(Clip(kind: "图片", text: "test", image: png, source: "Tests"), to: board))
precondition(board.pasteboardItems?.count == 1)
for type in [NSPasteboard.PasteboardType.png, .tiff] {
    let decoded = NSBitmapImageRep(data: board.data(forType: type)!)!
    precondition(decoded.pixelsWide == 2 && decoded.pixelsHigh == 2)
    precondition(abs(decoded.colorAt(x: 0, y: 0)!.alphaComponent - 0.5) < 0.02)
}
precondition(board.canReadObject(forClasses: [NSImage.self], options: nil))
print("PASS: PNG and TIFF image clipboard round trip preserves dimensions and alpha")
precondition(!ClipboardWriter.write(Clip(kind: "图片", text: "bad", image: Data([0, 1]), source: "Tests"), to: board))
precondition(board.data(forType: .png) != nil)
precondition(ClipboardWriter.write(Clip(kind: "文本", text: "plain", source: "Tests"), to: board))
precondition(board.string(forType: .string) == "plain" && board.data(forType: .png) == nil)
print("PASS: invalid image preserves clipboard; text replaces old image")

let fixtureDir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
try FileManager.default.createDirectory(at: fixtureDir, withIntermediateDirectories: true)
defer { try? FileManager.default.removeItem(at: fixtureDir) }
let fixture = fixtureDir.appendingPathComponent("image.png")
try png.write(to: fixture)
let finderItem = NSPasteboardItem()
finderItem.setString(fixture.absoluteString, forType: .fileURL)
finderItem.setData(Data([0, 1, 2]), forType: .tiff)
board.clearContents()
precondition(board.writeObjects([finderItem]))
let captured = ClipboardReader.imageClip(from: board, source: "Finder")!
precondition(captured.text == "图片 · 2 × 2" && captured.fileURL == fixture)
precondition(ClipboardWriter.write(captured, to: board))
precondition(board.string(forType: .fileURL) == fixture.absoluteString)
precondition(board.data(forType: .png) != nil && board.data(forType: .tiff) != nil)
try Data([0, 1, 2]).write(to: fixture)
precondition(ClipboardWriter.write(captured, to: board))
precondition(board.string(forType: .fileURL) == nil && board.data(forType: .png) != nil)
print("PASS: Finder captures real image instead of icon; changed file falls back to saved image")

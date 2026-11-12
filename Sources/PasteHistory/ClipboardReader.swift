import AppKit

enum ClipboardReader {
    static func imageClip(from board: NSPasteboard, source: String) -> Clip? {
        let files = board.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL] ?? []
        var file: URL?
        let data: Data
        if !files.isEmpty {
            // Finder publishes a file icon as TIFF too. Never capture that icon.
            guard files.count == 1, let url = files.first,
                  let values = try? url.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey]),
                  values.isRegularFile == true, (values.fileSize ?? Int.max) <= 10 * 1024 * 1024,
                  let contents = try? Data(contentsOf: url, options: .mappedIfSafe) else { return nil }
            file = url
            data = contents
        } else {
            guard let contents = board.data(forType: .png) ?? board.data(forType: .tiff), contents.count <= 10 * 1024 * 1024 else { return nil }
            data = contents
        }
        guard let bitmap = NSBitmapImageRep(data: data),
              let png = bitmap.representation(using: .png, properties: [:]), png.count <= 10 * 1024 * 1024 else { return nil }
        return Clip(kind: "图片", text: "图片 · \(bitmap.pixelsWide) × \(bitmap.pixelsHigh)", image: png, source: source, fileURL: file)
    }
}

import AppKit

enum ClipboardWriter {
    @discardableResult
    static func write(_ clip: Clip, to board: NSPasteboard) -> Bool {
        let item = NSPasteboardItem()
        if let data = clip.image {
            guard let bitmap = NSBitmapImageRep(data: data),
                  let tiff = bitmap.tiffRepresentation,
                  let png = bitmap.representation(using: .png, properties: [:]) else { return false }
            // Both representations belong to one clipboard item. Native editors
            // commonly request TIFF; browsers commonly request PNG.
            guard item.setData(png, forType: .png), item.setData(tiff, forType: .tiff) else { return false }
            // Offer the original file only while it still matches the saved snapshot.
            if let url = clip.fileURL, url.isFileURL,
               let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize, size <= 10 * 1024 * 1024,
               let original = try? Data(contentsOf: url),
               let originalBitmap = NSBitmapImageRep(data: original),
               originalBitmap.representation(using: .png, properties: [:]) == png {
                item.setString(url.absoluteString, forType: .fileURL)
            }
        } else {
            guard item.setString(clip.text, forType: .string) else { return false }
        }
        board.clearContents()
        return board.writeObjects([item])
    }
}

import AppKit
import SwiftUI
import Carbon
import ApplicationServices

@main struct PasteHistoryApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var delegate
    var body: some Scene { Settings { EmptyView() } }
}

final class HistoryPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

@MainActor final class AppDelegate: NSObject, NSApplicationDelegate {
    let store = Store()
    var panel: HistoryPanel!
    var status: NSStatusItem!
    var previousApp: NSRunningApplication?
    var hotKey: EventHotKeyRef?
    var eventHandler: EventHandlerRef?
    var keyMonitor: Any?
    var activationObserver: NSObjectProtocol?
    var pasteTask: Task<Void, Never>?
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        activationObserver = NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { [weak self] notification in
            guard let active = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else { return }
            Task { @MainActor in
                guard active.bundleIdentifier != Bundle.main.bundleIdentifier,
                      active.bundleIdentifier != "com.apple.systempreferences" else { return }
                self?.previousApp = active
            }
        }
        panel = HistoryPanel(contentRect: NSRect(x: 0, y: 0, width: 1100, height: 370), styleMask: [.borderless], backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.title = "Paste History"
        panel.titlebarAppearsTransparent = true
        panel.isReleasedWhenClosed = false
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.minSize = NSSize(width: 720, height: 320)
        panel.contentView = NSHostingView(rootView: HistoryView(store: store, paste: { [weak self] in self?.paste($0) }))
        status = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        status.button?.image = NSImage(systemSymbolName: "clipboard", accessibilityDescription: "Paste History")
        status.button?.target = self
        status.button?.action = #selector(toggle)
        let context = Unmanaged.passUnretained(self).toOpaque()
        var event = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, _, context in
            guard let context else { return OSStatus(eventNotHandledErr) }
            let app = Unmanaged<AppDelegate>.fromOpaque(context).takeUnretainedValue()
            Task { @MainActor in app.show() }
            return noErr
        }, 1, &event, context, &eventHandler)
        let result = RegisterEventHotKey(UInt32(kVK_ANSI_V), UInt32(cmdKey | shiftKey), EventHotKeyID(signature: 0x50535448, id: 1), GetApplicationEventTarget(), 0, &hotKey)
        if result != noErr { store.message = "⌘⇧V 已被其他应用占用，请通过菜单栏打开历史。" }
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            if event.keyCode == 53, event.window === self?.panel, self?.panel.attachedSheet == nil { self?.panel.orderOut(nil); return nil }
            return event
        }
        show()
    }
    @objc func toggle() { panel.isVisible && panel.isKeyWindow && NSApp.isActive ? panel.orderOut(nil) : show() }
    func show() {
        pasteTask?.cancel()
        store.refreshAccessibility()
        if let active = NSWorkspace.shared.frontmostApplication, active.bundleIdentifier != Bundle.main.bundleIdentifier,
           active.bundleIdentifier != "com.apple.systempreferences" {
            previousApp = active
        }
        let screen = NSScreen.screens.first { NSMouseInRect(NSEvent.mouseLocation, $0.frame, false) } ?? NSScreen.main
        if let frame = screen?.visibleFrame {
            let width = min(1440, frame.width - 32)
            panel.setFrame(NSRect(x: frame.midX - width / 2, y: frame.minY + 12, width: width, height: min(370, frame.height - 40)), display: true)
        }
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
        NotificationCenter.default.post(name: .init("HistoryOpened"), object: nil)
    }
    func paste(_ clip: Clip) {
        pasteTask?.cancel()
        guard store.copy(clip) else { return }
        store.refreshAccessibility()
        guard store.accessibilityEnabled else {
            store.message = "已复制，可手动按 ⌘V。开启辅助功能权限后支持直接粘贴。"
            return
        }
        guard let target = previousApp, !target.isTerminated else {
            store.message = "已复制。切换到目标应用后按 ⌘V 粘贴。"
            return
        }
        guard CGPreflightPostEventAccess() else {
            store.message = "系统尚未允许发送粘贴按键。请重新添加当前应用的辅助功能权限并重启应用；内容已复制。"
            return
        }
        panel.orderOut(nil)
        target.activate(options: [])
        pasteTask = Task { @MainActor [weak self] in
            // Wait for both the target application and shortcut modifier release.
            var ready = false
            for _ in 0..<30 {
                do { try await Task.sleep(for: .milliseconds(50)) } catch { return }
                let modifiers = CGEventSource.flagsState(.combinedSessionState)
                let held = modifiers.intersection([.maskCommand, .maskShift, .maskControl, .maskAlternate])
                if NSWorkspace.shared.frontmostApplication?.processIdentifier == target.processIdentifier && held.isEmpty {
                    ready = true
                    break
                }
            }
            guard let self, !Task.isCancelled else { return }
            guard ready else {
                self.store.message = "未能切换到目标应用，内容已复制。请点击目标输入框后按 ⌘V。"
                self.show()
                return
            }
            let source = CGEventSource(stateID: .combinedSessionState)
            let down = CGEvent(keyboardEventSource: source, virtualKey: 9, keyDown: true)
            let up = CGEvent(keyboardEventSource: source, virtualKey: 9, keyDown: false)
            guard let down, let up else {
                self.store.message = "无法发送粘贴按键，内容已复制，请手动按 ⌘V。"
                self.show()
                return
            }
            down.flags = .maskCommand
            up.flags = .maskCommand
            down.post(tap: .cghidEventTap)
            up.post(tap: .cghidEventTap)
        }
    }
}

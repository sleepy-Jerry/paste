import SwiftUI
import AppKit

struct GlassBackground: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .hudWindow
        view.blendingMode = .behindWindow
        view.state = .active
        return view
    }
    func updateNSView(_ view: NSVisualEffectView, context: Context) {}
}

struct HistoryView: View {
    @ObservedObject var store: Store
    let paste: (Clip) -> Void
    @State private var query = ""
    @State private var category = "全部"
    @State private var selected: UUID?
    @State private var confirmingClear = false
    @State private var keyboardMonitor: Any?
    @FocusState private var searching: Bool
    private let accent = Color(red: 0.20, green: 0.55, blue: 0.98)
    private var clips: [Clip] {
        store.history.filtered(query: query, pinned: category == "收藏", kind: ["全部", "收藏"].contains(category) ? "全部" : category)
    }
    var body: some View {
        VStack(spacing: 0) {
            toolbar
            if !store.accessibilityEnabled {
                HStack(spacing: 8) {
                    Image(systemName: "lock.shield").foregroundStyle(.orange)
                    Text("开启辅助功能以直接粘贴；未开启仍可复制历史内容。")
                    Button("打开设置") { store.openAccessibilitySettings() }.buttonStyle(.link)
                    Button("重新检测") { store.recheckAccessibility() }.buttonStyle(.link)
                    Spacer()
                }.font(.system(size: 11)).padding(.horizontal, 20).padding(.bottom, 6)
            }
            if clips.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "doc.on.clipboard").font(.system(size: 30, weight: .light)).foregroundStyle(.secondary)
                    Text(query.isEmpty ? "从一次复制开始" : "没有找到匹配的内容").font(.headline)
                    Text("复制文本、链接或图片，按 ⌘⇧V 随时找回。")
                        .font(.caption).foregroundStyle(.secondary)
                }.frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollViewReader { proxy in
                    ScrollView(.horizontal) {
                        LazyHStack(spacing: 15) {
                            ForEach(Array(clips.enumerated()), id: \.element.id) { index, clip in
                                card(clip, index: index).id(clip.id)
                            }
                        }.padding(.horizontal, 20).padding(.vertical, 5)
                    }.scrollIndicators(.hidden)
                    .onChange(of: selected) { _, id in
                        if let id { withAnimation(.easeOut(duration: 0.15)) { proxy.scrollTo(id, anchor: .center) } }
                    }
                }
            }
            HStack {
                Circle().fill(store.paused ? Color.orange : Color.green).frame(width: 5, height: 5)
                Text(store.message.isEmpty ? "历史 \(store.history.clips.filter { !$0.pinned }.count)/100 · 收藏 \(store.history.clips.filter { $0.pinned }.count) · \(store.paused ? "已暂停" : "本机存储")" : store.message)
                    .lineLimit(1).help(store.message)
                Spacer(minLength: 12)
                Text(AppVersion.label).help("Paste History \(AppVersion.detail)")
                Text("← → 选择   ↵ 粘贴   ⌘1–9 快选   esc 收起")
            }.font(.system(size: 10)).foregroundStyle(.secondary).padding(.horizontal, 20).padding(.vertical, 9)
        }
        .background(GlassBackground())
        .clipShape(RoundedRectangle(cornerRadius: 22))
        .overlay(RoundedRectangle(cornerRadius: 22).stroke(.white.opacity(0.3), lineWidth: 1))
        .tint(accent).background(shortcuts)
        .onAppear { selected = clips.first?.id; searching = true; store.refreshAccessibility(); installKeyboardMonitor() }
        .onDisappear { if let keyboardMonitor { NSEvent.removeMonitor(keyboardMonitor) }; keyboardMonitor = nil }
        .onReceive(NotificationCenter.default.publisher(for: .init("HistoryOpened"))) { _ in
            searching = true; selected = clips.first?.id; store.refreshAccessibility()
        }
        .onChange(of: clips.map(\.id)) { _, ids in if !ids.contains(selected ?? UUID()) { selected = ids.first } }
        .onSubmit { activateSelected() }
        .alert("清空未收藏的历史？", isPresented: $confirmingClear) {
            Button("取消", role: .cancel) {}
            Button("清空", role: .destructive) { store.clear() }
        } message: { Text("此操作无法撤销，收藏内容会保留。") }
    }
    private var toolbar: some View {
        HStack(spacing: 14) {
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                TextField("搜索历史", text: $query).textFieldStyle(.plain).focused($searching)
            }.font(.system(size: 12)).padding(.horizontal, 10).padding(.vertical, 7)
                .frame(width: 170).background(.primary.opacity(0.045), in: Capsule())
            Spacer(minLength: 0)
            categoryButton("全部", title: "剪贴板", color: nil)
            categoryButton("收藏", title: "我的收藏", color: .pink)
            categoryButton("链接", title: "链接", color: .blue)
            categoryButton("文本", title: "文本", color: .yellow)
            categoryButton("图片", title: "图片", color: .green)
            Spacer(minLength: 0)
            Menu {
                Text("Paste History \(AppVersion.detail)")
                Divider()
                Toggle("暂停记录", isOn: $store.paused)
                Button("打开辅助功能设置…") { store.openAccessibilitySettings() }
                Button("重新检测权限") { store.recheckAccessibility() }
                Button("在 Finder 中显示当前应用") { store.revealCurrentApplication() }
                Divider()
                Button("清空历史（保留收藏）…", role: .destructive) { confirmingClear = true }
                Button("退出 Paste History") { NSApp.terminate(nil) }
            } label: { Image(systemName: "ellipsis").font(.system(size: 16, weight: .semibold)) }
                .menuStyle(.borderlessButton).frame(width: 24)
        }.padding(.horizontal, 20).padding(.vertical, 12)
    }
    private func categoryButton(_ key: String, title: String, color: Color?) -> some View {
        Button { category = key } label: {
            HStack(spacing: 5) {
                if let color { Circle().fill(color).frame(width: 8, height: 8) }
                else { Image(systemName: "clock.arrow.circlepath") }
                Text(title).fixedSize()
            }.font(.system(size: 12, weight: category == key ? .semibold : .medium))
                .padding(.horizontal, 10).padding(.vertical, 6)
                .background(category == key ? Color.primary.opacity(0.09) : .clear, in: Capsule())
        }.buttonStyle(.plain)
    }
    private func card(_ clip: Clip, index: Int) -> some View {
        let color: Color = clip.kind == "图片" ? Color(red: 0.94, green: 0.31, blue: 0.34) : clip.kind == "链接" ? accent : Color(red: 0.88, green: 0.68, blue: 0.12)
        return VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text(clip.kind).font(.system(size: 13, weight: .semibold))
                    Text(clip.date, style: .relative).font(.system(size: 10)).opacity(0.8)
                }
                Spacer()
                Button { store.pin(clip) } label: {
                    Image(systemName: clip.pinned ? "pin.fill" : clip.kind == "图片" ? "photo.on.rectangle" : clip.kind == "链接" ? "link" : "text.alignleft")
                        .font(.system(size: 20)).frame(width: 28, height: 28)
                }.buttonStyle(.plain).help("收藏 / 取消收藏")
            }.foregroundStyle(.white).padding(.horizontal, 12).frame(height: 48).background(color)
            Group {
                if let data = clip.image, let image = NSImage(data: data) {
                    Image(nsImage: image).resizable().scaledToFit().frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if clip.kind == "链接" {
                    VStack(alignment: .leading, spacing: 12) {
                        Image(systemName: "globe").font(.system(size: 30, weight: .light)).foregroundStyle(color)
                        Text(URL(string: clip.text)?.host ?? "链接").font(.system(size: 15, weight: .semibold)).lineLimit(2)
                        Text(clip.text).font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(4)
                        Spacer(minLength: 0)
                    }.padding(12).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                } else {
                    Text(clip.text).font(.system(size: 12)).lineSpacing(3).lineLimit(9)
                        .padding(12).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                }
            }.frame(height: 166).clipped()
            HStack(spacing: 6) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(clip.source).font(.system(size: 10, weight: .medium)).lineLimit(1)
                    Text(clip.kind == "图片" ? clip.text : "\(clip.text.count) 字符").font(.system(size: 9)).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer()
                if index < 9 { Text("⌘\(index + 1)").font(.system(size: 10)).foregroundStyle(.tertiary) }
                Button { store.copy(clip) } label: { Image(systemName: "doc.on.doc").font(.system(size: 12)) }.buttonStyle(.plain).help("复制")
            }.padding(.horizontal, 11).frame(height: 37)
        }.frame(width: 210, height: 251)
            .background(Color(nsColor: .controlBackgroundColor))
            .clipShape(RoundedRectangle(cornerRadius: 13))
            .overlay(RoundedRectangle(cornerRadius: 13).stroke(selected == clip.id ? accent : Color.primary.opacity(0.04), lineWidth: selected == clip.id ? 3 : 1))
            .shadow(color: .black.opacity(0.04), radius: 4, y: 2)
            .onTapGesture(count: 2) { paste(clip) }
            .onTapGesture { selected = clip.id; searching = false }
            .contextMenu {
                Button("粘贴") { paste(clip) }
                Button("复制") { store.copy(clip) }
                Button(clip.pinned ? "取消收藏" : "收藏") { store.pin(clip) }
                Divider()
                Button("删除", role: .destructive) { store.delete(clip) }
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel("\(clip.kind)，\(clip.source)，\(clip.text.prefix(100))")
            .accessibilityValue(selected == clip.id ? "已选中" : "未选中")
    }
    private var shortcuts: some View {
        Group { ForEach(1...9, id: \.self) { number in
            Button("") { if clips.count >= number { paste(clips[number - 1]) } }
                .keyboardShortcut(KeyEquivalent(Character(String(number))), modifiers: .command)
        } }.frame(width: 0, height: 0).opacity(0)
    }
    private func activateSelected() { if let clip = clips.first(where: { $0.id == selected }) ?? clips.first { paste(clip) } }
    private func installKeyboardMonitor() {
        guard keyboardMonitor == nil else { return }
        keyboardMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            guard let panel = event.window as? HistoryPanel, panel.isKeyWindow,
                  panel.attachedSheet == nil, !confirmingClear,
                  event.modifierFlags.intersection([.command, .control, .option, .shift]).isEmpty else { return event }
            if let editor = panel.firstResponder as? NSTextView, editor.hasMarkedText() { return event }
            switch event.keyCode {
            case 123, 124:
                guard !searching || query.isEmpty else { return event }
                searching = false
                move(event.keyCode == 123 ? -1 : 1)
                return nil
            case 125: searching = false; return nil
            case 36, 76: activateSelected(); return nil
            default: return event
            }
        }
    }
    private func move(_ delta: Int) {
        guard !clips.isEmpty else { return }
        let index = clips.firstIndex(where: { $0.id == selected }) ?? 0
        selected = clips[min(max(0, index + delta), clips.count - 1)].id
    }
}

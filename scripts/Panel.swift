import SwiftUI

// Starts a window drag from any mouse press inside the handle, even while another app is active.
private struct DragArea: NSViewRepresentable {
    final class Area: NSView {
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
        override func mouseDown(with event: NSEvent) { window?.performDrag(with: event) }
        override func resetCursorRects() { addCursorRect(bounds, cursor: .openHand) }
    }

    func makeNSView(context: Context) -> Area { Area() }
    func updateNSView(_ view: Area, context: Context) {}
}

struct DragHandle: View {
    @State private var hovered = false

    var body: some View {
        Capsule().fill(Color.primary.opacity(hovered ? 0.45 : 0.22))
            .frame(width: 40, height: 5)
            .frame(width: 140, height: 17)
            .overlay(DragArea())
            .onHover { hovered = $0 }
            .help("Drag to move")
            .accessibilityHidden(true)
    }
}

final class RequestPanel: NSPanel, NSWindowDelegate {
    private var response = Response.cancelled
    private let switcher = Switcher()
    private var viewer: ImageViewer?
    private var dismissing = false

    func choosePath(_ field: Field, selection: @escaping (String) -> Void) {
        guard attachedSheet == nil else { return }
        let picker = NSOpenPanel()
        picker.canChooseDirectories = field.type == .folder
        picker.canChooseFiles = field.type == .file
        picker.allowsMultipleSelection = false
        picker.message = field.label
        picker.beginSheetModal(for: self) { result in
            if result == .OK, let url = picker.url { selection(url.path) }
        }
    }

    func enlarge(_ path: String) {
        closeViewer()
        guard attachedSheet == nil, let screen = screen ?? NSScreen.main,
              let image = loadImage(path) else { return NSSound.beep() }
        let viewer = ImageViewer(image: image, screen: screen) { [weak self] in self?.closeViewer() }
        self.viewer = viewer
        addChildWindow(viewer, ordered: .above)
    }

    @discardableResult private func closeViewer() -> Bool {
        guard let viewer else { return false }
        self.viewer = nil
        removeChildWindow(viewer)
        viewer.orderOut(nil)
        return true
    }

    // The viewer covers the form, so a key only closes it. Holding that key must not answer the form.
    private func dismissesViewer(_ event: NSEvent) -> Bool {
        guard event.type == .keyDown else { return false }
        if event.isARepeat { return viewer != nil || dismissing }
        dismissing = closeViewer()
        return dismissing
    }

    override var canBecomeKey: Bool { true }
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        dismissesViewer(event) || super.performKeyEquivalent(with: event)
    }

    override func cancelOperation(_ sender: Any?) {
        if let picker = attachedSheet as? NSOpenPanel { picker.cancel(sender) }
        else { finish(.cancelled) }
    }

    override func sendEvent(_ event: NSEvent) {
        if dismissesViewer(event) { return }
        // NSTextView normally inserts a tab. Keep the form's tab order in multiline editors.
        if event.type == .keyDown, event.keyCode == 48, attachedSheet == nil,
           let editor = firstResponder as? NSTextView, !editor.isFieldEditor, !editor.hasMarkedText(),
           event.modifierFlags.intersection([.command, .option, .control]).isEmpty {
            if event.modifierFlags.contains(.shift) { selectPreviousKeyView(nil) }
            else { selectNextKeyView(nil) }
            return
        }
        super.sendEvent(event)
    }

    func windowWillClose(_ notification: Notification) { finish(.cancelled) }

    private func finish(_ result: Response) {
        guard NSApp.modalWindow === self, attachedSheet == nil else { return }
        closeViewer()
        response = result
        NSApp.stopModal()
    }

    init(request: Request, answers: [String: Answer], thumbnails: [String: NSImage],
         screen: NSScreen) {
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                   backing: .buffered, defer: false)
        delegate = self
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        isMovableByWindowBackground = true
        setAccessibilityLabel("User UI Request")
        isReleasedWhenClosed = false
        isFloatingPanel = true
        hidesOnDeactivate = false
        level = .floating
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .canJoinAllApplications]
        let area = screen.visibleFrame
        let width = min(area.width - 32, 540)
        let limit = area.height - 100
        let view = FormView(request: request, thumbnails: thumbnails,
                            thread: request.threadLink, switcher: switcher, answers: answers,
                            choosePath: { [weak self] field, selection in
                                self?.choosePath(field, selection: selection)
                            },
                            enlarge: { [weak self] path in self?.enlarge(path) }) {
            [weak self] result in self?.finish(result)
        }
        let host = NSHostingView(rootView: view.frame(width: width))
        let height = min(limit, host.fittingSize.height)
        host.sizingOptions = []
        contentView = host
        setContentSize(NSSize(width: width, height: height))
        setFrameOrigin(NSPoint(x: area.midX - frame.width / 2, y: area.midY - frame.height / 2))
    }

    func ask() -> Response {
        switcher.start(for: self)
        makeKeyAndOrderFront(nil)
        NSApp.runModal(for: self)
        orderOut(nil)
        return response
    }
}

// A command-line app has no main menu by default. Supply the standard editing shortcuts.
func installEditMenu() {
    let menu = NSMenu()
    let edit = NSMenu(title: "Edit")
    menu.addItem(withTitle: "Edit", action: nil, keyEquivalent: "").submenu = edit
    for (name, action, key) in [
        ("Cut", #selector(NSText.cut(_:)), "x"),
        ("Copy", #selector(NSText.copy(_:)), "c"),
        ("Paste", #selector(NSText.paste(_:)), "v"),
        ("Select All", #selector(NSText.selectAll(_:)), "a")
    ] {
        edit.addItem(withTitle: name, action: action, keyEquivalent: key)
    }
    NSApp.mainMenu = menu
}

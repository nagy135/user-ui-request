import SwiftUI
import ImageIO

func loadThumbnails(_ request: Request) throws -> [String: NSImage] {
    var result = [String: NSImage]()
    for path in request.fields.flatMap({ $0.images ?? [] }) where result[path] == nil {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 640
        ]
        guard path.hasPrefix("/"),
              let source = CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
        else { throw InvalidRequest("Cannot preview local image at \(path)") }
        result[path] = NSImage(cgImage: image, size: .zero)
    }
    return result
}

final class RequestPanel: NSPanel, NSWindowDelegate {
    private var response = Response.cancelled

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

    override var canBecomeKey: Bool { true }
    override func cancelOperation(_ sender: Any?) {
        if let picker = attachedSheet as? NSOpenPanel { picker.cancel(sender) }
        else { finish(.cancelled) }
    }

    override func sendEvent(_ event: NSEvent) {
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
                            thread: request.threadLink, answers: answers,
                            choosePath: { [weak self] field, selection in
                                self?.choosePath(field, selection: selection)
                            }) {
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

import AppKit
import ImageIO

// Without a limit the image keeps its full size.
func loadImage(_ path: String, limit: Int? = nil) -> NSImage? {
    var options: [CFString: Any] = [
        kCGImageSourceCreateThumbnailFromImageAlways: true,
        kCGImageSourceCreateThumbnailWithTransform: true
    ]
    if let limit { options[kCGImageSourceThumbnailMaxPixelSize] = limit }
    guard path.hasPrefix("/"),
          let source = CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil),
          let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    else { return nil }
    return NSImage(cgImage: image, size: .zero)
}

func loadThumbnails(_ request: Request) throws -> [String: NSImage] {
    var result = [String: NSImage]()
    for path in request.fields.flatMap({ ($0.images ?? []) + [$0.path].compactMap { $0 } })
    where result[path] == nil {
        // Twice the form's width in points, so that images stay sharp on Retina displays.
        guard let image = loadImage(path, limit: 1000) else {
            throw InvalidRequest("Cannot preview local image at \(path)")
        }
        result[path] = image
    }
    return result
}

// Shows one image as large as the screen allows, above the form. Pinch zooms and a click closes it.
final class ImageViewer: NSPanel {
    private let dismiss: () -> Void

    // The form runs modally. Without this the viewer would get no events.
    override var worksWhenModal: Bool { get { true } set {} }
    override var canBecomeKey: Bool { false }

    override func sendEvent(_ event: NSEvent) {
        if event.type == .leftMouseUp { dismiss() } else { super.sendEvent(event) }
    }

    init(image: NSImage, screen: NSScreen, dismiss: @escaping () -> Void) {
        self.dismiss = dismiss
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                   backing: .buffered, defer: false)
        let area = screen.visibleFrame.insetBy(dx: 24, dy: 24)
        let size = image.size
        // Fit a long page to a readable width and scroll it.
        let long = size.height > 3 * size.width
        let scale = min(1, area.width / size.width, long ? 900 / size.width : area.height / size.height)
        let page = NSSize(width: size.width * scale, height: size.height * scale)
        let view = NSImageView(frame: NSRect(origin: .zero, size: page))
        view.image = image
        view.imageScaling = .scaleProportionallyUpOrDown
        view.toolTip = "Click or press any key to close"
        let frame = NSSize(width: page.width, height: min(page.height, area.height))
        let scroll = NSScrollView(frame: NSRect(origin: .zero, size: frame))
        scroll.documentView = view
        scroll.hasVerticalScroller = long
        scroll.scrollerStyle = .overlay
        scroll.allowsMagnification = true
        scroll.minMagnification = 1
        scroll.maxMagnification = 8
        scroll.wantsLayer = true
        scroll.layer?.cornerRadius = 14
        view.scroll(NSPoint(x: 0, y: page.height))
        contentView = scroll
        setContentSize(frame)
        setFrameOrigin(NSPoint(x: area.midX - frame.width / 2, y: area.midY - frame.height / 2))
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        isReleasedWhenClosed = false
        hidesOnDeactivate = false
        level = .floating
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .canJoinAllApplications]
        setAccessibilityLabel("Enlarged image")
    }
}

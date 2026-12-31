import AppKit
import Carbon.HIToolbox

// Control-Option-Command-U moves the keyboard from the active app to the newest form, then to each
// older form and back to the app. macOS sends the key to every open form, so the newest decides for all.
@Observable final class Switcher {
    static let label = "⌃⌥⌘U"
    private static let gained = Notification.Name("user-ui-request.keyboard-gained")
    private static let lost = Notification.Name("user-ui-request.keyboard-lost")
    private static let move = Notification.Name("user-ui-request.keyboard-move")

    private(set) var registered = false
    private(set) var hasKeyboard = false
    @ObservationIgnored private var holder: Int?
    @ObservationIgnored private var returning: NSRunningApplication?
    @ObservationIgnored private weak var panel: NSPanel?

    // Lives as long as the process, which shows one form and exits.
    func start(for panel: NSPanel) {
        self.panel = panel
        let shared = DistributedNotificationCenter.default()
        for name in [Self.gained, Self.lost, Self.move] {
            shared.addObserver(self, selector: #selector(receive), name: name, object: nil,
                               suspensionBehavior: .deliverImmediately)
        }
        for name in [NSWindow.didBecomeKeyNotification, NSWindow.didResignKeyNotification] {
            NotificationCenter.default.addObserver(self, selector: #selector(keyChanged), name: name, object: nil)
        }
        NotificationCenter.default.addObserver(self, selector: #selector(activated),
                                               name: NSApplication.didBecomeActiveNotification, object: nil)
        var event = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetEventDispatcherTarget(), { _, _, context in
            Unmanaged<Switcher>.fromOpaque(context!).takeUnretainedValue().pressed()
            return noErr
        }, 1, &event, Unmanaged.passUnretained(self).toOpaque(), nil)
        var key: EventHotKeyRef?
        registered = RegisterEventHotKey(UInt32(kVK_ANSI_U), UInt32(controlKey | optionKey | cmdKey),
                                         EventHotKeyID(signature: 0x55554952, id: 1),
                                         GetEventDispatcherTarget(), 0, &key) == noErr
    }

    private func pressed() {
        let forms = Self.openForms()
        guard let panel, forms.first == panel.windowNumber else { return }
        // A form that crashed never reported losing the keyboard, so look it up among the open ones.
        let next = holder.flatMap { forms.firstIndex(of: $0) }.map { $0 + 1 } ?? 0
        post(Self.move, forms.indices.contains(next) ? forms[next] : 0)
    }

    // Newest first. Window numbers only grow.
    private static func openForms() -> [Int] {
        let folder = Bundle.main.executableURL?.resolvingSymlinksInPath().deletingLastPathComponent()
        let windows = CGWindowListCopyWindowInfo(.optionOnScreenOnly, kCGNullWindowID) as? [[CFString: Any]] ?? []
        var forms = [pid_t: Int]()
        for window in windows {
            guard let owner = window[kCGWindowOwnerPID] as? pid_t, let number = window[kCGWindowNumber] as? Int,
                  NSRunningApplication(processIdentifier: owner)?.executableURL?
                    .resolvingSymlinksInPath().deletingLastPathComponent() == folder else { continue }
            // File pickers and menus are later windows of the same process.
            forms[owner] = min(forms[owner] ?? number, number)
        }
        return forms.values.sorted(by: >)
    }

    private func post(_ name: Notification.Name, _ window: Int) {
        DistributedNotificationCenter.default().postNotificationName(
            name, object: String(window), userInfo: nil, deliverImmediately: true)
    }

    @objc private func keyChanged(_ notification: Notification) {
        guard let panel else { return }
        // Moving between the form and its file picker resigns one window before the other takes over.
        DispatchQueue.main.async { [self] in
            let now = NSApp.keyWindow != nil
            guard now != hasKeyboard else { return }
            hasKeyboard = now
            post(now ? Self.gained : Self.lost, panel.windowNumber)
        }
    }

    @objc private func receive(_ notification: Notification) {
        guard let panel, let window = (notification.object as? String).flatMap(Int.init) else { return }
        if notification.name == Self.move { returning = nil }
        switch notification.name {
        case Self.gained: holder = window
        case Self.lost: if holder == window { holder = nil }
        default:
            if window == panel.windowNumber { (panel.attachedSheet ?? panel).makeKeyAndOrderFront(nil) }
            else if window == 0, hasKeyboard {
                // The form never made its process active, so the app still counts as active and asking for it
                // does nothing. Merely deactivating would give the keyboard to another open form.
                returning = NSWorkspace.shared.frontmostApplication
                NSApp.activate(ignoringOtherApps: true)
            }
        }
    }

    @objc private func activated() {
        guard let app = returning else { return }
        returning = nil
        NSApp.yieldActivation(to: app)
        app.activate()
    }
}

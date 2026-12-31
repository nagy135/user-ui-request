import AppKit

do {
    let arguments = Array(CommandLine.arguments.dropFirst())
    guard arguments.isEmpty || arguments == ["--check"] else {
        throw InvalidRequest("Usage: ask [--check] < request.json")
    }
    let input = FileHandle.standardInput.readDataToEndOfFile()
    let request = try JSONDecoder().decode(Request.self, from: input)
    let answers = try request.initialAnswers()
    let thumbnails = try loadThumbnails(request)
    if arguments == ["--check"] {
        print(#"{"status":"valid"}"#)
        exit(0)
    }

    guard let session = CGSessionCopyCurrentDictionary() as? [String: Any],
          session[kCGSessionOnConsoleKey] as? Bool == true,
          session["CGSSessionScreenIsLocked"] as? Bool != true else {
        throw InvalidRequest("No unlocked local macOS desktop available")
    }
    let app = NSApplication.shared
    app.setActivationPolicy(.accessory)
    installEditMenu()
    app.finishLaunching()
    guard let screen = NSScreen.screens.first(where: { $0.frame.contains(NSEvent.mouseLocation) })
            ?? NSScreen.main else { throw InvalidRequest("No display available") }
    let panel = RequestPanel(request: request, answers: answers, thumbnails: thumbnails, screen: screen)
    let result = panel.ask()
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
    print(String(decoding: try encoder.encode(result), as: UTF8.self))
} catch {
    fputs("user-ui-request: \(error)\n", stderr)
    exit(1)
}

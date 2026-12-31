import AppKit

struct ThreadLink: Decodable {
    enum CodingKeys: String, CodingKey { case environment, id }

    let environment: String
    let id: String

    // T3 Code sets the variable in every agent it runs. Outside T3 Code there is no thread to open.
    static func current(_ variables: [String: String] = ProcessInfo.processInfo.environment) -> ThreadLink? {
        guard let id = variables["T3CODE_THREAD_ID"], !id.isBlank else { return nil }
        let home = variables["T3CODE_HOME"].map { URL(fileURLWithPath: $0) }
            ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".t3")
        let file = home.appendingPathComponent("userdata/environment-id")
        guard let text = try? String(contentsOf: file, encoding: .utf8), !text.isBlank else { return nil }
        return ThreadLink(environment: text.trimmingCharacters(in: .whitespacesAndNewlines), id: id)
    }

    var url: String {
        let safe = CharacterSet(charactersIn:
            "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")
        let path = [environment, id].map { $0.addingPercentEncoding(withAllowedCharacters: safe)! }
        return "t3code://threads/" + path.joined(separator: "/")
    }

    // Waits for the handoff, so the helper can exit right afterwards.
    func open() -> Bool {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/open")
        // Beta and Nightly share a bundle identifier. Prefer the copy that is already running.
        let running = NSRunningApplication.runningApplications(withBundleIdentifier: "com.t3tools.t3code")
            .first { $0.activationPolicy == .regular }?.bundleURL
        process.arguments = (running.map { ["-a", $0.path] } ?? []) + [url]
        guard (try? process.run()) != nil else { return false }
        process.waitUntilExit()
        return process.terminationStatus == 0
    }
}

// Omitted means the calling thread. `false` hides the button and an object names another thread.
enum ThreadSetting: Decodable {
    case hidden, link(ThreadLink)

    init(from decoder: Decoder) throws {
        let value = try decoder.singleValueContainer()
        if let shown = try? value.decode(Bool.self), !shown { self = .hidden; return }
        guard let link = try? value.decode(ThreadLink.self), !link.environment.isBlank, !link.id.isBlank else {
            throw InvalidRequest("Set thread to false or an object with environment and id")
        }
        self = .link(link)
    }
}

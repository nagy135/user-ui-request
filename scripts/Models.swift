import Foundation

struct InvalidRequest: Error, CustomStringConvertible {
    let description: String
    init(_ message: String) { description = message }
}

enum Answer: Codable, Equatable {
    case text(String), flag(Bool), number(Double), list([String])

    init(from decoder: Decoder) throws {
        let value = try decoder.singleValueContainer()
        if let text = try? value.decode(String.self) { self = .text(text) }
        else if let flag = try? value.decode(Bool.self) { self = .flag(flag) }
        else if let number = try? value.decode(Double.self) { self = .number(number) }
        else { self = .list(try value.decode([String].self)) }
    }

    func encode(to encoder: Encoder) throws {
        var value = encoder.singleValueContainer()
        switch self {
        case .text(let text): try value.encode(text)
        case .flag(let flag): try value.encode(flag)
        case .number(let number): try value.encode(number)
        case .list(let list): try value.encode(list)
        }
    }

    func includes(_ choice: String) -> Bool {
        if case .list(let list) = self { return list.contains(choice) }
        return self == .text(choice)
    }

    var filled: Bool {
        switch self {
        case .text(let text): return !text.isBlank
        case .flag(let flag): return flag
        case .number: return true
        case .list(let list): return !list.isEmpty
        }
    }
}

extension String {
    var isBlank: Bool { trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
}

struct Field: Decodable, Identifiable {
    enum CodingKeys: String, CodingKey {
        case id, type, label, placeholder, required, options, images, path, closes, min, max, step, `default`
    }

    enum Kind: String, Decodable {
        case text, textarea, radio, dropdown, checkbox, checkboxes, slider
        case file, folder, images, buttons, section, label, image
    }

    let id: String
    let type: Kind
    let label: String
    let placeholder: String?
    let required: Bool?
    let options: [String]?
    let images: [String]?
    let path: String?
    let closes: [Bool]?
    let min, max, step: Double?
    let `default`: Answer?

    var choices: [String] { options ?? [] }
    var lower: Double { min ?? 0 }
    var upper: Double { max ?? 100 }
    var stride: Double { step ?? 1 }

    func selecting(_ choice: String, from answer: Answer) -> Answer {
        if case .list(let list) = answer {
            var selected = Set(list)
            if !selected.insert(choice).inserted { selected.remove(choice) }
            return .list(choices.filter(selected.contains))
        }
        return required != true && answer == .text(choice) ? .text("") : .text(choice)
    }

    func initialAnswer() throws -> Answer? {
        let invalid = InvalidRequest("Invalid default for \(id)")
        if id.isBlank || label.isBlank { throw InvalidRequest("Each field needs an id and label") }
        if type != .slider && (min != nil || max != nil || step != nil) {
            throw InvalidRequest("Only sliders accept min, max or step (\(id))")
        }
        if type != .images && images != nil { throw InvalidRequest("Unexpected images for \(id)") }
        if (type == .image) != (path != nil) {
            throw InvalidRequest("Supply path for image fields only (\(id))")
        }
        if let closes, type != .buttons || closes.count != choices.count {
            throw InvalidRequest("Only buttons accept closes, with one boolean per option (\(id))")
        }
        if type != .text && type != .textarea && placeholder != nil {
            throw InvalidRequest("Unexpected placeholder for \(id)")
        }
        switch type {
        case .buttons, .radio, .dropdown, .checkboxes, .images:
            guard !choices.isEmpty, !choices.contains(where: \.isBlank),
                  Set(choices).count == choices.count else {
                throw InvalidRequest("Supply distinct, nonempty options for \(id)")
            }
        default:
            if options != nil { throw InvalidRequest("Unexpected options for \(id)") }
        }

        switch type {
        case .label, .section, .image:
            guard required != true else { throw InvalidRequest("Cannot require \(id)") }
            guard self.default == nil else { throw invalid }
            return nil
        case .buttons, .file, .folder:
            guard self.default == nil else { throw invalid }
            return .text("")
        case .text, .textarea:
            guard case .text(let text) = self.default ?? .text("") else { throw invalid }
            if type == .text && text.contains(where: \.isNewline) {
                throw InvalidRequest("Use textarea for a multiline default (\(id))")
            }
            return .text(text)
        case .checkbox:
            guard case .flag(let flag) = self.default ?? .flag(false) else { throw invalid }
            return .flag(flag)
        case .checkboxes:
            guard case .list(let list) = self.default ?? .list([]),
                  Set(list).isSubset(of: choices), Set(list).count == list.count else { throw invalid }
            let selected = Set(list)
            return .list(choices.filter(selected.contains))
        case .images, .radio, .dropdown:
            if type == .images && images?.count != choices.count {
                throw InvalidRequest("Supply one local image per option for \(id)")
            }
            guard let answer = self.default else { return .text("") }
            guard case .text(let text) = answer, choices.contains(text) else { throw invalid }
            return answer
        case .slider:
            let steps = (upper - lower) / stride
            guard stride > 0, (1...1_000_000).contains(steps.rounded()),
                  abs(steps.rounded() - steps) < 1e-8 else {
                throw InvalidRequest("Invalid slider bounds or step for \(id)")
            }
            guard case .number(let number) = self.default ?? .number(lower),
                  (lower...upper).contains(number) else { throw invalid }
            let offset = (number - lower) / stride
            guard abs(offset.rounded() - offset) < 1e-8 else { throw invalid }
            return .number(number)
        }
    }
}

struct Request: Decodable {
    enum CodingKeys: String, CodingKey {
        case title, agent, project, fields, submit, thread
    }

    let title: String
    let agent: String
    let project: String?
    let fields: [Field]
    let submit: String?
    let thread: ThreadSetting?

    // Synthesized Decodable skips unknown keys, including misspelled constraints.
    static func decode(_ data: Data) throws -> Request {
        let request = try JSONDecoder().decode(Request.self, from: data)
        if let object = try JSONSerialization.jsonObject(with: data) as? [String: Any] {
            for key in object.keys where CodingKeys(rawValue: key) == nil {
                throw InvalidRequest("Unknown request key '\(key)'")
            }
            for key in (object["thread"] as? [String: Any] ?? [:]).keys
            where ThreadLink.CodingKeys(rawValue: key) == nil {
                throw InvalidRequest("Unknown thread key '\(key)'")
            }
            for field in object["fields"] as? [[String: Any]] ?? [] {
                for key in field.keys where Field.CodingKeys(rawValue: key) == nil {
                    throw InvalidRequest("Unknown field key '\(key)' (\(field["id"] as? String ?? ""))")
                }
            }
        }
        return request
    }

    var quick: Bool { fields.contains { $0.type == .buttons } }
    var staysOpen: Bool { fields.contains { $0.closes?.contains(false) == true } }
    // Nothing to answer, so opening the thread is the main action.
    var notice: Bool { submit == nil && fields.allSatisfy { [.label, .section, .image].contains($0.type) } }

    var threadLink: ThreadLink? {
        switch thread {
        case .hidden: return nil
        case .link(let link): return link
        case nil: return .current()
        }
    }

    func initialAnswers() throws -> [String: Answer] {
        guard !title.isBlank, !agent.isBlank, project?.isBlank != true, submit?.isBlank != true,
              !fields.isEmpty else { throw InvalidRequest("Supply a title, agent and fields") }
        guard Set(fields.map(\.id)).count == fields.count else {
            throw InvalidRequest("Field ids must be unique")
        }
        var result = [String: Answer]()
        for field in fields { result[field.id] = try field.initialAnswer() }
        if quick && (result.count != 1 || submit != nil) {
            throw InvalidRequest("Quick buttons must be the only input and replace Submit")
        }
        return result
    }

    func missing(in answers: [String: Answer]) -> Field? {
        fields.first { $0.required == true && answers[$0.id]?.filled != true }
    }
}

struct Response: Encodable {
    let status: String
    let answers: [String: Answer]?

    // One line per result. Flush so the caller can act while the form is still open.
    func write() throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        print(String(decoding: try encoder.encode(self), as: UTF8.self))
        fflush(stdout)
    }

    static let cancelled = Response(status: "cancelled", answers: nil)
    static func submitted(_ answers: [String: Answer]) -> Response {
        Response(status: "submitted", answers: answers)
    }
    static func action(_ answers: [String: Answer]) -> Response {
        Response(status: "action", answers: answers)
    }
}

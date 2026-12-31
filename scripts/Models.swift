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
    enum Kind: String, Decodable {
        case text, textarea, radio, dropdown, checkbox, checkboxes, slider
        case file, folder, images, buttons, section, label
    }

    let id: String
    let type: Kind
    let label: String
    let placeholder: String?
    let required: Bool?
    let options: [String]?
    let images: [String]?
    let min, max, step: Double?
    let `default`: Answer?

    var choices: [String] { options ?? [] }
    var lower: Double { min ?? 0 }
    var upper: Double { max ?? 100 }
    var stride: Double { step ?? 1 }

    func initialAnswer() throws -> Answer? {
        let invalid = InvalidRequest("Invalid default for \(id)")
        if id.isBlank || label.isBlank { throw InvalidRequest("Each field needs an id and label") }
        if type != .slider && (min != nil || max != nil || step != nil) {
            throw InvalidRequest("Only sliders accept min, max or step (\(id))")
        }
        if type != .images && images != nil { throw InvalidRequest("Unexpected images for \(id)") }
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
        case .label, .section:
            guard required != true, self.default == nil else { throw invalid }
            return nil
        case .buttons, .file, .folder:
            guard self.default == nil else { throw invalid }
            return .text("")
        case .text, .textarea:
            guard case .text(let text) = self.default ?? .text("") else { throw invalid }
            return .text(text)
        case .checkbox:
            guard case .flag(let flag) = self.default ?? .flag(false) else { throw invalid }
            return .flag(flag)
        case .checkboxes:
            guard case .list(let list) = self.default ?? .list([]),
                  Set(list).isSubset(of: choices), Set(list).count == list.count else { throw invalid }
            return .list(list)
        case .images, .radio, .dropdown:
            if type == .images && images?.count != choices.count {
                throw InvalidRequest("Supply one local image per option for \(id)")
            }
            guard let answer = self.default else { return .text("") }
            guard case .text(let text) = answer, choices.contains(text) else { throw invalid }
            return answer
        case .slider:
            let steps = (upper - lower) / stride
            guard stride > 0, (1...1_000_000).contains(steps),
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
    let title: String
    let agent: String
    let project: String?
    let fields: [Field]
    let submit: String?

    func initialAnswers() throws -> [String: Answer] {
        guard !title.isBlank, !agent.isBlank, project?.isBlank != true, submit?.isBlank != true,
              !fields.isEmpty else { throw InvalidRequest("Supply a title, agent and fields") }
        guard Set(fields.map(\.id)).count == fields.count else {
            throw InvalidRequest("Field ids must be unique")
        }
        var result = [String: Answer]()
        for field in fields { result[field.id] = try field.initialAnswer() }
        if fields.contains(where: { $0.type == .buttons }) && (result.count != 1 || submit != nil) {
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

    static let cancelled = Response(status: "cancelled", answers: nil)
    static func submitted(_ answers: [String: Answer]) -> Response {
        Response(status: "submitted", answers: answers)
    }
}

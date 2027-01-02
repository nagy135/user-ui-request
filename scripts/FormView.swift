import SwiftUI

private struct Focus: Hashable {
    let id: String
    var index = 0

    func moved(_ direction: MoveCommandDirection, in field: Field) -> Focus? {
        let next = index + (direction == .down || direction == .right ? 1 : -1)
        return field.choices.indices.contains(next) ? Focus(id: id, index: next) : nil
    }
}

struct FormView: View {
    let request: Request
    let thumbnails: [String: NSImage]
    let thread: ThreadLink?
    let switcher: Switcher
    @State var answers: [String: Answer]
    let choosePath: (Field, @escaping (String) -> Void) -> Void
    let enlarge: (String) -> Void
    let finish: (Response) -> Void
    @FocusState private var focus: Focus?

    private var header: some View {
        let project = request.project ?? URL(fileURLWithPath:
            FileManager.default.currentDirectoryPath).lastPathComponent
        return HStack(alignment: .top, spacing: 12) {
            heading(project)
            if let thread, !request.notice { threadButton(thread) }
        }
        .padding(.horizontal, 22).padding(.vertical, 17)
        .overlay(alignment: .top) { DragHandle() }
        .overlay(alignment: .topTrailing) {
            if switcher.registered && !switcher.hasKeyboard {
                Text(Switcher.label + " to return").font(.system(size: 10, weight: .medium))
                    .foregroundStyle(Color.pine).padding(.top, 3).padding(.trailing, 22)
                    .allowsHitTesting(false)
            }
        }
    }

    private func threadButton(_ thread: ThreadLink) -> some View {
        Button {
            if !thread.open() { NSSound.beep() }
            // A form stays up for its answers. A notice has nothing left to do.
            else if request.notice { finish(.submitted(answers)) }
        } label: {
            HStack(spacing: 6) {
                Text("Open thread")
                Image(systemName: "arrow.up.right").accessibilityHidden(true)
            }
        }
        .buttonStyle(ActionStyle(primary: request.notice))
        .keyboardShortcut(request.notice ? .defaultAction : KeyboardShortcut("o"))
        .fixedSize()
        .help("Open this conversation in T3 Code")
    }

    private func heading(_ project: String) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 6) {
                Image(systemName: "bubble.left.and.text.bubble.right")
                    .foregroundStyle(Color.pine).accessibilityHidden(true)
                Text(request.agent).fontWeight(.semibold)
                Text("in").foregroundStyle(.secondary)
                Text(project).foregroundStyle(.secondary).truncationMode(.middle)
            }
            .lineLimit(1).font(.system(size: 12))
            .help(request.agent + " in " + project)
            Text(request.title).font(.system(size: 21, weight: .semibold))
                .lineLimit(3).help(request.title)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var fields: some View {
        VStack(alignment: .leading, spacing: 19) {
            ForEach(request.fields) { field in
                switch field.type {
                case .section:
                    Text(field.label).font(.title3.bold()).foregroundStyle(Color.pine)
                        .accessibilityAddTraits(.isHeader)
                case .label:
                    Text(field.label).foregroundStyle(.secondary).textSelection(.enabled)
                case .image:
                    picture(field)
                default:
                    Input(field: field, thumbnails: thumbnails,
                          value: answer(field),
                          focus: $focus, choosePath: choosePath, enlarge: enlarge, finish: finish)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(22)
        .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder private func picture(_ field: Field) -> some View {
        if let path = field.path, let image = thumbnails[path] {
            // Fit the form's width and leave room for the inputs. Never blow up a small image.
            let scale = min(1, 472 / image.size.width, 320 / image.size.height)
            Button { enlarge(path) } label: {
                VStack(spacing: 9) {
                    Image(nsImage: image).resizable()
                        .frame(width: image.size.width * scale, height: image.size.height * scale)
                        .frame(maxWidth: .infinity)
                    HStack(spacing: 9) {
                        Text(field.label).foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                        Image(systemName: "arrow.up.left.and.arrow.down.right")
                            .foregroundStyle(Color.pine).accessibilityHidden(true)
                    }
                }
            }
            .buttonStyle(ChoiceStyle(focused: focus == Focus(id: field.id)))
            .focused($focus, equals: Focus(id: field.id))
            .help("Enlarge")
            .accessibilityLabel(field.label).accessibilityHint("Enlarges the image")
        }
    }

    private func answer(_ field: Field) -> Binding<Answer> {
        Binding(get: { answers[field.id]! }, set: { answers[field.id] = $0 })
    }

    private func reveal(_ field: Field, in proxy: ScrollViewProxy) {
        proxy.scrollTo(field.id, anchor: .top)
        focus = Focus(id: field.id)
    }

    private func submit(in proxy: ScrollViewProxy) {
        guard !request.quick, !request.notice else { return }
        if let missing = request.missing(in: answers) {
            reveal(missing, in: proxy)
        } else {
            finish(.submitted(answers))
        }
    }

    private func footer(_ proxy: ScrollViewProxy) -> some View {
        let missing = request.missing(in: answers)
        return HStack(spacing: 9) {
            if let missing, !request.quick {
                Button {
                    reveal(missing, in: proxy)
                } label: {
                    Text("Required: " + missing.label).font(.callout)
                        .lineLimit(2).multilineTextAlignment(.leading)
                }
                .buttonStyle(LinkStyle())
                .help("Go to " + missing.label)
            }
            Spacer(minLength: 0)
            Button(request.notice || request.staysOpen ? "Close" : "Cancel") { finish(.cancelled) }
                .buttonStyle(ActionStyle()).keyboardShortcut(.cancelAction)
                .fixedSize()
            if request.notice, let thread {
                threadButton(thread)
            } else if let field = request.fields.first(where: { $0.type == .buttons }) {
                if QuickButtons.fitFooter(field) {
                    HStack(spacing: 9) {
                        QuickButtons(field: field, rows: false, value: answer(field),
                                     focus: $focus, finish: finish)
                    }
                    .fixedSize()
                }
            } else if !request.notice {
                Button(request.submit ?? "Submit") { submit(in: proxy) }
                    .buttonStyle(ActionStyle(primary: true))
                    .keyboardShortcut(.defaultAction)
                    .disabled(missing != nil)
                    .layoutPriority(1)
            }
        }
        .padding(.vertical, 14).padding(.horizontal, 22)
    }

    var body: some View {
        ScrollViewReader { proxy in
            VStack(spacing: 0) {
                header.layoutPriority(1)
                Divider()
                ScrollView {
                    fields
                }
                .onKeyPress(keys: [.return], phases: .down) { key in
                    guard key.modifiers == .command, !request.quick else { return .ignored }
                    submit(in: proxy)
                    return .handled
                }
                .onSubmit { submit(in: proxy) }
                .background(Color(nsColor: .textBackgroundColor).opacity(0.55))
                Divider()
                footer(proxy).layoutPriority(1)
            }
        }
        // An image can take the keyboard, but the first answer should have it.
        .onAppear {
            if let first = request.fields.first(where: { ![.label, .section, .image].contains($0.type) }) {
                focus = Focus(id: first.id)
            }
        }
        .background(Color(nsColor: .windowBackgroundColor))
        .tint(.pine)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(.primary.opacity(0.13), lineWidth: 1)
                .allowsHitTesting(false)
        }
    }
}

private struct Input: View {
    let field: Field
    let thumbnails: [String: NSImage]
    @Binding var value: Answer
    let focus: FocusState<Focus?>.Binding
    let choosePath: (Field, @escaping (String) -> Void) -> Void
    let enlarge: (String) -> Void
    let finish: (Response) -> Void

    private var text: Binding<String> {
        Binding(get: {
            if case .text(let string) = value { return string }
            return ""
        }, set: { value = .text($0) })
    }

    private var label: String { field.label + (field.required == true ? " *" : "") }
    private var target: Focus { Focus(id: field.id) }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if field.type != .checkbox {
                Text(label).font(.headline)
            }
            control
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder private var control: some View {
        switch field.type {
        case .text:
            TextField(field.placeholder ?? "", text: text)
                .textFieldStyle(.plain)
                .padding(.horizontal, 12).frame(height: 38)
                .focused(focus, equals: target).controlSurface(focused: focus.wrappedValue == target)
                .accessibilityLabel(label)
        case .textarea:
            TextEditor(text: text)
                .font(.body).scrollContentBackground(.hidden)
                .padding(7).frame(height: 100)
                .overlay(alignment: .topLeading) {
                    if text.wrappedValue.isEmpty, let hint = field.placeholder {
                        Text(hint).foregroundStyle(.tertiary).padding(.horizontal, 12)
                            .padding(.vertical, 8).allowsHitTesting(false).accessibilityHidden(true)
                    }
                }
                .focused(focus, equals: target).controlSurface(focused: focus.wrappedValue == target)
                .accessibilityLabel(label)
        case .dropdown:
            Menu {
                Picker(label, selection: text) {
                    Text("Choose…").tag("")
                    ForEach(field.choices, id: \.self) { Text($0).tag($0) }
                }.pickerStyle(.inline)
            } label: {
                HStack {
                    Text(text.wrappedValue.isEmpty ? "Choose…" : text.wrappedValue)
                        .foregroundStyle(text.wrappedValue.isEmpty ? .secondary : .primary)
                    Spacer()
                    Image(systemName: "chevron.up.chevron.down").foregroundStyle(.secondary)
                }
                .padding(.horizontal, 12).padding(.vertical, 10).contentShape(Rectangle())
            }
            .menuStyle(.button).menuIndicator(.hidden).buttonStyle(.plain)
            .frame(maxWidth: .infinity, minHeight: 38)
            .focusable(interactions: .edit)
            .focused(focus, equals: target)
            .clickableSurface(focused: focus.wrappedValue == target)
            .onMoveCommand { direction in
                let options = [""] + field.choices
                let index = options.firstIndex(of: text.wrappedValue) ?? 0
                let next = index + (direction == .down || direction == .right ? 1 : -1)
                if options.indices.contains(next) { text.wrappedValue = options[next] }
            }
            .accessibilityLabel(label).accessibilityValue(text.wrappedValue)
        case .checkbox:
            let checked = value == .flag(true)
            Button { value = .flag(!checked) } label: {
                HStack(spacing: 9) {
                    ChoiceMark(multiple: true, selected: checked)
                    Text(label)
                }
            }
            .buttonStyle(ChoiceStyle(selected: checked, focused: focus.wrappedValue == target))
            .focused(focus, equals: target)
            .accessibilityValue(checked ? "Checked" : "Unchecked")
        case .slider:
            if case .number(let number) = value {
                HStack(spacing: 14) {
                    Slider(value: Binding(get: { number }, set: { value = .number($0) }),
                           in: field.lower...field.upper, step: field.stride)
                        .focusable(interactions: .edit)
                        .focused(focus, equals: target)
                        .onMoveCommand { direction in
                            let step = direction == .right || direction == .up ? field.stride : -field.stride
                            value = .number(min(field.upper, max(field.lower, number + step)))
                        }
                        .accessibilityLabel(label)
                    Text(number.formatted(.number.precision(.significantDigits(1...12))))
                        .monospacedDigit().foregroundStyle(Color.pine)
                }
                .padding(.horizontal, 12).frame(minHeight: 38).clickableSurface(focused: focus.wrappedValue == target)
            }
        case .file, .folder:
            pathControl
        case .radio, .checkboxes:
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { choices }.fixedSize(horizontal: true, vertical: false)
                VStack(spacing: 6) { choices }
            }
        case .images:
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 175))], spacing: 10) { choices }
        case .buttons:
            if !QuickButtons.fitFooter(field) {
                QuickButtons(field: field, rows: true, value: $value, focus: focus, finish: finish)
            }
        case .section, .label, .image:
            EmptyView()
        }
    }

    private var pathControl: some View {
        let path = text.wrappedValue
        let folder = field.type == .folder
        return HStack(spacing: 10) {
            Button {
                choosePath(field) { text.wrappedValue = $0 }
            } label: {
                HStack(spacing: 9) {
                    Image(systemName: folder ? "folder" : "doc").foregroundStyle(Color.pine)
                    Text(path.isEmpty ? (folder ? "Choose folder…" : "Choose file…") : path)
                        .lineLimit(1).truncationMode(.middle)
                }
            }
            .buttonStyle(ChoiceStyle(focused: focus.wrappedValue == target))
            .focused(focus, equals: target)
            .help(path.isEmpty ? field.label : path)
            if !path.isEmpty {
                Button("Clear") { value = .text("") }.buttonStyle(ActionStyle())
            }
        }
    }

    private var choices: some View {
        ForEach(field.choices.indices, id: \.self) { index in
            let choice = field.choices[index]
            let selected = value.includes(choice)
            let option = Focus(id: field.id, index: index)
            Button {
                value = field.selecting(choice, from: value)
            } label: {
                VStack(alignment: .leading, spacing: 9) {
                    if let paths = field.images, let image = thumbnails[paths[index]] {
                        Image(nsImage: image).resizable().scaledToFit()
                            .frame(maxWidth: .infinity).frame(height: 110).accessibilityHidden(true)
                    }
                    HStack(spacing: 9) {
                        ChoiceMark(multiple: field.type == .checkboxes, selected: selected)
                        Text(choice).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .buttonStyle(ChoiceStyle(selected: selected, focused: focus.wrappedValue == option))
            .focused(focus, equals: option)
            .overlay(alignment: .topTrailing) {
                if let path = field.images?[index] {
                    Button { enlarge(path) } label: {
                        Image(systemName: "arrow.up.left.and.arrow.down.right")
                    }
                    .buttonStyle(CornerStyle()).padding(7)
                    .help("Enlarge").accessibilityLabel("Enlarge " + choice)
                }
            }
            .onMoveCommand { direction in
                guard let next = option.moved(direction, in: field) else { return }
                focus.wrappedValue = next
                if field.type == .radio || field.type == .images { value = .text(field.choices[next.index]) }
            }
            .accessibilityAddTraits(selected ? .isSelected : [])
        }
    }
}

// Short options are buttons next to Cancel. Longer ones are full-width rows below the question.
private struct QuickButtons: View {
    let field: Field
    let rows: Bool
    @Binding var value: Answer
    let focus: FocusState<Focus?>.Binding
    let finish: (Response) -> Void

    static func fitFooter(_ field: Field) -> Bool {
        let font = NSFont.systemFont(ofSize: NSFont.systemFontSize, weight: .semibold)
        // Each button adds its padding, the number and the gap to the previous one.
        let width = field.choices.reduce(0) {
            $0 + ($1 as NSString).size(withAttributes: [.font: font]).width + 62
        }
        // The form's width without its margins and Cancel.
        return width <= 415 && !field.choices.contains { $0.contains(where: \.isNewline) }
    }

    var body: some View {
        ForEach(field.choices.indices, id: \.self) { index in
            let choice = field.choices[index]
            let used = value.includes(choice)
            let closes = field.closes?[index] ?? true
            let option = Focus(id: field.id, index: index)
            let focused = focus.wrappedValue == option
            let button = Button { press(choice, closes: closes) } label: {
                HStack(spacing: 9) {
                    Text(choice).fixedSize(horizontal: false, vertical: true)
                    if rows { Spacer(minLength: 0) }
                    if index < 9 || !closes {
                        // The check mark takes the number's place, so a used button keeps its size.
                        ZStack {
                            Text(index < 9 ? String(index + 1) : "").opacity(used ? 0 : 0.6)
                            Image(systemName: "checkmark").opacity(used ? 1 : 0)
                        }
                        .font(.callout.monospacedDigit()).frame(width: 14).accessibilityHidden(true)
                    }
                }
            }
            Group {
                if rows { button.buttonStyle(ChoiceStyle(selected: used, focused: focused)) }
                else { button.buttonStyle(QuickStyle(primary: index == 0, focused: focused)) }
            }
            .focused(focus, equals: option)
            .onMoveCommand { direction in
                if let next = option.moved(direction, in: field) { focus.wrappedValue = next }
            }
            .keyboardShortcut(index < 9
                ? KeyboardShortcut(KeyEquivalent(Character(String(index + 1))), modifiers: []) : nil)
            .accessibilityValue(used ? "Used" : "")
        }
    }

    private func press(_ choice: String, closes: Bool) {
        let answer = [field.id: Answer.text(choice)]
        if closes { return finish(.submitted(answer)) }
        // Holding a number key must not repeat the action.
        if let event = NSApp.currentEvent, event.type == .keyDown, event.isARepeat { return }
        do { try Response.action(answer).write() } catch { return NSSound.beep() }
        // Mark every action used so far.
        var used = [choice]
        if case .list(let list) = value { used += list }
        value = .list(field.choices.filter(used.contains))
    }
}

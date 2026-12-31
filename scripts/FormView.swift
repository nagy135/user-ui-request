import SwiftUI

struct FormView: View {
    let request: Request
    let thumbnails: [String: NSImage]
    @State var answers: [String: Answer]
    let finish: (Response) -> Void

    private var fields: some View {
        VStack(alignment: .leading, spacing: 18) {
            ForEach(request.fields) { field in
                switch field.type {
                case .section:
                    Text(field.label).font(.title3.bold())
                case .label:
                    Text(field.label).foregroundStyle(.secondary).textSelection(.enabled)
                default:
                    Input(field: field, thumbnails: thumbnails,
                          value: Binding(get: { answers[field.id]! },
                                         set: { answers[field.id] = $0 }),
                          finish: finish)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(22)
        .fixedSize(horizontal: false, vertical: true)
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Image(systemName: "text.bubble.fill")
                    .font(.system(size: 19, weight: .medium))
                    .foregroundStyle(.white)
                    .frame(width: 40, height: 40)
                    .background(Color.indigo.gradient, in: RoundedRectangle(cornerRadius: 12))
                VStack(alignment: .leading, spacing: 3) {
                    Text(request.title).font(.title2.bold()).lineLimit(2)
                    Text(request.agent + " · " + (request.project ?? URL(fileURLWithPath:
                        FileManager.default.currentDirectoryPath).lastPathComponent))
                        .foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                }
                Spacer()
            }
            .padding(.horizontal, 22).padding(.vertical, 16)
            .layoutPriority(1)
            Divider()
            ScrollView { fields }
                .onSubmit {
                    if request.missing(in: answers) == nil { finish(.submitted(answers)) }
                }
                .background(Color(nsColor: .controlBackgroundColor))
            Divider()
            HStack {
                let missing = request.missing(in: answers)
                if let missing {
                    Text("Required: " + missing.label).font(.callout)
                        .foregroundStyle(.secondary).lineLimit(2)
                }
                Spacer()
                Button("Cancel") { finish(.cancelled) }.keyboardShortcut(.cancelAction)
                if !request.fields.contains(where: { $0.type == .buttons }) {
                    Button(request.submit ?? "Submit") { finish(.submitted(answers)) }
                        .keyboardShortcut(.defaultAction)
                        .buttonStyle(.borderedProminent)
                        .disabled(missing != nil)
                }
            }
            .controlSize(.large)
            .padding(.vertical, 14).padding(.horizontal, 20)
            .layoutPriority(1)
        }
        .background(Color(nsColor: .windowBackgroundColor))
        .tint(.indigo)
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
    let finish: (Response) -> Void

    private var text: Binding<String> {
        Binding(get: {
            if case .text(let string) = value { return string }
            return ""
        }, set: { value = .text($0) })
    }

    private func choosePath() {
        let picker = NSOpenPanel()
        picker.canChooseDirectories = field.type == .folder
        picker.canChooseFiles = field.type == .file
        picker.message = field.label
        guard let parent = NSApp.keyWindow else { return }
        picker.beginSheetModal(for: parent) { result in
            if result == .OK, let url = picker.url { text.wrappedValue = url.path }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            if field.type != .checkbox {
                Text(field.label + (field.required == true ? " *" : "")).font(.headline)
            }
            control
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder private var control: some View {
        switch field.type {
        case .text:
            TextField(field.placeholder ?? "", text: text)
                .textFieldStyle(.roundedBorder).controlSize(.large)
                .accessibilityLabel(field.label)
        case .textarea:
            TextEditor(text: text)
                .font(.body).padding(5).frame(height: 90)
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(.quaternary))
                .accessibilityLabel(field.label)
        case .radio, .dropdown:
            let picker = Picker(field.label, selection: text) {
                if field.type == .dropdown { Text("Choose…").tag("") }
                ForEach(field.choices, id: \.self) { Text($0).tag($0) }
            }.labelsHidden()
            if field.type == .radio { picker.pickerStyle(.radioGroup) }
            else { picker.pickerStyle(.menu) }
        case .checkbox:
            Toggle(field.label + (field.required == true ? " *" : ""),
                   isOn: Binding(get: { value == .flag(true) }, set: { value = .flag($0) }))
        case .checkboxes:
            ForEach(field.choices, id: \.self) { choice in
                Toggle(choice, isOn: Binding(get: {
                    guard case .list(let list) = value else { return false }
                    return list.contains(choice)
                }, set: { enabled in
                    guard case .list(let list) = value else { return }
                    value = .list(field.choices.filter { $0 == choice ? enabled : list.contains($0) })
                }))
            }
        case .slider:
            if case .number(let number) = value {
                HStack {
                    Slider(value: Binding(get: { number }, set: { value = .number($0) }),
                           in: field.lower...field.upper, step: field.stride)
                        .accessibilityLabel(field.label)
                    Text(number.formatted()).monospacedDigit()
                }
            }
        case .file, .folder:
            HStack {
                Button(field.type == .folder ? "Choose folder…" : "Choose file…", action: choosePath)
                if !text.wrappedValue.isEmpty {
                    Text(text.wrappedValue).lineLimit(1).truncationMode(.middle).help(text.wrappedValue)
                    Button("Clear") { value = .text("") }.buttonStyle(.link)
                }
            }
        case .images:
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 180))], spacing: 10) {
                ForEach(Array(field.choices.enumerated()), id: \.offset) { index, choice in
                    let selected = value == .text(choice)
                    Button {
                        value = .text(choice)
                    } label: {
                        VStack {
                            Image(nsImage: thumbnails[field.images![index]]!)
                                .resizable().scaledToFit().frame(height: 110)
                            Text(choice).fontWeight(.medium)
                        }
                        .padding(8).frame(maxWidth: .infinity)
                        .overlay(RoundedRectangle(cornerRadius: 10)
                            .stroke(selected ? Color.accentColor : Color.secondary.opacity(0.3),
                                    lineWidth: selected ? 2 : 1))
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
        case .buttons:
            ForEach(field.choices, id: \.self) { choice in
                Button {
                    finish(.submitted([field.id: .text(choice)]))
                } label: {
                    Text(choice).frame(maxWidth: .infinity)
                }.controlSize(.large)
            }
        case .section, .label:
            EmptyView()
        }
    }
}

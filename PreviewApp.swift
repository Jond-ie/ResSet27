import SwiftUI
import UIKit

@main
struct DisplayPreviewApp: App {
    var body: some Scene { WindowGroup { Editor() } }
}

struct Display: Codable, Identifiable {
    struct Model: Codable { let name: String; let ids: [String] }
    let width: Int
    let height: Int
    var models: [Model] = []
    var id: String { "\(width) × \(height)" }
    var ratio: Double { Double(height) / Double(width) }
    var names: String { models.map(\.name).joined(separator: ", ") }
    static let catalog: [Display] = {
        guard let url = Bundle.main.url(forResource: "Displays", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let rows = try? JSONDecoder().decode([Display].self, from: data) else { return [] }
        return rows.sorted { $0.width < $1.width }
    }()
}

@MainActor
final class Draft: ObservableObject {
    @Published var w = ""
    @Published var h = ""
    @Published var locked = true
    @Published var search = ""
    @Published var pads = false
    @Published var picker = false
    @Published var about = false
    @Published var reset = false
    @Published var saved: Display?
    @Published var native: Display?
    private var ratio = 1.0
    var value: Display? {
        guard let x = Int(w), let y = Int(h), (320...4096).contains(x), (480...4096).contains(y) else { return nil }
        return Display(width: x, height: y)
    }
    var changed: Bool { value?.id != (saved ?? native)?.id }
    func screen(_ size: CGSize) {
        let x = Int(min(size.width, size.height)), y = Int(max(size.width, size.height))
        guard x > 0, y > 0 else { return }
        let first = native == nil
        let follow = first || (!changed && saved == nil)
        native = Display(width: x, height: y)
        if first, let data = UserDefaults.standard.data(forKey: "preview"),
           let row = try? JSONDecoder().decode(Display.self, from: data) { saved = row }
        if follow, let row = saved ?? native { select(row) }
    }
    func select(_ row: Display) {
        w = String(row.width)
        h = String(row.height)
        ratio = row.ratio
    }
    func edit(_ text: String, width: Bool) {
        let digits = String(text.filter { $0.isASCII && $0.isNumber }.prefix(4))
        if width { w = digits } else { h = digits }
        guard locked, let n = Double(digits), n > 0 else { return }
        if width { h = String(Int((n * ratio).rounded())) }
        else { w = String(Int((n / ratio).rounded())) }
    }
    func save(_ row: Display?) {
        saved = row
        if let row, let data = try? JSONEncoder().encode(row) {
            UserDefaults.standard.set(data, forKey: "preview")
        } else { UserDefaults.standard.removeObject(forKey: "preview") }
        if let current = row ?? native { select(current) }
    }
}

private struct ScreenReader: UIViewRepresentable {
    let update: (CGSize) -> Void
    final class Probe: UIView {
        var report: ((CGSize) -> Void)?
        var previous = CGSize.zero
        override func didMoveToWindow() { super.didMoveToWindow(); setNeedsLayout() }
        override func layoutSubviews() {
            super.layoutSubviews()
            guard let size = window?.windowScene?.screen.nativeBounds.size, previous != size else { return }
            previous = size
            DispatchQueue.main.async { [weak self] in self?.report?(size) }
        }
    }
    func makeUIView(context: Context) -> Probe { let view = Probe(); view.report = update; return view }
    func updateUIView(_ view: Probe, context: Context) {}
}

struct Editor: View {
    @StateObject private var draft = Draft()
    private var model: String {
        var info = utsname()
        uname(&info)
        let machine = withUnsafeBytes(of: &info.machine) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
        let matches = Display.catalog.filter { $0.models.contains { $0.ids.contains(machine) } }
        let row = matches.first { $0.id == draft.native?.id } ?? matches.first
        return row?.models.first { $0.ids.contains(machine) }?.name.components(separatedBy: " (").first ?? UIDevice.current.model
    }
    var body: some View {
        NavigationStack {
            Form {
                Section("Display") {
                    LabeledContent("Device", value: model)
                    LabeledContent("Native", value: draft.native?.id ?? "—")
                    LabeledContent("Saved preview", value: draft.saved?.id ?? "None")
                }.monospacedDigit()
                Section {
                    Button { draft.search = ""; draft.picker = true } label: {
                        LabeledContent("Preset", value: preset)
                    }
                    field("Width", true)
                    field("Height", false)
                    Toggle("Lock Aspect Ratio", isOn: $draft.locked)
                        .onChange(of: draft.locked) { _, on in
                            if on, let row = draft.value { draft.select(row) }
                        }.disabled(draft.value == nil && !draft.locked)
                } header: {
                    HStack {
                        Text("Pixels")
                        Spacer()
                        if draft.changed { Text("Unsaved changes").textCase(nil) }
                    }
                } footer: {
                    if let row = draft.value, let native = draft.native {
                        if abs(row.ratio / native.ratio - 1) > 0.005 {
                            Text("The aspect ratio differs from this display.").foregroundStyle(.primary)
                        }
                    } else { Text("Width 320–4096 px · Height 480–4096 px") }
                }
                Section {
                    Button("Save Preview") { draft.save(draft.value) }
                        .disabled(!draft.changed || draft.value == nil)
                    Button("Reset to Native", role: .destructive) { draft.reset = true }
                        .disabled(!draft.changed && draft.saved == nil)
                } footer: { Text("Saved on this device for preview only. The display resolution stays the same.") }
            }
            .background(ScreenReader(update: draft.screen))
            .navigationTitle("ResSet 27")
            .navigationBarTitleDisplayMode(.inline)
            .scrollDismissesKeyboard(.interactively)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { draft.about = true } label: { Label("About", systemImage: "info.circle") }
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") { UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil) }
                }
            }
            .confirmationDialog("Clear the saved preview and discard edits?", isPresented: $draft.reset, titleVisibility: .visible) {
                Button("Reset to Native", role: .destructive) { draft.save(nil) }
            }
            .sheet(isPresented: $draft.picker) { Library(draft: draft) }
            .sheet(isPresented: $draft.about) {
                NavigationStack {
                    Form {
                        LabeledContent("Version", value: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "—")
                        Link("Jond_ie on GitHub", destination: URL(string: "https://github.com/Jond-ie")!)
                        Section("Display data") {
                            Link("DeviceKit", destination: URL(string: "https://github.com/devicekit/DeviceKit")!)
                            Link("iOS Resolution", destination: URL(string: "https://www.ios-resolution.com/")!)
                        }
                    }.navigationTitle("About").navigationBarTitleDisplayMode(.inline)
                        .toolbar { Button("Done") { draft.about = false } }
                }.presentationDetents([.medium, .large])
            }
        }
    }
    private var preset: String {
        guard let value = draft.value else { return "Custom" }
        if value.id == draft.native?.id { return "Native" }
        return Display.catalog.contains { $0.id == value.id } ? value.id : "Custom"
    }
    private func field(_ name: String, _ width: Bool) -> some View {
        LabeledContent(name) {
            TextField(name, text: Binding(get: { width ? draft.w : draft.h }, set: { draft.edit($0, width: width) }))
                .keyboardType(.numberPad).multilineTextAlignment(.trailing).monospacedDigit()
                .accessibilityLabel(name + " in pixels")
        }
    }
}

struct Library: View {
    @ObservedObject var draft: Draft
    var body: some View {
        NavigationStack {
            List {
                if let native = draft.native {
                    let current = Display.catalog.first { $0.id == native.id } ?? native
                    let others = Display.catalog.filter { $0.id != native.id && matches($0) }
                    let similar = others.filter { abs($0.ratio / native.ratio - 1) <= 0.005 }
                    let rest = others.filter { abs($0.ratio / native.ratio - 1) > 0.005 }
                    let pads = rest.filter { $0.names.hasPrefix("iPad") }
                    if matches(current) || "This Device Native".localizedCaseInsensitiveContains(draft.search) {
                        group("This Device", [current])
                    } else if others.isEmpty { ContentUnavailableView.search(text: draft.search) }
                    group("Similar Aspect Ratio", similar)
                    group("Other iPhones", rest.filter { $0.names.hasPrefix("iPhone") })
                    if !pads.isEmpty {
                        if draft.search.isEmpty {
                            DisclosureGroup("iPads", isExpanded: $draft.pads) { rows(pads) }
                        } else { group("iPads", pads) }
                    }
                    if draft.search.isEmpty {
                        Button("Custom Dimensions") { draft.locked = false; draft.picker = false }
                    }
                }
            }
            .searchable(text: $draft.search, prompt: "Model or dimensions")
            .navigationTitle("Presets").navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Done") { draft.picker = false } }
        }
    }
    private func matches(_ row: Display) -> Bool {
        func normalize(_ s: String) -> String { s.lowercased().replacingOccurrences(of: "×", with: "x").replacingOccurrences(of: " ", with: "") }
        return draft.search.isEmpty || normalize(row.names + " " + row.id).contains(normalize(draft.search))
    }
    @ViewBuilder private func group(_ title: String, _ items: [Display]) -> some View {
        if !items.isEmpty { Section(title) { rows(items) } }
    }
    private func rows(_ items: [Display]) -> some View {
        ForEach(items) { row in
            let selected = row.id == draft.value?.id
            Button {
                draft.select(row)
                UISelectionFeedbackGenerator().selectionChanged()
                draft.picker = false
            } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(row.id).monospacedDigit()
                        if !row.names.isEmpty { Text(row.names).font(.subheadline).foregroundStyle(.secondary) }
                    }
                    Spacer()
                    if selected { Image(systemName: "checkmark").foregroundStyle(.tint) }
                }.contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityAddTraits(selected ? .isSelected : [])
        }
    }
}

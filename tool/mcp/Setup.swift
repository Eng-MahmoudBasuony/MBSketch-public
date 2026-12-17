import AppKit

let app = NSApplication.shared
app.setActivationPolicy(.regular)
let arabic = Locale.preferredLanguages.first?.hasPrefix("ar") == true
let clients = ["Codex", "Claude", "Cursor"]
func text(_ english: String, _ arabicText: String) -> String {
    arabic ? arabicText : english
}

func alert(_ title: String, _ message: String) -> NSAlert {
    let panel = NSAlert()
    panel.messageText = title
    panel.informativeText = message
    panel.icon = NSImage(systemSymbolName: "link.circle.fill", accessibilityDescription: nil)
    return panel
}

func runSetup(_ argument: String) -> Data {
    guard let script = Bundle.main.url(forResource: "setup", withExtension: "py") else {
        return Data()
    }
    let task = Process()
    let output = Pipe()
    task.executableURL = URL(fileURLWithPath: "/usr/bin/python3")
    task.arguments = ["-I", "-B", script.path, argument]
    task.standardOutput = output
    task.standardError = FileHandle.nullDevice
    do {
        try task.run()
        while task.isRunning {
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.05))
        }
        return output.fileHandleForReading.readDataToEndOfFile()
    } catch {
        return Data()
    }
}

func withProgress<T>(_ title: String, work: () -> T) -> T {
    let window = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 330, height: 84),
                         styleMask: [.titled], backing: .buffered, defer: false)
    window.title = "MBSketch MCP"
    let spinner = NSProgressIndicator()
    spinner.style = .spinning
    spinner.startAnimation(nil)
    let row = NSStackView(views: [spinner, NSTextField(labelWithString: title)])
    row.orientation = .horizontal
    row.spacing = 14
    row.frame = window.contentLayoutRect.insetBy(dx: 20, dy: 18)
    window.contentView?.addSubview(row)
    window.center()
    window.makeKeyAndOrderFront(nil)
    defer { window.orderOut(nil) }
    return work()
}

func label(_ state: String) -> String {
    switch state {
    case "install": return text("Install", "تثبيت")
    case "update": return text("Update", "تحديث")
    case "ready": return text("Up to date", "محدّث")
    case "installed": return text("Installed", "تم التثبيت")
    case "updated": return text("Updated", "تم التحديث")
    case "conflict": return text("Check settings", "راجع الإعدادات")
    default: return text("Unavailable", "غير متاح")
    }
}

func guide(_ state: String) -> String {
    switch state {
    case "conflict":
        return text("Check the existing mbsketch entry in the assistant’s MCP settings. It was left unchanged.",
                    "راجع تسجيل mbsketch في إعدادات MCP للمساعد. احتفظنا بالإعدادات الحالية.")
    case "ready":
        return text("In MBSketch, open Tools → MCP server, choose this assistant and connect.",
                    "في MBSketch افتح الأدوات ← خادم MCP، واختار نفس المساعد واضغط اتصال.")
    case "installed", "updated":
        return text("Restart the assistant once. ", "أعد تشغيل المساعد مرة واحدة. ") + guide("ready")
    default:
        return text("Check the desktop assistant, file permissions and Apple developer tools.",
                    "تأكد من تثبيت المساعد وأدوات مطوري Apple وراجع صلاحيات الملفات.")
    }
}

app.activate(ignoringOtherApps: true)
let states = withProgress(text("Checking assistants…", "جاري فحص المساعدين…")) {
    (try? JSONDecoder().decode([String: String].self, from: runSetup("--status"))) ?? [:]
}
let prompt = alert("MBSketch MCP", text(
    "Choose an assistant. Project access stays off until you connect in MBSketch.",
    "اختر المساعد. مشاركة المشروع بتبدأ لما تضغط اتصال داخل MBSketch."))
let updates = clients.filter { states[$0.lowercased()] == "update" }
for name in clients {
    let state = states[name.lowercased()] ?? "unavailable"
    prompt.addButton(withTitle: name + "  ·  " + label(state)).keyEquivalent = ""
}
if updates.count > 1 {
    prompt.addButton(withTitle: text("Update all", "تحديث الكل"))
}
prompt.addButton(withTitle: text("Close", "إغلاق")).keyEquivalent = "\u{1b}"
let index = prompt.runModal().rawValue - NSApplication.ModalResponse.alertFirstButtonReturn.rawValue
let selected: [String]
if clients.indices.contains(index) {
    selected = [clients[index]]
} else if index == clients.count && updates.count > 1 {
    selected = updates
} else {
    exit(0)
}
func apply(_ client: String) -> String {
    let name = client.lowercased()
    let state = states[name] ?? "unavailable"
    guard state == "install" || state == "update" else { return state }
    let action = state == "update" ? "--update-" + name : name
    return String(decoding: runSetup(action), as: UTF8.self)
        .trimmingCharacters(in: .whitespacesAndNewlines)
}
if selected.count > 1 {
    let results = withProgress(text("Updating assistants…", "جاري تحديث المساعدين…")) {
        selected.map { ($0, apply($0)) }
    }
    let summary = results.map { $0.0 + " · " + label($0.1) }.joined(separator: "\n")
    var notes = [String]()
    for (_, state) in results where !notes.contains(guide(state)) { notes.append(guide(state)) }
    alert("MBSketch MCP", ([summary] + notes).joined(separator: "\n\n")).runModal()
} else if let client = selected.first {
    let state = withProgress(client) { apply(client) }
    alert(client + " · " + label(state), guide(state)).runModal()
}

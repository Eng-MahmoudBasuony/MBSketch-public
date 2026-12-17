import AppKit

let app = NSApplication.shared
app.setActivationPolicy(.regular)
let arabic = Locale.preferredLanguages.first?.hasPrefix("ar") == true
let prompt = NSAlert()
prompt.messageText = arabic ? "اختار المساعد لربطه بـ MBSketch" : "Connect MBSketch to an assistant"
let clients = ["Codex", "Claude", "Cursor"]
for name in clients { prompt.addButton(withTitle: name) }
prompt.addButton(withTitle: arabic ? "إلغاء" : "Cancel").keyEquivalent = "\u{1b}"
app.activate(ignoringOtherApps: true)
let index = prompt.runModal().rawValue - NSApplication.ModalResponse.alertFirstButtonReturn.rawValue
guard clients.indices.contains(index) else { exit(0) }
let client = clients[index]
func inform(_ en: String, _ ar: String) {
    app.activate(ignoringOtherApps: true)
    let alert = NSAlert()
    alert.messageText = "MBSketch · \(client)"
    alert.informativeText = arabic ? ar : en
    alert.runModal()
}

do {
    let task = Process()
    task.executableURL = URL(fileURLWithPath: "/usr/bin/python3")
    task.arguments = ["-I", Bundle.main.url(forResource: "setup", withExtension: "py")!.path, client.lowercased()]
    try task.run()
    task.waitUntilExit()
    if task.terminationStatus != 0 { throw CocoaError(.executableRuntimeMismatch) }
    inform("Setup complete. Open a project in MBSketch and choose Tools → MCP server → \(client) → Connect. Restart \(client) to load the tools.",
           "تم الإعداد. افتح مشروعًا في MBSketch واختر أدوات ثم خادم MCP ثم \(client) ثم اتصل الآن. أعد تشغيل المساعد لتحميل الأدوات.")
} catch {
    inform("Setup failed. Check \(client), Apple developer tools and any existing mbsketch entry in the assistant settings.",
           "تعذر الإعداد. تحقق من تثبيت \(client) وأدوات مطوري Apple ومن إعدادات mbsketch الموجودة في إعدادات المساعد.")
}

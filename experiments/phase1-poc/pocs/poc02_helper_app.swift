// POC 02 helper — a tiny receiver app. Launched through NSWorkspace.open(_:withApplicationAt:)
// it records the file URLs macOS hands to it, proving file delivery to a target application.
import AppKit

final class HelperDelegate: NSObject, NSApplicationDelegate {
    func application(_ application: NSApplication, open urls: [URL]) {
        let out = ProcessInfo.processInfo.environment["POC02_OUT"] ?? "/tmp/poc02_received.txt"
        let line = urls.map { $0.path }.joined(separator: "\n")
        let existing = (try? String(contentsOfFile: out, encoding: .utf8)) ?? ""
        try? (existing + line + "\n").write(toFile: out, atomically: true, encoding: .utf8)
        if ProcessInfo.processInfo.environment["POC02_QUIT"] == "1" {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { NSApp.terminate(nil) }
        }
    }
}

let args = CommandLine.arguments
if args.contains("--read-pasteboard") {
    // Cross-process pasteboard read: the harness put a file URL on the general pasteboard.
    let pb = NSPasteboard.general
    let urls = (pb.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL]) ?? []
    let out = ProcessInfo.processInfo.environment["POC02_OUT"] ?? "/tmp/poc02_pasteboard.txt"
    try? ("pasteboard file URLs: " + urls.map { $0.path }.joined(separator: ", ") + "\n").write(toFile: out, atomically: true, encoding: .utf8)
    exit(0)
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let delegate = HelperDelegate()
app.delegate = delegate
app.run()

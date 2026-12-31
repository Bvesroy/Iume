// POC 07 — Menu bar: what third-party apps can do with public NSStatusItem APIs.
// Creates a status item on the user's menu bar for ~2.5 s, measures whether inflating
// its length pushes other apps' status items off-screen (the "separator" technique),
// then removes the item.
import AppKit
import CoreGraphics

let resultsDir = URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent("results")
try? FileManager.default.createDirectory(at: resultsDir, withIntermediateDirectories: true)
var logLines: [String] = []
func log(_ s: String) { print(s); logLines.append(s) }

log("== POC 07 menu bar API restrictions ==")
log("macOS \(ProcessInfo.processInfo.operatingSystemVersionString)")

struct BarWindow { let owner: String; let layer: Int; let frame: CGRect; let number: UInt32; let pid: Int32 }
func statusItemWindows() -> [BarWindow] {
    let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? []
    var out: [BarWindow] = []
    for e in list {
        guard let layer = e[kCGWindowLayer as String] as? Int, layer >= 20, layer <= 30,
              let owner = e[kCGWindowOwnerName as String] as? String,
              let pid = e[kCGWindowOwnerPID as String] as? Int32,
              let num = e[kCGWindowNumber as String] as? UInt32,
              let bd = e[kCGWindowBounds as String] as? NSDictionary,
              let b = CGRect(dictionaryRepresentation: bd) else { continue }
        out.append(BarWindow(owner: owner, layer: layer, frame: b, number: num, pid: pid))
    }
    return out.sorted { $0.frame.minX < $1.frame.minX }
}
func snapshot(_ tag: String) -> [BarWindow] {
    let ws = statusItemWindows()
    log("\(tag): \(ws.count) status/menu windows")
    for w in ws { log(String(format: "   layer=%d owner=%@ pid=%d x=%.0f w=%.0f %@", w.layer, w.owner, w.pid, w.frame.minX, w.frame.width, w.owner == "Window Server" ? "(menu bar)" : "")) }
    return ws
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)

let before = snapshot("BEFORE adding our status item")

let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
item.button?.title = "POC7"
log("NSStatusBar.system.thickness=\(NSStatusBar.system.thickness)")
DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
    log("own status item button window frame: \(item.button?.window?.frame.debugDescription ?? "nil") visible=\(item.isVisible) autosaveName='\(item.autosaveName ?? "")'")
    let after = snapshot("WITH our status item (normal length \(item.length))")
    let othersBefore = before.filter { $0.owner != "Window Server" }.map { "\($0.owner)@\(Int($0.frame.minX))" }
    let othersAfter = after.filter { $0.owner != "Window Server" && $0.owner != "POC07" && $0.owner != ProcessInfo.processInfo.processName }.map { "\($0.owner)@\(Int($0.frame.minX))" }
    log("other apps' status item x positions: before=\(othersBefore) after=\(othersAfter)")

    // Inflate our own NSStatusItem length: does macOS reflow the bar (legacy separator trick)?
    item.length = 3000
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
        let inflated = snapshot("AFTER inflating our status item to length=3000")
        let shifted = inflated.filter { w in before.contains(where: { $0.owner == w.owner && $0.number == w.number && $0.frame.minX != w.frame.minX }) }
        log("status windows shifted by inflation: \(shifted.map { "\($0.owner):\(Int($0.frame.minX))" })")
        log("on-screen status windows after inflation: \(inflated.filter { $0.owner != "Window Server" }.count) (was \(before.filter { $0.owner != "Window Server" }.count))")
        item.length = NSStatusItem.variableLength
        NSStatusBar.system.removeStatusItem(item)
        log("removed our status item (isVisible API only controls our own item; NSStatusItem docs: 'visible in the status bar even if it is obscured by the application menu')")
        try? logLines.joined(separator: "\n").write(to: resultsDir.appendingPathComponent("poc07_menu_bar.txt"), atomically: true, encoding: .utf8)
        NSApp.terminate(nil)
    }
}
app.run()

// POC 01 — Window enumeration and activation (public APIs only)
// Run from a GUI session (unconfined). Reports which public APIs work and which
// require TCC permissions (Accessibility / Screen Recording).
import Foundation
import CoreGraphics
import AppKit
import ApplicationServices
import ScreenCaptureKit

let resultsDir = URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent("results")
let outLines = NSMutableString()
func log(_ s: String) { print(s); outLines.append(s + "\n") }

log("== POC 01 window enumeration & activation ==")
log("macOS: \(ProcessInfo.processInfo.operatingSystemVersionString)")
let axTrusted = AXIsProcessTrusted()
let scr = CGPreflightScreenCaptureAccess()
let post = CGPreflightPostEventAccess()
let listen = CGPreflightListenEventAccess()
log("AXIsProcessTrusted=\(axTrusted) CGPreflightScreenCaptureAccess=\(scr) CGPreflightPostEventAccess=\(post) CGPreflightListenEventAccess=\(listen)")
log("bundleId=\(Bundle.main.bundleIdentifier ?? "nil") pid=\(getpid())")

// --- 1. CGWindowListCopyWindowInfo (CoreGraphics, public) ---
let onScreen = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
let all = CGWindowListCopyWindowInfo([.optionAll], kCGNullWindowID) as? [[String: Any]] ?? []
var byLayer: [Int: Int] = [:]
for e in all { byLayer[(e[kCGWindowLayer as String] as? Int) ?? -999, default: 0] += 1 }
log("CGWindowListCopyWindowInfo: onScreen=\(onScreen.count) all=\(all.count)")
log("layer histogram (all): \(byLayer.sorted { $0.key < $1.key }.map { "\($0.key):\($0.value)" }.joined(separator: " "))")

struct Win: Codable { let pid: Int32; let owner: String; let number: UInt32; let layer: Int; let x: Double; let y: Double; let w: Double; let h: Double; let alpha: Double; let title: String?; let onScreen: Bool }
var wins: [Win] = []
let onScreenNumbers = Set(onScreen.compactMap { $0[kCGWindowNumber as String] as? UInt32 })
for e in all {
    guard let pid = e[kCGWindowOwnerPID as String] as? Int32,
          let owner = e[kCGWindowOwnerName as String] as? String,
          let num = e[kCGWindowNumber as String] as? UInt32,
          let layer = e[kCGWindowLayer as String] as? Int,
          let bd = e[kCGWindowBounds as String] as? NSDictionary,
          let b = CGRect(dictionaryRepresentation: bd) else { continue }
    wins.append(Win(pid: pid, owner: owner, number: num, layer: layer, x: Double(b.minX), y: Double(b.minY), w: Double(b.width), h: Double(b.height), alpha: (e[kCGWindowAlpha as String] as? Double) ?? 1, title: e[kCGWindowName as String] as? String, onScreen: onScreenNumbers.contains(num)))
}
let layer0 = wins.filter { $0.layer == 0 }
let owners = Dictionary(grouping: layer0, by: { $0.owner }).mapValues { $0.count }
log("layer-0 windows: \(layer0.count) across \(owners.count) owners")
log("top owners: \(owners.sorted { $0.value > $1.value }.prefix(8).map { "\($0.key)×\($0.value)" }.joined(separator: ", "))")
log("kCGWindowName present without Screen Recording: \(wins.filter { $0.title != nil }.count)/\(wins.count)")

// --- 2. NSWorkspace application inventory ---
let apps = NSWorkspace.shared.runningApplications.filter { $0.activationPolicy == .regular }
log("NSWorkspace regular apps: \(apps.count) -> \(apps.prefix(12).map { $0.localizedName ?? "?" }.joined(separator: ", "))")
let front = NSWorkspace.shared.frontmostApplication
log("frontmost: \(front?.localizedName ?? "nil") pid=\(front?.processIdentifier ?? 0)")

// --- 3. Accessibility enumeration (requires AXIsProcessTrusted) ---
func copyAttr(_ el: AXUIElement, _ attr: String) -> AnyObject? {
    var ref: AnyObject?
    return AXUIElementCopyAttributeValue(el, attr as CFString, &ref) == .success ? ref : nil
}
if axTrusted {
    var axFound = 0
    for app in apps.prefix(3) {
        let axApp = AXUIElementCreateApplication(app.processIdentifier)
        if let list = copyAttr(axApp, kAXWindowsAttribute as String) as? [AXUIElement] {
            for w in list {
                let title = (copyAttr(w, kAXTitleAttribute as String) as? String) ?? ""
                axFound += 1
                log("AX window app=\(app.localizedName ?? "?") title=\(title)")
            }
        }
    }
    log("AX windows read: \(axFound)")
} else {
    log("AX enumeration skipped: process not Accessibility-trusted (AX APIs return error -25211 apiDisabled)")
}

// --- 4. Activation test (NSRunningApplication.activate, no TCC needed) ---
// Activate Finder (never opens a new window), confirm the change, then restore the previous app.
if let finder = NSWorkspace.shared.runningApplications.first(where: { $0.bundleIdentifier == "com.apple.finder" && $0.activationPolicy == .regular }) {
    let before = NSWorkspace.shared.frontmostApplication?.localizedName ?? "nil"
    let ok = finder.activate(options: [])
    var changed = false
    for _ in 0..<20 {
        usleep(50_000)
        if NSWorkspace.shared.frontmostApplication?.bundleIdentifier == "com.apple.finder" { changed = true; break }
    }
    log("activate(Finder) returned=\(ok) frontmostBefore=\(before) frontmostAfter=\(NSWorkspace.shared.frontmostApplication?.localizedName ?? "nil") changed=\(changed)")
    if let f = front, f.bundleIdentifier != "com.apple.finder" { _ = f.activate(options: []) }
} else {
    log("Finder activation test skipped: no regular Finder instance")
}

// --- 5. ScreenCaptureKit shareable content (requires Screen Recording) ---
// SCShareableContent throws when the process lacks Screen Recording permission. In this CLI
// harness CGPreflightScreenCaptureAccess() was false, so the call was skipped rather than
// triggering a TCC prompt for the parent terminal app.
log("ScreenCaptureKit SCShareableContent: requires Screen Recording permission (CGPreflightScreenCaptureAccess=\(scr)); call not exercised in this harness")

// --- write JSON results ---
try? FileManager.default.createDirectory(at: resultsDir, withIntermediateDirectories: true)
let enc = JSONEncoder(); enc.outputFormatting = [.prettyPrinted, .sortedKeys]
let payload: [String: Any] = [:]
_ = payload
if let data = try? enc.encode(wins) { try? data.write(to: resultsDir.appendingPathComponent("poc01_windows.json")) }
try? (outLines as String).write(to: resultsDir.appendingPathComponent("poc01_window_enumeration.txt"), atomically: true, encoding: .utf8)
log("wrote results/poc01_window_enumeration.txt and poc01_windows.json")

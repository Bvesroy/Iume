// POC 02 — File delivery to a target application; pasteboard route; synthetic event rights
import Foundation
import AppKit
import CoreGraphics

let resultsDir = URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent("results")
try? FileManager.default.createDirectory(at: resultsDir, withIntermediateDirectories: true)
var logLines: [String] = []
func log(_ s: String) { print(s); logLines.append(s) }

log("== POC 02 file delivery to a target application ==")
log("CGPreflightPostEventAccess=\(CGPreflightPostEventAccess()) CGPreflightListenEventAccess=\(CGPreflightListenEventAccess())")

let work = FileManager.default.temporaryDirectory.appendingPathComponent("iume-poc02-\(UUID().uuidString)")
try FileManager.default.createDirectory(at: work, withIntermediateDirectories: true)
let fileURL = work.appendingPathComponent("deliver-me.txt")
try "hello from POC 02\n".write(to: fileURL, atomically: true, encoding: .utf8)

// Build dir passed as arg 1: contains POC02Helper.app
let buildDir = URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "build")
let helperApp = buildDir.appendingPathComponent("POC02Helper.app")
let helperForPasteboard = helperApp.appendingPathComponent("Contents/MacOS/POC02Helper")

// --- 1. NSWorkspace.open(_:withApplicationAt:configuration:) — no TCC permission needed ---
let received = work.appendingPathComponent("received.txt")
let sem = DispatchSemaphore(value: 0)
var openError: String?
setenv("POC02_OUT", received.path, 1)
setenv("POC02_QUIT", "1", 1)
let cfg = NSWorkspace.OpenConfiguration()
cfg.activates = false
cfg.addsToRecentItems = false
let t0 = Date()
NSWorkspace.shared.open([fileURL], withApplicationAt: helperApp, configuration: cfg) { app, error in
    if let error { openError = error.localizedDescription; log("open completion error: \(error.localizedDescription)") }
    else { log("open completed: launched=\(app?.bundleIdentifier ?? "?") pid=\(app?.processIdentifier ?? 0) after \(String(format: "%.0f", Date().timeIntervalSince(t0) * 1000)) ms") }
    sem.signal()
}
_ = sem.wait(timeout: .now() + 15)
// wait for the helper to record the URL
var got: String? = nil
for _ in 0..<50 {
    got = try? String(contentsOf: received, encoding: .utf8)
    if got?.contains("deliver-me.txt") == true { break }
    usleep(100_000)
}
log("helper received file URL via NSWorkspace.open: \(got?.contains("deliver-me.txt") == true ? "YES" : "NO") (\(got?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "nil")) error=\(openError ?? "none")")

// --- 2. Pasteboard route: put a file URL on NSPasteboard.general, second process reads it ---
let pb = NSPasteboard.general
pb.clearContents()
_ = pb.writeObjects([fileURL as NSURL])
let pboardOut = work.appendingPathComponent("pboard.txt")
setenv("POC02_OUT", pboardOut.path, 1)
let p = Process(); p.executableURL = helperForPasteboard; p.arguments = ["--read-pasteboard"]
try? p.run(); p.waitUntilExit()
let pboardResult = (try? String(contentsOf: pboardOut, encoding: .utf8))?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "nil"
log("cross-process pasteboard read: \(pboardResult)")

// --- 3. Synthetic event rights: warp + post a mouse move and read the cursor back ---
let before = CGEvent(source: nil)?.location ?? .zero
let target = CGPoint(x: before.x + 12, y: before.y + 4)
CGWarpMouseCursorPosition(target)
let afterWarp = CGEvent(source: nil)?.location ?? .zero
let moveEvent = CGEvent(mouseEventSource: nil, mouseType: .mouseMoved, mouseCursorPosition: CGPoint(x: target.x + 8, y: target.y), mouseButton: .left)
moveEvent?.post(tap: .cghidEventTap)
usleep(120_000)
let afterPost = CGEvent(source: nil)?.location ?? .zero
log("CGWarpMouseCursorPosition moved cursor: \(afterWarp != before) posted-move applied: \(afterPost != afterWarp) (post access=\(CGPreflightPostEventAccess()))")
CGWarpMouseCursorPosition(before)

// --- 4. Check NSRunningApplication activation to a target app as the "bring window forward" step ---
if let helperRunning = NSWorkspace.shared.runningApplications.first(where: { $0.bundleIdentifier == "com.iume.poc02helper" }) {
    let ok = helperRunning.activate(options: [])
    log("NSRunningApplication.activate(target helper) returned=\(ok)")
} else {
    log("helper app not running anymore — activation step skipped")
}

// Cleanup: restore pasteboard to empty string (avoid leaving a stale file promise)
pb.clearContents()
try? FileManager.default.removeItem(at: work)
try? logLines.joined(separator: "\n").write(to: resultsDir.appendingPathComponent("poc02_file_delivery.txt"), atomically: true, encoding: .utf8)

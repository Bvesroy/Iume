// POC 10 — Trigger and hover monitoring: double-tap Option detection, global monitors, event tap
import Foundation
import AppKit
import CoreGraphics

let resultsDir = URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent("results")
try? FileManager.default.createDirectory(at: resultsDir, withIntermediateDirectories: true)
var logLines: [String] = []
func log(_ s: String) { print(s); logLines.append(s) }

log("== POC 10 trigger & hover monitoring ==")
log("CGPreflightListenEventAccess=\(CGPreflightListenEventAccess()) CGPreflightPostEventAccess=\(CGPreflightPostEventAccess()) AXIsProcessTrusted=\(AXIsProcessTrusted())")

// --- 1. Pure double-tap modifier detector (Option = .option flag) ---
struct TapDetector {
    var lastDown: TimeInterval?
    var maxGap: TimeInterval = 0.35
    var armUpRequired = true
    mutating func flagsChanged(flags: CGEventFlags, time: TimeInterval) -> Bool {
        let isDown = flags.contains(.maskAlternate)
        defer { lastDown = isDown ? time : lastDown }
        if isDown {
            if let t = lastDown, time - t <= maxGap { lastDown = nil; return true } // second press within window
            return false
        } else {
            return false
        }
    }
}
var det = TapDetector()
let t = 100.0
let r1 = det.flagsChanged(flags: [.maskAlternate], time: t)            // press 1
let r2 = det.flagsChanged(flags: [], time: t + 0.08)                    // release
let r3 = det.flagsChanged(flags: [.maskAlternate], time: t + 0.20)      // press 2 -> double-tap
let r4 = det.flagsChanged(flags: [], time: t + 0.28)
var det2 = TapDetector()
_ = det2.flagsChanged(flags: [.maskAlternate], time: t)
_ = det2.flagsChanged(flags: [], time: t + 0.08)
let slow = det2.flagsChanged(flags: [.maskAlternate], time: t + 0.90)   // too slow
log("double-tap option detector: press1=\(r1) second=\(r3) slowSecond=\(slow) (expected false,true,false)")

// --- 2. Global monitor (NSEvent) for mouseMoved + flagsChanged ---
var monitorEvents = 0
let monitor = NSEvent.addGlobalMonitorForEvents(matching: [.mouseMoved, .flagsChanged, .leftMouseDown]) { _ in monitorEvents += 1 }
log("NSEvent.addGlobalMonitorForEvents returned: \(monitor == nil ? "nil (not permitted)" : "an active monitor")")

// --- 3. CGEvent tap (listen-only) — the mechanism Iume already uses for scroll interception ---
var tapOK = false
var tapCreated: CFMachPort?
let mask: CGEventMask = (1 << CGEventType.flagsChanged.rawValue) | (1 << CGEventType.mouseMoved.rawValue)
if let tap = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap, options: .listenOnly, eventsOfInterest: mask, callback: { _, _, event, _ in
    _ = event
    return Unmanaged.passUnretained(event)
}, userInfo: nil) {
    tapCreated = tap
    tapOK = true
    let src = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
    CFRunLoopAddSource(CFRunLoopGetCurrent(), src, .commonModes)
    CGEvent.tapEnable(tap: tap, enable: true)
}
log("CGEvent.tapCreate(listenOnly, flagsChanged|mouseMoved): \(tapOK ? "created" : "nil (needs Accessibility/Input Monitoring)")")

// Run the run loop for 2 seconds so monitors/taps can deliver anything that happens.
RunLoop.current.run(until: Date().addingTimeInterval(2.0))
if let tap = tapCreated { CGEvent.tapEnable(tap: tap, enable: false) }
if let m = monitor { NSEvent.removeMonitor(m) }
log("events observed during 2 s run: monitor=\(monitorEvents)")

// --- 4. Hover timing primitives available without any permission ---
let mouse = NSEvent.mouseLocation
log("NSEvent.mouseLocation (no permission): \(mouse)")
let screens = NSScreen.screens.map { "\($0.frame.width)x\($0.frame.height)@\($0.backingScaleFactor)" }
log("NSScreen.screens: \(screens)")

try? logLines.joined(separator: "\n").write(to: resultsDir.appendingPathComponent("poc10_trigger_monitor.txt"), atomically: true, encoding: .utf8)

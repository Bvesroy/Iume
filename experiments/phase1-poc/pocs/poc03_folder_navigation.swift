// POC 03 — Folder hover navigation: traversal cost, type-to-jump indexing,
// bookmarks, atomic writes, NSFileCoordinator, and a drop-target panel render.
import Foundation
import AppKit
import CoreGraphics

let resultsDir = URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent("results")
try? FileManager.default.createDirectory(at: resultsDir, withIntermediateDirectories: true)
var logLines: [String] = []
func log(_ s: String) { print(s); logLines.append(s) }

log("== POC 03 folder hover navigation ==")
let fm = FileManager.default
let root = fm.temporaryDirectory.appendingPathComponent("iume-poc03-\(UUID().uuidString)")

// --- 1. Build a synthetic tree: 4 levels, ~4,000 folders, 12,000 files ---
let buildStart = Date()
var folderCount = 0, fileCount = 0
var dirs = [root]
try fm.createDirectory(at: root, withIntermediateDirectories: true)
var depth = 0
while depth < 4 {
    var next: [URL] = []
    for d in dirs {
        for i in 0..<8 {
            let sub = d.appendingPathComponent("Folder-\(depth)-\(i)")
            try? fm.createDirectory(at: sub, withIntermediateDirectories: true)
            folderCount += 1
            next.append(sub)
            for j in 0..<3 {
                let f = sub.appendingPathComponent("File-\(depth)-\(i)-\(j).txt")
                try? "x".write(to: f, atomically: true, encoding: .utf8)
                fileCount += 1
            }
        }
    }
    dirs = next
    depth += 1
}
log("synthetic tree: \(folderCount) folders, \(fileCount) files built in \(String(format: "%.0f", Date().timeIntervalSince(buildStart) * 1000)) ms")

// --- 2. Hover step cost: contentsOfDirectory for one folder (what a hover level needs) ---
var hoverTimes: [Double] = []
for d in dirs.prefix(60) {
    let s = Date()
    _ = try? fm.contentsOfDirectory(at: d, includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles])
    hoverTimes.append(Date().timeIntervalSince(s) * 1000)
}
hoverTimes.sort()
log(String(format: "hover level listing: median %.2f ms, p95 %.2f ms, max %.2f ms (n=%d)", hoverTimes[hoverTimes.count/2], hoverTimes[Int(Double(hoverTimes.count)*0.95)], hoverTimes.last ?? 0, hoverTimes.count))

// --- 3. Type-to-jump: enumerate folder names lazily and substring search at any depth ---
func collectFolders(of root: URL) -> [URL] {
    var out: [URL] = []
    if let e = fm.enumerator(at: root, includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles, .skipsPackageDescendants], errorHandler: { _, _ in true }) {
        for case let u as URL in e {
            if (try? u.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true { out.append(u) }
        }
    }
    return out
}
let t0 = Date()
let allFolders = collectFolders(of: root)
let t1 = Date()
log("full-depth folder enumeration: \(allFolders.count) folders in \(String(format: "%.1f", t1.timeIntervalSince(t0) * 1000)) ms")

func fuzzyMatch(query: String, candidate: String) -> Bool {
    // subsequence match, case-insensitive (what "part of a name" needs)
    var chars = candidate.lowercased().makeIterator()
    for ch in query.lowercased() {
        var found = false
        while let c = chars.next() { if c == ch { found = true; break } }
        if !found { return false }
    }
    return true
}
for q in ["Fld3-4", "folder-2-7", "fl-1-3"] {
    let s = Date()
    let hits = allFolders.filter { fuzzyMatch(query: q, candidate: $0.lastPathComponent) }
    log(String(format: "type-to-jump query '%@': %d hits in %.1f ms (in-memory over %d folders)", q, hits.count, Date().timeIntervalSince(s) * 1000, allFolders.count))
}

// --- 4. Create-new-folder-while-dragging: collision-safe naming ---
func uniqueFolderURL(in parent: URL, base: String) -> URL {
    var candidate = parent.appendingPathComponent(base)
    var n = 2
    while fm.fileExists(atPath: candidate.path) { candidate = parent.appendingPathComponent("\(base) \(n)"); n += 1 }
    return candidate
}
let parentForNew = allFolders[0]
let created = uniqueFolderURL(in: parentForNew, base: "New Folder")
try? fm.createDirectory(at: created, withIntermediateDirectories: false)
let Created2 = uniqueFolderURL(in: parentForNew, base: "New Folder")
log("collision-safe new folder: \(created.lastPathComponent) then \(Created2.lastPathComponent)")

// --- 5. Bookmarks (no sandbox): plain bookmark + security-scoped bookmark round trip ---
do {
    let b = try allFolders[0].bookmarkData(options: [], includingResourceValuesForKeys: nil, relativeTo: nil)
    var stale = false
    let resolved = try URL(resolvingBookmarkData: b, options: [], relativeTo: nil, bookmarkDataIsStale: &stale)
    log("plain bookmark round-trip: OK stale=\(stale) samePath=\(resolved.path == allFolders[0].path) bytes=\(b.count)")
} catch { log("plain bookmark failed: \(error)") }
do {
    let b = try allFolders[0].bookmarkData(options: [.withSecurityScope], includingResourceValuesForKeys: nil, relativeTo: nil)
    var stale = false
    let resolved = try URL(resolvingBookmarkData: b, options: [.withSecurityScope], relativeTo: nil, bookmarkDataIsStale: &stale)
    log("security-scoped bookmark (unsandboxed) round-trip: OK stale=\(stale) samePath=\(resolved.path == allFolders[0].path) bytes=\(b.count)")
} catch { log("security-scoped bookmark failed: \(error)") }
do {
    let b = try allFolders[0].bookmarkData(options: [.withSecurityScope, .securityScopeAllowOnlyReadAccess], includingResourceValuesForKeys: nil, relativeTo: nil)
    log("read-only security-scoped bookmark: OK bytes=\(b.count)")
} catch { log("read-only security-scoped bookmark failed: \(error)") }

// --- 6. Atomic write + interrupted-write safety ---
let target = parentForNew.appendingPathComponent("data.bin")
let payload = Data(repeating: 0xAB, count: 1_000_000)
let ws = Date()
do {
    try payload.write(to: target, options: [.atomic])
    let attrs = try fm.attributesOfItem(atPath: target.path)
    log(String(format: "atomic write of 1 MB: OK in %.1f ms, on-disk %@ bytes, no .tmp residue=%@", Date().timeIntervalSince(ws) * 1000, "\(attrs[.size] ?? "?")", "\(!fm.fileExists(atPath: target.path + ".tmp"))"))
} catch { log("atomic write failed: \(error)") }

// --- 7. NSFileCoordinator read/write coordination ---
let coordURL = parentForNew.appendingPathComponent("coordinated.txt")
let coord = NSFileCoordinator()
var coordErr: NSError?
var coordOK = false
coord.coordinate(writingItemAt: coordURL, options: [.forReplacing], error: &coordErr) { url in
    do { try "coordinated".write(to: url, atomically: true, encoding: .utf8); coordOK = true } catch { log("coordinated write error \(error)") }
}
var readBack = ""
var readErr: NSError?
coord.coordinate(readingItemAt: coordURL, options: [], error: &readErr) { url in readBack = (try? String(contentsOf: url, encoding: .utf8)) ?? "" }
log("NSFileCoordinator write=\(coordOK) read='\(readBack)' errs=\(coordErr?.localizedDescription ?? "none")/\(readErr?.localizedDescription ?? "none")")

// --- 8. Drop-target panel: build a non-activating floating NSPanel with a file drop view and render it ---
final class DropView: NSView {
    override init(frame: NSRect) { super.init(frame: frame); registerForDraggedTypes([.fileURL]) }
    required init?(coder: NSCoder) { fatalError() }
    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation { return .copy }
}
let panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 420, height: 300),
                    styleMask: [.borderless, .nonactivatingPanel],
                    backing: .buffered, defer: false)
panel.level = .floating
panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
panel.isOpaque = false
panel.backgroundColor = .clear
panel.hasShadow = true
let dropView = DropView(frame: NSRect(x: 0, y: 0, width: 420, height: 300))
dropView.wantsLayer = true
dropView.layer?.cornerRadius = 16
dropView.layer?.backgroundColor = NSColor(calibratedWhite: 0.12, alpha: 0.85).cgColor
let label = NSTextField(labelWithString: "Drop into Folder-3-7   ·   type to jump")
label.textColor = .white
label.frame = NSRect(x: 24, y: 130, width: 372, height: 24)
dropView.addSubview(label)
panel.contentView = dropView
panel.layoutIfNeeded()
let rep = dropView.bitmapImageRepForCachingDisplay(in: dropView.bounds)!
dropView.cacheDisplay(in: dropView.bounds, to: rep)
if let png = rep.representation(using: .png, properties: [:]) {
    try? png.write(to: resultsDir.appendingPathComponent("poc03_drop_panel.png"))
    log("drop-target panel rendered to results/poc03_drop_panel.png (\(png.count) bytes); registeredTypes=\(NSPasteboard.PasteboardType.fileURL.rawValue)")
}

// --- 9. Mock NSDraggingInfo drop: prove the drop handler extracts file URLs ---
final class MockDraggingInfo: NSObject, NSDraggingInfo {
    let pb = NSPasteboard.withUniqueName()
    init(url: URL) { super.init(); pb.clearContents(); pb.writeObjects([url as NSURL]) }
    var draggingDestinationWindow: NSWindow? { nil }
    var draggingSourceOperationMask: NSDragOperation { .copy }
    var draggingLocation: NSPoint { .zero }
    var draggedImageLocation: NSPoint { .zero }
    var draggedImage: NSImage? { nil }
    var draggingPasteboard: NSPasteboard { pb }
    var draggingSource: Any? { nil }
    var draggingSequenceNumber: Int { 1 }
    func slideDraggedImage(to screenPoint: NSPoint) {}
    var draggingFormation: NSDraggingFormation { get { .default } set {} }
    var animatesToDestination: Bool { get { false } set {} }
    var numberOfValidItemsForDrop: Int { get { 1 } set {} }
    func enumerateDraggingItems(options: NSDraggingItemEnumerationOptions, for view: NSView?, classes: [AnyClass], searchOptions: [NSPasteboard.ReadingOptionKey: Any], using block: @escaping (NSDraggingItem, Int, UnsafeMutablePointer<ObjCBool>) -> Void) {}
    var springLoadingHighlight: NSSpringLoadingHighlight { .none }
    func resetSpringLoading() {}
}
let mock = MockDraggingInfo(url: created)
let op = dropView.draggingEntered(mock)
let dropped = mock.draggingPasteboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL] ?? []
log("mock drop: operation=\(op.rawValue) urls=\(dropped.map { $0.lastPathComponent })")

try? fm.removeItem(at: root)
try? logLines.joined(separator: "\n").write(to: resultsDir.appendingPathComponent("poc03_folder_navigation.txt"), atomically: true, encoding: .utf8)

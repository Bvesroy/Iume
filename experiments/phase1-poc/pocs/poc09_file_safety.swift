// POC 09 — File safety, operation history and undo journal
import Foundation
import CryptoKit

let resultsDir = URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent("results")
try? FileManager.default.createDirectory(at: resultsDir, withIntermediateDirectories: true)
var logLines: [String] = []
func log(_ s: String) { print(s); logLines.append(s) }

log("== POC 09 file safety, history and undo ==")
let fm = FileManager.default
let work = fm.temporaryDirectory.appendingPathComponent("iume-poc09-\(UUID().uuidString)")
try fm.createDirectory(at: work, withIntermediateDirectories: true)
let inbox = work.appendingPathComponent("inbox"), outbox = work.appendingPathComponent("outbox"), undoDir = work.appendingPathComponent("undo")
for d in [inbox, outbox, undoDir] { try fm.createDirectory(at: d, withIntermediateDirectories: true) }

// --- 1. Undoable operation journal: every edit/move is recorded before it happens ---
struct JournalEntry: Codable {
    enum Kind: String, Codable { case move, editCopy, redact, convert }
    let id: UUID
    let kind: Kind
    let source: String
    let destination: String
    let backup: String?
    let createdAt: Date
    let sha256OfOutput: String?
}
var journal: [JournalEntry] = []

func sha256(_ url: URL) -> String {
    guard let data = try? Data(contentsOf: url) else { return "missing" }
    return SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
}
func saveJournal() {
    let url = work.appendingPathComponent("journal.json")
    let data = try! JSONEncoder().encode(journal)
    try! data.write(to: url, options: .atomic)   // atomic: tmp file + rename, no torn writes
}

// Operation 1: "move file into folder" (the MorphGlass drop) — journal first, then act.
let srcFile = inbox.appendingPathComponent("Report.pdf")
try "original report bytes".write(to: srcFile, atomically: true, encoding: .utf8)
let srcHash = sha256(srcFile)
let movedTo = outbox.appendingPathComponent("Report.pdf")
journal.append(JournalEntry(id: UUID(), kind: .move, source: srcFile.path, destination: movedTo.path, backup: nil, createdAt: Date(), sha256OfOutput: srcHash))
saveJournal()
try fm.moveItem(at: srcFile, to: movedTo)
log("move executed and journaled: sourceExists=\(fm.fileExists(atPath: srcFile.path)) destExists=\(fm.fileExists(atPath: movedTo.path)) hashIntact=\(sha256(movedTo) == srcHash)")

// Operation 2: "edit creates a new file next to the original; original untouched"
let edited = outbox.appendingPathComponent("Report-edited.txt")
let originalHashBefore = sha256(movedTo)
try "edited copy".write(to: edited, atomically: true, encoding: .utf8)
journal.append(JournalEntry(id: UUID(), kind: .editCopy, source: movedTo.path, destination: edited.path, backup: nil, createdAt: Date(), sha256OfOutput: sha256(edited)))
saveJournal()
log("edit produced a sibling: originalUnchanged=\(sha256(movedTo) == originalHashBefore) sibling=\(edited.lastPathComponent)")

// --- 2. Undo: reverse the journal in order ---
func undoLast() {
    guard let last = journal.popLast() else { return }
    switch last.kind {
    case .move:
        if fm.fileExists(atPath: last.destination), !fm.fileExists(atPath: last.source) {
            try? fm.moveItem(at: URL(fileURLWithPath: last.destination), to: URL(fileURLWithPath: last.source))
        }
    case .editCopy, .convert, .redact:
        // undo of a derived file = move the product to the undo store (recoverable), never delete the original
        let dest = undoDir.appendingPathComponent(last.id.uuidString)
        if fm.fileExists(atPath: last.destination) { try? fm.moveItem(at: URL(fileURLWithPath: last.destination), to: dest) }
    }
    saveJournal()
}
undoLast() // undo the edit
undoLast() // undo the move
log("after undo: sourceRestored=\(fm.fileExists(atPath: srcFile.path)) originalHash=\(sha256(srcFile) == srcHash) editedGone=\(!fm.fileExists(atPath: edited.path)) undoStore=\(((try? fm.contentsOfDirectory(atPath: undoDir.path).count) ?? 0))")

// --- 3. Crash recovery: journal on disk survives an interrupted run ---
let jURL = work.appendingPathComponent("journal.json")
let raw = (try? Data(contentsOf: jURL)) ?? Data()
let decoded = (try? JSONDecoder().decode([JournalEntry].self, from: raw)) ?? []
log("journal persisted atomically: entries=\(journal.count) onDiskBytes=\(raw.count) decodes=\(decoded.count == journal.count)")
// simulate a torn append (process killed mid-write): atomic replace means the old file is intact
let backup = work.appendingPathComponent("journal.json.bak")
try? raw.write(to: backup)
let good = try! JSONEncoder().encode(journal)
try! good.write(to: jURL, options: .atomic)
let reread = (try? JSONDecoder().decode([JournalEntry].self, from: Data(contentsOf: jURL))) ?? []
log("atomic rewrite leaves a decodable journal: \(reread.count) entries")

// --- 4. URL bookmark persistence across a fresh process (plain + security-scoped) ---
let bmURL = work.appendingPathComponent("bookmark.b64")
do {
    let b = try inbox.bookmarkData(options: [.withSecurityScope], includingResourceValuesForKeys: nil, relativeTo: nil)
    try b.base64EncodedString().write(to: bmURL, atomically: true, encoding: .utf8)
    var stale = false
    let r = try URL(resolvingBookmarkData: b, options: [.withSecurityScope], relativeTo: nil, bookmarkDataIsStale: &stale)
    log("security-scoped bookmark stored (\(b.count) bytes) → resolves to \(r.lastPathComponent) stale=\(stale)")
} catch { log("bookmark error: \(error)") }

// --- 5. replaceItemAt: validate new file before swap (the "validate before replace" constraint) ---
let target = work.appendingPathComponent("validate-me.bin")
try Data([1, 2, 3, 4]).write(to: target)
let staged = work.appendingPathComponent("staged.bin")
try Data([9, 9, 9]).write(to: staged)
let validated = ((try? Data(contentsOf: staged).count) ?? 0) == 3
if validated {
    _ = try? fm.replaceItemAt(target, withItemAt: staged, backupItemName: "validate-me.bak", options: [.usingNewMetadataOnly])
    log("replaceItemAt after validation: content=\((try? Data(contentsOf: target))?.map(String.init).joined(separator: ",") ?? "?") backupExists=\(fm.fileExists(atPath: work.appendingPathComponent("validate-me.bak").path))")
}

try? fm.removeItem(at: work)
try? logLines.joined(separator: "\n").write(to: resultsDir.appendingPathComponent("poc09_file_safety.txt"), atomically: true, encoding: .utf8)

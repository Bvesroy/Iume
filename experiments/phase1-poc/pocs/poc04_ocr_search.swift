// POC 04 — OCR extraction (Vision vs Tesseract) and FTS5 search index
import Foundation
import AppKit
import Vision
import CoreGraphics
import CoreText
import SQLite3

let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

let resultsDir = URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent("results")
try? FileManager.default.createDirectory(at: resultsDir, withIntermediateDirectories: true)
var logLines: [String] = []
func log(_ s: String) { print(s); logLines.append(s) }

log("== POC 04 OCR extraction & search ==")
let work = FileManager.default.temporaryDirectory.appendingPathComponent("iume-poc04-\(UUID().uuidString)")
try FileManager.default.createDirectory(at: work, withIntermediateDirectories: true)

// --- 1. Render a test document image with CoreText ---
let W = 1400, H = 900
let colorSpace = CGColorSpaceCreateDeviceRGB()
let ctx = CGContext(data: nil, width: W, height: H, bitsPerComponent: 8, bytesPerRow: 0, space: colorSpace, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1)); ctx.fill(CGRect(x: 0, y: 0, width: W, height: H))
ctx.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 1))
let lines = [
    "INVOICE 2026-0042",
    "MorphGlass Phase One Research",
    "Client: Juniper Studio, Vancouver",
    "Amount due: 1,240.00 CAD",
    "Due date: 2027-01-15",
    "Notes: rotate the photo, remove the background, then copy the words out."
]
let font = CTFontCreateWithName("Helvetica" as CFString, 44, nil)
var y = CGFloat(H - 110)
for line in lines {
    let attr = NSAttributedString(string: line, attributes: [kCTFontAttributeName as NSAttributedString.Key: font, kCTForegroundColorAttributeName as NSAttributedString.Key: CGColor(red: 0, green: 0, blue: 0, alpha: 1)])
    let setter = CTFramesetterCreateWithAttributedString(attr)
    let path = CGPath(rect: CGRect(x: 60, y: y, width: CGFloat(W) - 120, height: 70), transform: nil)
    let frame = CTFramesetterCreateFrame(setter, CFRange(location: 0, length: 0), path, nil)
    CTFrameDraw(frame, ctx)
    y -= 90
}
let image = ctx.makeImage()!
let imgURL = work.appendingPathComponent("invoice.png")
let dest = CGImageDestinationCreateWithURL(imgURL as CFURL, "public.png" as CFString, 1, nil)!
CGImageDestinationAddImage(dest, image, nil)
CGImageDestinationFinalize(dest)
log("test image rendered: \(imgURL.path)")

// --- 2. Vision OCR (accurate + fast) ---
func runVision(level: VNRequestTextRecognitionLevel) -> (lines: [(String, Float)], ms: Double) {
    let request = VNRecognizeTextRequest()
    request.recognitionLevel = level
    request.recognitionLanguages = ["en-US"]
    request.usesLanguageCorrection = true
    if #available(macOS 13.0, *) { request.automaticallyDetectsLanguage = false }
    let handler = VNImageRequestHandler(url: imgURL, options: [:])
    let start = Date()
    do { try handler.perform([request]) } catch { log("Vision error: \(error)") ; return ([], 0) }
    let ms = Date().timeIntervalSince(start) * 1000
    var out: [(String, Float)] = []
    for obs in (request.results ?? []) {
        if let top = obs.topCandidates(1).first { out.append((top.string, top.confidence)) }
    }
    return (out, ms)
}
let accurate = runVision(level: .accurate)
log(String(format: "Vision .accurate: %d lines in %.1f ms", accurate.lines.count, accurate.ms))
for (s, c) in accurate.lines { log(String(format: "   [%.2f] %@", c, s)) }
let fast = runVision(level: .fast)
log(String(format: "Vision .fast: %d lines in %.1f ms", fast.lines.count, fast.ms))

// supported languages
do {
    let req = VNRecognizeTextRequest()
    req.recognitionLevel = .accurate
    let langs = try req.supportedRecognitionLanguages()
    log("Vision supported recognition languages (.accurate): \(langs.count) -> \(langs.prefix(12).joined(separator: ", "))…")
} catch { log("supportedRecognitionLanguages error: \(error)") }

let fullText = accurate.lines.map { $0.0 }.joined(separator: "\n")
let expected = ["INVOICE", "2026-0042", "MorphGlass", "Juniper", "1,240.00", "2027-01-15"]
let found = expected.filter { fullText.localizedCaseInsensitiveContains($0) }
log("expected tokens found by Vision: \(found.count)/\(expected.count) missing=\(expected.filter { !found.contains($0) })")

// --- 3. Tesseract CLI comparison (if installed) ---
let tess = "/opt/homebrew/bin/tesseract"
if FileManager.default.isExecutableFile(atPath: tess) {
    let p = Process(); p.executableURL = URL(fileURLWithPath: tess)
    p.arguments = [imgURL.path, "stdout", "--psm", "3", "-l", "eng"]
    let pipe = Pipe(); p.standardOutput = pipe; p.standardError = Pipe()
    let start = Date()
    do {
        try p.run(); p.waitUntilExit()
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        let out = String(data: data, encoding: .utf8) ?? ""
        let ms = Date().timeIntervalSince(start) * 1000
        let tokens = expected.filter { out.localizedCaseInsensitiveContains($0) }
        log(String(format: "Tesseract CLI: exit=%d in %.1f ms, tokens %d/%d, chars=%d", p.terminationStatus, ms, tokens.count, expected.count, out.count))
    } catch { log("tesseract failed to launch: \(error)") }
} else { log("tesseract CLI not installed — skipped") }

// --- 4. SQLite FTS5 index + search over OCR'd documents ---
let dbURL = work.appendingPathComponent("index.sqlite")
var db: OpaquePointer?
sqlite3_open(dbURL.path, &db)
func exec(_ sql: String) { var err: UnsafeMutablePointer<CChar>?; if sqlite3_exec(db, sql, nil, nil, &err) != SQLITE_OK { log("sqlite error: \(String(cString: err!))") } }
exec("CREATE VIRTUAL TABLE docs USING fts5(path, text, tokenize='unicode61');")
// insert this document plus synthetic neighbours
let docs: [(String, String)] = [("invoice.pdf", fullText),
    ("receipt-juniper.txt", "Receipt Juniper Studio consulting 800 CAD"),
    ("notes.md", "rotate the photo remove the background copy the words out")]
var stmt: OpaquePointer?
sqlite3_prepare_v2(db, "INSERT INTO docs(path, text) VALUES (?, ?)", -1, &stmt, nil)
for (p, t) in docs {
    sqlite3_reset(stmt); sqlite3_bind_text(stmt, 1, p, -1, SQLITE_TRANSIENT); sqlite3_bind_text(stmt, 2, t, -1, SQLITE_TRANSIENT); sqlite3_step(stmt)
}
sqlite3_finalize(stmt)
for q in ["invoice", "Juniper", "background", "2026-0042"] {
    var s2: OpaquePointer?
    sqlite3_prepare_v2(db, "SELECT path FROM docs WHERE docs MATCH ? ORDER BY rank", -1, &s2, nil)
    sqlite3_bind_text(s2, 1, q, -1, SQLITE_TRANSIENT)
    var hits: [String] = []
    let start = Date()
    while sqlite3_step(s2) == SQLITE_ROW { if let c = sqlite3_column_text(s2, 0) { hits.append(String(cString: c)) } }
    let ms = Date().timeIntervalSince(start) * 1000
    sqlite3_finalize(s2)
    log(String(format: "FTS5 query '%@' -> %@ (%.2f ms)", q, hits.joined(separator: ","), ms))
}
sqlite3_close(db)
let dbSize = (try? FileManager.default.attributesOfItem(atPath: dbURL.path)[.size] as? NSNumber)?.intValue ?? 0
log("FTS5 index persisted at \(dbURL.path) (\(dbSize) bytes)")
try? FileManager.default.removeItem(at: work)
try? logLines.joined(separator: "\n").write(to: resultsDir.appendingPathComponent("poc04_ocr_search.txt"), atomically: true, encoding: .utf8)

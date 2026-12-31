// POC 06 — PDF redaction: visual-only vs permanent (verified with PDFKit + pdftotext)
import Foundation
import AppKit
import PDFKit
import CoreGraphics
import CoreText

let resultsDir = URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent("results")
try? FileManager.default.createDirectory(at: resultsDir, withIntermediateDirectories: true)
var logLines: [String] = []
func log(_ s: String) { print(s); logLines.append(s) }

log("== POC 06 permanent PDF redaction ==")
let work = FileManager.default.temporaryDirectory.appendingPathComponent("iume-poc06-\(UUID().uuidString)")
try FileManager.default.createDirectory(at: work, withIntermediateDirectories: true)

let pageSize = CGRect(x: 0, y: 0, width: 612, height: 792)
let secret = "SECRET-TOKEN-12345"
let publicText = "Public summary: quarterly totals rose 12 percent."
let page2Text = "Page two stays selectable and searchable in full."

func parseNumeric(_ bytes: UnsafePointer<UInt8>?) -> UInt8 { bytes?[0] ?? 0 }

// --- 1. Build a 2-page source PDF with text drawn by CoreText (real text objects) ---
func drawText(_ s: String, at point: CGPoint, size: CGFloat, in ctx: CGContext) {
    let font = CTFontCreateWithName("Helvetica" as CFString, size, nil)
    let attr = NSAttributedString(string: s, attributes: [kCTFontAttributeName as NSAttributedString.Key: font])
    let line = CTLineCreateWithAttributedString(attr)
    ctx.textPosition = point
    CTLineDraw(line, ctx)
}
let srcURL = work.appendingPathComponent("source.pdf")
var mediaBox = pageSize
let srcCtx = CGContext(srcURL as CFURL, mediaBox: &mediaBox, nil)!
srcCtx.beginPDFPage(nil)
drawText("CONFIDENTIAL REPORT", at: CGPoint(x: 72, y: 700), size: 22, in: srcCtx)
drawText(secret, at: CGPoint(x: 72, y: 640), size: 18, in: srcCtx)
drawText(publicText, at: CGPoint(x: 72, y: 560), size: 14, in: srcCtx)
srcCtx.endPDFPage()
srcCtx.beginPDFPage(nil)
drawText(page2Text, at: CGPoint(x: 72, y: 700), size: 14, in: srcCtx)
srcCtx.endPDFPage()
srcCtx.closePDF()

func pdfKitString(_ url: URL) -> String { PDFDocument(url: url)?.string ?? "" }
func pdftotext(_ url: URL) -> String {
    let p = Process(); p.executableURL = URL(fileURLWithPath: "/opt/homebrew/bin/pdftotext")
    p.arguments = [url.path, "-"]
    let pipe = Pipe(); p.standardOutput = pipe; p.standardError = Pipe()
    do { try p.run(); p.waitUntilExit(); return String(data: pipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? "" } catch { return "" }
}
let srcPDFKit = pdfKitString(srcURL)
let srcPopper = pdftotext(srcURL)
log("source: pages=\(PDFDocument(url: srcURL)?.pageCount ?? -1) PDFKitContainsSecret=\(srcPDFKit.contains(secret)) pdftotextContainsSecret=\(srcPopper.contains(secret))")

// --- 2. Approach A — visual overlay only (black PDFAnnotation rectangle over the secret) ---
let overlayURL = work.appendingPathComponent("visual-only.pdf")
if let doc = PDFDocument(url: srcURL), let page = doc.page(at: 0) {
    let ann = PDFAnnotation(bounds: CGRect(x: 68, y: 632, width: 260, height: 30), forType: .square, withProperties: nil)
    ann.color = .black
    ann.interiorColor = .black
    ann.shouldPrint = true
    page.addAnnotation(ann)
    doc.write(to: overlayURL)
    let s1 = pdfKitString(overlayURL), s2 = pdftotext(overlayURL)
    log("APPROACH A (visual overlay): PDFKitContainsSecret=\(s1.contains(secret)) pdftotextContainsSecret=\(s2.contains(secret))  ← text still extractable")
}

// --- 3. Approach B — rasterise the redacted page (burn-in), keep other pages vector ---
// Render page 1 at 2x into a bitmap, paint the black box, embed the bitmap as the new page 1.
// Page 2 is copied unchanged (still vector + selectable text).
let redactedURL = work.appendingPathComponent("permanent.pdf")
let scale: CGFloat = 2.0
let pxW = Int(pageSize.width * scale), pxH = Int(pageSize.height * scale)
let cs = CGColorSpaceCreateDeviceRGB()
let bitmap = CGContext(data: nil, width: pxW, height: pxH, bitsPerComponent: 8, bytesPerRow: 0, space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
bitmap.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1)); bitmap.fill(CGRect(x: 0, y: 0, width: pxW, height: pxH))
bitmap.scaleBy(x: scale, y: scale)
// Draw the original PDF page into the bitmap (text becomes pixels)
let srcDoc = CGPDFDocument(srcURL as CFURL)!
let srcPage = srcDoc.page(at: 1)!
bitmap.drawPDFPage(srcPage)
// Burn the redaction box (in PDF points, converted: the CTLine origin is the baseline;
// the secret's glyph box spans roughly y 636…660, x 72…~300)
bitmap.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 1))
bitmap.fill(CGRect(x: 68, y: 632, width: 260, height: 30))
let pageImage = bitmap.makeImage()!

let outCtx = CGContext(redactedURL as CFURL, mediaBox: &mediaBox, nil)!
outCtx.beginPDFPage(nil)
outCtx.draw(pageImage, in: pageSize)
outCtx.endPDFPage()
outCtx.beginPDFPage(nil)
// Copy page 2 as vector content (keeps its text)
outCtx.drawPDFPage(srcDoc.page(at: 2)!)
outCtx.endPDFPage()
outCtx.closePDF()

let redDoc = PDFDocument(url: redactedURL)!
let afterKit = pdfKitString(redactedURL)
let afterPop = pdftotext(redactedURL)
let sizeBefore = ((try? FileManager.default.attributesOfItem(atPath: srcURL.path)[.size]) as? NSNumber)?.intValue ?? 0
let sizeAfter = ((try? FileManager.default.attributesOfItem(atPath: redactedURL.path)[.size]) as? NSNumber)?.intValue ?? 0
log("APPROACH B (burn-in page 1, copy page 2):")
log("  pages=\(redDoc.pageCount) (source 2)")
log("  PDFKitContainsSecret=\(afterKit.contains(secret)) pdftotextContainsSecret=\(afterPop.contains(secret))")
log("  public text on rasterised page present as text? PDFKit=\(afterKit.contains("Public summary")) (expected false: page 1 is an image)")
log("  page 2 text still selectable? PDFKit=\(afterKit.contains("Page two")) pdftotext=\(afterPop.contains("Page two"))")
log("  size: \(sizeBefore) → \(sizeAfter) bytes")
// page 1 is now an image: confirm no fonts/text operators remain on that page content
if let p1 = redDoc.page(at: 0) {
    let str = p1.string ?? ""
    log("  page1 extracted string after burn-in: \"\(str.replacingOccurrences(of: "\n", with: " ").prefix(80))\"")
    let mediaBoxAfter = p1.bounds(for: .mediaBox)
    log("  page1 media box preserved: \(Int(mediaBoxAfter.width))x\(Int(mediaBoxAfter.height))")
}

// --- 4. Approach C — vector-preserving re-draw (page drawn into CGPDFContext + box on top) ---
// Shows that drawing the page and covering it does NOT remove the text from the content stream.
let redrawURL = work.appendingPathComponent("redraw-overlay.pdf")
let rCtx = CGContext(redrawURL as CFURL, mediaBox: &mediaBox, nil)!
rCtx.beginPDFPage(nil)
rCtx.drawPDFPage(srcDoc.page(at: 1)!)
rCtx.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 1))
rCtx.fill(CGRect(x: 68, y: 632, width: 260, height: 30))
rCtx.endPDFPage()
rCtx.closePDF()
let redrawText = pdftotext(redrawURL)
log("APPROACH C (CGPDFContext redraw + black rect): pdftotextContainsSecret=\(redrawText.contains(secret))  ← vector redraw keeps text operators")

// --- 5. Verify the redaction visually with PDFKit thumbnail (screenshot evidence) ---
if let doc = PDFDocument(url: redactedURL), let p = doc.page(at: 0) {
    let thumb = p.thumbnail(of: NSSize(width: 612, height: 792), for: .mediaBox)
    if let tiff = thumb.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff), let png = rep.representation(using: .png, properties: [:]) {
        try? png.write(to: resultsDir.appendingPathComponent("poc06_redacted_page1.png"))
        log("redacted page 1 thumbnail written to results/poc06_redacted_page1.png")
    }
}

try? logLines.joined(separator: "\n").write(to: resultsDir.appendingPathComponent("poc06_pdf_redaction.txt"), atomically: true, encoding: .utf8)

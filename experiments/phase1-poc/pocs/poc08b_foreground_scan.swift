// POC 08b — scan several candidate images for foreground instances; also test a synthetic subject.
import Foundation
import AppKit
import Vision
import CoreImage
import CoreVideo
import ImageIO

let resultsDir = URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent("results")
var logLines: [String] = []
func log(_ s: String) { print(s); logLines.append(s) }

let ciContext = CIContext()

// Synthetic "subject" image: gradient background with a bold object in the middle.
func syntheticImage() -> CGImage {
    let W = 800, H = 600
    let cs = CGColorSpaceCreateDeviceRGB()
    let ctx = CGContext(data: nil, width: W, height: H, bitsPerComponent: 8, bytesPerRow: 0, space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    let colors = [CGColor(red: 0.55, green: 0.72, blue: 0.9, alpha: 1), CGColor(red: 0.85, green: 0.9, blue: 0.95, alpha: 1)] as CFArray
    let grad = CGGradient(colorsSpace: cs, colors: colors, locations: [0, 1])!
    ctx.drawLinearGradient(grad, start: CGPoint(x: 0, y: H), end: CGPoint(x: 0, y: 0), options: [])
    // an "apple": red sphere + highlight + leaf
    ctx.setFillColor(CGColor(red: 0.85, green: 0.12, blue: 0.12, alpha: 1))
    ctx.fillEllipse(in: CGRect(x: 280, y: 180, width: 240, height: 240))
    ctx.setFillColor(CGColor(red: 1, green: 0.75, blue: 0.75, alpha: 0.7))
    ctx.fillEllipse(in: CGRect(x: 320, y: 330, width: 60, height: 40))
    ctx.setFillColor(CGColor(red: 0.2, green: 0.55, blue: 0.2, alpha: 1))
    ctx.fillEllipse(in: CGRect(x: 400, y: 420, width: 80, height: 34))
    return ctx.makeImage()!
}

func scan(_ cg: CGImage, label: String) {
    let req = VNGenerateForegroundInstanceMaskRequest()
    let handler = VNImageRequestHandler(cgImage: cg, options: [:])
    let t = Date()
    do {
        try handler.perform([req])
        let ms = Date().timeIntervalSince(t) * 1000
        if let obs = req.results?.first {
            log(String(format: "%@: instances=%d (%.0f ms)", label, obs.allInstances.count, ms))
            if obs.allInstances.count > 0 {
                do {
                    let masked = try obs.generateMaskedImage(ofInstances: obs.allInstances, from: handler, croppedToInstancesExtent: false)
                    let ci = CIImage(cvPixelBuffer: masked)
                    if let out = ciContext.createCGImage(ci, from: ci.extent) {
                        let dest = CGImageDestinationCreateWithURL(resultsDir.appendingPathComponent("poc08_masked_" + label.replacingOccurrences(of: " ", with: "_") + ".png") as CFURL, "public.png" as CFString, 1, nil)!
                        CGImageDestinationAddImage(dest, out, nil); CGImageDestinationFinalize(dest)
                        log("   masked output: poc08_masked_\(label.replacingOccurrences(of: " ", with: "_")).png")
                    }
                } catch { log("   generateMaskedImage failed: \(error.localizedDescription)") }
            }
        } else { log(String(format: "%@: no observation (%.0f ms)", label, ms)) }
    } catch { log("\(label): error \(error.localizedDescription)") }
}

for path in CommandLine.arguments.dropFirst() {
    let url = URL(fileURLWithPath: path)
    guard FileManager.default.fileExists(atPath: path), let src = CGImageSourceCreateWithURL(url as CFURL, nil), let cg = CGImageSourceCreateImageAtIndex(src, 0, nil) else { continue }
    scan(cg, label: url.deletingPathExtension().lastPathComponent)
}
scan(syntheticImage(), label: "synthetic-apple")

try? logLines.joined(separator: "\n").write(to: resultsDir.appendingPathComponent("poc08b_foreground_scan.txt"), atomically: true, encoding: .utf8)

// POC 08 — Background removal: Vision foreground instance mask + person segmentation (native, offline)
import Foundation
import AppKit
import Vision
import CoreImage
import CoreVideo
import ImageIO

let resultsDir = URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent("results")
try? FileManager.default.createDirectory(at: resultsDir, withIntermediateDirectories: true)
var logLines: [String] = []
func log(_ s: String) { print(s); logLines.append(s) }

log("== POC 08 background removal (Apple Vision, macOS 14+ APIs) ==")
log("macOS \(ProcessInfo.processInfo.operatingSystemVersionString)")

let images: [URL] = CommandLine.arguments.dropFirst().map { URL(fileURLWithPath: $0) }.filter { FileManager.default.fileExists(atPath: $0.path) }
if images.isEmpty { log("no input images passed"); exit(0) }

let ciContext = CIContext()
func saveCGImage(_ img: CGImage, to url: URL) {
    let dest = CGImageDestinationCreateWithURL(url as CFURL, "public.png" as CFString, 1, nil)!
    CGImageDestinationAddImage(dest, img, nil)
    CGImageDestinationFinalize(dest)
}

for imageURL in images {
    log("--- image: \(imageURL.lastPathComponent)")
    guard let src = CGImageSourceCreateWithURL(imageURL as CFURL, nil),
          let cg = CGImageSourceCreateImageAtIndex(src, 0, nil) else { log("   could not decode"); continue }
    log("   size \(cg.width)x\(cg.height)")

    // --- 1. VNGenerateForegroundInstanceMaskRequest (macOS 14+) ---
    let req = VNGenerateForegroundInstanceMaskRequest()
    let handler = VNImageRequestHandler(cgImage: cg, options: [:])
    let t0 = Date()
    do {
        try handler.perform([req])
        let ms = Date().timeIntervalSince(t0) * 1000
        if let obs = req.results?.first {
            let instances = obs.allInstances
            log(String(format: "   foreground mask: instances=%d in %.0f ms, mask=%dx%d", instances.count, ms, CVPixelBufferGetWidth(obs.instanceMask), CVPixelBufferGetHeight(obs.instanceMask)))
            do {
                let masked = try obs.generateMaskedImage(ofInstances: instances, from: handler, croppedToInstancesExtent: false)
                let ci = CIImage(cvPixelBuffer: masked)
                if let out = ciContext.createCGImage(ci, from: ci.extent) {
                    let outURL = resultsDir.appendingPathComponent("poc08_masked_" + imageURL.deletingPathExtension().lastPathComponent + ".png")
                    saveCGImage(out, to: outURL)
                    log("   masked image written: \(outURL.lastPathComponent) \(out.width)x\(out.height)")
                } else { log("   masked image: CIContext could not produce CGImage") }
            } catch { log("   generateMaskedImage failed: \(error.localizedDescription)") }
        } else {
            log(String(format: "   foreground mask: no observation after %.0f ms (no salient subject detected)", ms))
        }
    } catch { log("   VNGenerateForegroundInstanceMaskRequest error: \(error.localizedDescription)") }

    // --- 2. VNGeneratePersonSegmentationRequest (macOS 12+) ---
    let personReq = VNGeneratePersonSegmentationRequest()
    personReq.qualityLevel = .accurate
    personReq.outputPixelFormat = kCVPixelFormatType_OneComponent8
    let t1 = Date()
    do {
        try handler.perform([personReq])
        let ms = Date().timeIntervalSince(t1) * 1000
        if let obs = personReq.results?.first {
            log(String(format: "   person segmentation: mask=%dx%d in %.0f ms", CVPixelBufferGetWidth(obs.pixelBuffer), CVPixelBufferGetHeight(obs.pixelBuffer), ms))
        } else { log("   person segmentation: no result") }
    } catch { log("   VNGeneratePersonSegmentationRequest error: \(error.localizedDescription)") }
}

try? logLines.joined(separator: "\n").write(to: resultsDir.appendingPathComponent("poc08_background_removal.txt"), atomically: true, encoding: .utf8)

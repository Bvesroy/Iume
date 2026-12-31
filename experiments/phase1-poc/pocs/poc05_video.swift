// POC 05 — Video editing (trim + transcode) with AVFoundation and validation,
// compared with the system `avconvert` CLI and Homebrew `ffmpeg`.
import Foundation
import AVFoundation
import CoreGraphics
import CoreVideo

let resultsDir = URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent("results")
try? FileManager.default.createDirectory(at: resultsDir, withIntermediateDirectories: true)
var logLines: [String] = []
func log(_ s: String) { print(s); logLines.append(s) }

log("== POC 05 video editing & output validation ==")
let work = FileManager.default.temporaryDirectory.appendingPathComponent("iume-poc05-\(UUID().uuidString)")
try FileManager.default.createDirectory(at: work, withIntermediateDirectories: true)

// --- 1. Generate a 3 s 640x360 30 fps H.264 clip with AVAssetWriter ---
let srcURL = work.appendingPathComponent("source.mp4")
let writer = try AVAssetWriter(outputURL: srcURL, fileType: .mp4)
let settings: [String: Any] = [AVVideoCodecKey: AVVideoCodecType.h264,
                               AVVideoWidthKey: 640, AVVideoHeightKey: 360]
let input = AVAssetWriterInput(mediaType: .video, outputSettings: settings)
let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
    kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
    kCVPixelBufferWidthKey as String: 640, kCVPixelBufferHeightKey as String: 360])
writer.add(input)
writer.startWriting(); writer.startSession(atSourceTime: .zero)
let fps: Int32 = 30
let totalFrames = 3 * Int(fps)
var frame: Int32 = 0
while frame < Int32(totalFrames) {
    if input.isReadyForMoreMediaData {
        var pb: CVPixelBuffer?
        CVPixelBufferPoolCreatePixelBuffer(nil, adaptor.pixelBufferPool!, &pb)
        if let pb {
            CVPixelBufferLockBaseAddress(pb, [])
            let ptr = CVPixelBufferGetBaseAddress(pb)!.assumingMemoryBound(to: UInt8.self)
            let stride = CVPixelBufferGetBytesPerRow(pb)
            for y in 0..<360 { for x in 0..<640 {
                let o = y * stride + x * 4
                ptr[o] = UInt8((x + Int(frame) * 4) % 255)     // B
                ptr[o + 1] = UInt8(y % 255)                    // G
                ptr[o + 2] = UInt8((Int(frame) * 8) % 255)     // R
                ptr[o + 3] = 255
            } }
            CVPixelBufferUnlockBaseAddress(pb, [])
            adaptor.append(pb, withPresentationTime: CMTime(value: CMTimeValue(frame), timescale: fps))
        }
        frame += 1
    }
}
input.markAsFinished()
let sem = DispatchSemaphore(value: 0)
writer.finishWriting { sem.signal() }
sem.wait()
log("source clip generated: \(srcURL.lastPathComponent) status=\(writer.status.rawValue) size=\(((try? FileManager.default.attributesOfItem(atPath: srcURL.path)[.size]) as? NSNumber)?.intValue ?? 0) bytes")

// --- 2. Probe helper (AVFoundation validation) ---
func probe(_ url: URL) -> String {
    let asset = AVURLAsset(url: url)
    let s = DispatchSemaphore(value: 0)
    var report = "unreadable"
    Task {
        do {
            let dur = try await asset.load(.duration)
            let vTracks = try await asset.loadTracks(withMediaType: .video)
            var desc = "duration=\(String(format: "%.2f", dur.seconds))s videoTracks=\(vTracks.count)"
            if let t = vTracks.first {
                let size = try await t.load(.naturalSize)
                let bitrate = try await t.load(.estimatedDataRate)
                let descs = try await t.load(.formatDescriptions)
                let codec = descs.first.map { CMFormatDescriptionGetMediaSubType($0) } ?? 0
                func fourCC(_ c: FourCharCode) -> String { String(bytes: [24, 16, 8, 0].map { UInt8((c >> $0) & 0xFF) }, encoding: .ascii) ?? "?" }
                desc += " size=\(Int(size.width))x\(Int(size.height)) codec=\(fourCC(codec)) bitrate=\(Int(bitrate / 1000))kbps"
            }
            let playable = try await asset.load(.isPlayable)
            report = desc + " playable=\(playable)"
        } catch { report = "probe error: \(error.localizedDescription)" }
        s.signal()
    }
    s.wait()
    return report
}
log("source probe (AVFoundation): \(probe(srcURL))")

// --- 3. AVAssetExportSession: trim 0.5–2.0 s, convert to 960x540 ---
let outAV = work.appendingPathComponent("av-trimmed.mp4")
let asset = AVURLAsset(url: srcURL)
if let session = AVAssetExportSession(asset: asset, presetName: AVAssetExportPreset960x540) {
    session.outputURL = outAV
    session.outputFileType = .mp4
    session.timeRange = CMTimeRange(start: CMTime(seconds: 0.5, preferredTimescale: 600), duration: CMTime(seconds: 1.5, preferredTimescale: 600))
    let done = DispatchSemaphore(value: 0)
    let start = Date()
    session.exportAsynchronously { done.signal() }
    done.wait()
    let ms = Date().timeIntervalSince(start) * 1000
    let size = ((try? FileManager.default.attributesOfItem(atPath: outAV.path)[.size]) as? NSNumber)?.intValue ?? 0
    log(String(format: "AVAssetExportSession(.preset960x540, trim 0.5–2.0s): status=\(session.status.rawValue) %.1f ms, %d bytes, err=%@", ms, size, session.error?.localizedDescription ?? "none"))
    log("  output probe (AVFoundation): \(probe(outAV))")
} else { log("AVAssetExportSession could not be created for preset960x540") }

// --- 4. AVAssetExportSession HEVC preset (codec coverage) ---
let outHEVC = work.appendingPathComponent("av-hevc.mov")
if let s2 = AVAssetExportSession(asset: asset, presetName: AVAssetExportPresetHEVCHighestQuality), s2.supportedFileTypes.contains(.mov) {
    s2.outputURL = outHEVC; s2.outputFileType = .mov
    s2.timeRange = CMTimeRange(start: .zero, duration: CMTime(seconds: 1.0, preferredTimescale: 600))
    let d = DispatchSemaphore(value: 0); let st = Date()
    s2.exportAsynchronously { d.signal() }; d.wait()
    let size = ((try? FileManager.default.attributesOfItem(atPath: outHEVC.path)[.size]) as? NSNumber)?.intValue ?? 0
    log(String(format: "AVAssetExportSession(HEVCHighestQuality): status=\(s2.status.rawValue) %.1f ms, %d bytes → %@", Date().timeIntervalSince(st) * 1000, size, probe(outHEVC)))
} else { log("HEVC preset unavailable") }

// --- 5. avconvert CLI (built into macOS at /usr/bin/avconvert) ---
let outCLI = work.appendingPathComponent("avconvert.mp4")
let avconvert = Process()
avconvert.executableURL = URL(fileURLWithPath: "/usr/bin/avconvert")
avconvert.arguments = ["--source", srcURL.path, "--preset", "PresetHEVC1920x1080", "--output", outCLI.path, "--start", "0.5", "--duration", "1.5", "--replace"]
avconvert.standardOutput = Pipe(); avconvert.standardError = Pipe()
let tCLI = Date()
do {
    try avconvert.run(); avconvert.waitUntilExit()
    let size = ((try? FileManager.default.attributesOfItem(atPath: outCLI.path)[.size]) as? NSNumber)?.intValue ?? 0
    log(String(format: "/usr/bin/avconvert(PresetHEVC1920x1080, start 0.5 dur 1.5): exit=%d %.1f ms %d bytes → %@", avconvert.terminationStatus, Date().timeIntervalSince(tCLI) * 1000, size, FileManager.default.fileExists(atPath: outCLI.path) ? probe(outCLI) : "NO FILE"))
} catch { log("avconvert failed to launch: \(error)") }

// --- 6. ffmpeg CLI comparison (Homebrew install — NOT a system binary) ---
let ffmpeg = "/opt/homebrew/bin/ffmpeg"
if FileManager.default.isExecutableFile(atPath: ffmpeg) {
    let outFF = work.appendingPathComponent("ffmpeg.mp4")
    let p = Process(); p.executableURL = URL(fileURLWithPath: ffmpeg)
    p.arguments = ["-nostdin", "-y", "-ss", "0.5", "-t", "1.5", "-i", srcURL.path, "-vf", "scale=960:540", "-c:v", "libx264", "-preset", "medium", "-an", outFF.path]
    p.standardInput = FileHandle.nullDevice; p.standardOutput = Pipe(); p.standardError = Pipe()
    let tFF = Date()
    do {
        try p.run(); p.waitUntilExit()
        let size = ((try? FileManager.default.attributesOfItem(atPath: outFF.path)[.size]) as? NSNumber)?.intValue ?? 0
        log(String(format: "ffmpeg(-ss 0.5 -t 1.5 scale=960:540 libx264): exit=%d %.1f ms %d bytes → %@", p.terminationStatus, Date().timeIntervalSince(tFF) * 1000, size, FileManager.default.fileExists(atPath: outFF.path) ? probe(outFF) : "NO FILE"))
    } catch { log("ffmpeg failed to launch: \(error)") }
    // ffprobe independent confirmation
    let fp = Process(); fp.executableURL = URL(fileURLWithPath: "/opt/homebrew/bin/ffprobe")
    fp.arguments = ["-v", "error", "-select_streams", "v:0", "-show_entries", "stream=codec_name,width,height,duration", "-of", "default=nw=1", outFF.path]
    let pipe = Pipe(); fp.standardOutput = pipe; fp.standardError = Pipe()
    try? fp.run(); fp.waitUntilExit()
    let s = String(data: pipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
    log("ffprobe(ffmpeg output): \(s.replacingOccurrences(of: "\n", with: " "))")
} else { log("ffmpeg not installed — skipped") }

// --- 7. Codec availability snapshot ---
let presets = AVAssetExportSession.exportPresets(compatibleWith: asset)
log("AVAssetExportSession presets compatible with source: \(presets.prefix(12).joined(separator: ", "))… total \(presets.count)")

try? FileManager.default.removeItem(at: work)
try? logLines.joined(separator: "\n").write(to: resultsDir.appendingPathComponent("poc05_video.txt"), atomically: true, encoding: .utf8)

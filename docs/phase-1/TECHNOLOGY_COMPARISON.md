# Technology Comparison — Phase 1

Scope: every capability from the MorphGlass feature decomposition (`PHASE_1_RESEARCH_REPORT.md` §3) evaluated under the three mandated strategies:

- **A. Native macOS APIs**
- **B. Embedding an open-source library**
- **C. Running an external command-line engine**

**Scoring rubric (mandated weights):** Feature coverage 25% · macOS compatibility 15% · Licence suitability 15% · Reliability & maintenance 15% · Swift integration 10% · Performance 10% · Security & dependency footprint 10%. Each criterion is scored 0–10 (10 = best). Weighted score = `0.25*Cov + 0.15*Compat + 0.15*Lic + 0.15*Rel + 0.10*Swift + 0.10*Perf + 0.10*Sec`. A critical licence, security or platform restriction is disqualifying regardless of score.

**Evidence sources:** SDK headers (`MacOSX27.sdk`; targets 14.0/15.0 compile checks) `[S]`, POC runs (`experiments/phase1-poc/results/*`) `[P]`, GitHub API metadata (`results/github_candidates.tsv`, fetched 2026-12-30/31) and licence/repo inspection `[W]`, local system verification `[V]`, and static/architectural analysis `[A]`.

---

## 0. Candidate metadata snapshot (all 13 required fields, verified 2026-12-30/31)

Every candidate evaluated in §1–§13 is documented across the 13 required fields: (1) Official URL, (2) Exact version / commit SHA, (3) Licence & redistribution terms, (4) Maintenance / release activity, (5) Supported macOS versions, (6) Apple Silicon (`arm64`) compatibility, (7) Swift interop, (8) Required dependencies, (9) Installation / packaging, (10) Performance / memory, (11) Security implications, (12) Known limitations, and (13) Evidence.

### 0a. Open-source & model candidates — Identity, Version, Licence, Activity & Platform

| Candidate | Official URL | Exact Version / Commit SHA | Licence & Redistribution | Maintenance / Release Activity | Supported macOS | Apple Silicon (`arm64`) |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| libvips | https://github.com/libvips/libvips | `v8.19.0` (`a1397bf1a10b`) | LGPL-2.1 (dynamic link + relink provision required for MIT app) | Active; 11,930★; push 2026-12-30; rel 2026-11-30 | macOS 12+ | Native `arm64` (Homebrew/build) |
| ImageMagick | https://github.com/ImageMagick/ImageMagick | `7.1.2-39` (`119ec1adf6e3`) | ImageMagick Licence (permissive, notice required) | Active; 18,189★; push 2026-12-30; rel 2026-12-25 | macOS 12+ | Native `arm64` (Homebrew/build) |
| OpenCV | https://github.com/opencv/opencv | `5.1.0` (`1f6d728c7011`) | Apache-2.0 (permissive + patent grant) | Active; 92,348★; push 2026-12-30; rel 2026-11-06 | macOS 12+ | Native `arm64` |
| MetalPetal | https://github.com/MetalPetal/MetalPetal | `1.25.2` (`f9b78897bd42`) | MIT (permissive) | Stale; 2,208★; last push 2024-04-10 | macOS 10.13+ | Native `arm64` (Metal) |
| FFmpeg | https://github.com/FFmpeg/FFmpeg | rolling (`cf5d3bd7cd01`) | LGPL-2.1+ default / GPL-2.0+ if `--enable-gpl` | Active; 71,235★; push 2026-12-30; rolling | macOS 11+ | Native `arm64` + VideoToolbox |
| HandBrake | https://github.com/HandBrake/HandBrake | `1.12.0` (`0e3cde638eb6`) | GPL-2.0 (copyleft; incompatible with MIT embed) | Active; 25,663★; push 2026-12-30; rel 2026-12-20 | macOS 12+ | Native `arm64` |
| GPAC | https://github.com/gpac/gpac | `v26.07.0` (`372ac036e368`) | LGPL-2.1 (dynamic link / relink obligation) | Active; 3,345★; push 2026-12-17; rel 2026-07-24 | macOS 12+ | Native `arm64` |
| qpdf | https://github.com/qpdf/qpdf | `v12.4.4` (`f09fc6833a38`) | Apache-2.0 (permissive) | Active; 5,719★; push 2026-12-28; rel 2026-12-20 | macOS 12+ | Native `arm64` |
| pdfium-binaries | https://github.com/bblanchon/pdfium-binaries | `chromium/8244` (`7e67df8b932b`) | MIT (packaging) / BSD-3-Clause (PDFium) | Active; 1,549★; push 2026-12-29; rel 2026-12-29 | macOS 11+ | Prebuilt `arm64` |
| MuPDF | https://github.com/ArtifexSoftware/mupdf | rolling (`1b9ef91b2496`) | AGPL-3.0 (strong copyleft; commercial licence req'd) | Active; 3,116★; push 2026-12-29; rolling | macOS 11+ | Native `arm64` |
| Poppler | https://gitlab.freedesktop.org/poppler/poppler | master (Anubis JS gate on raw fetch; Homebrew CLI tested) | GPL-2.0 (copyleft; incompatible with MIT embed) | Active; distro-maintained | macOS 12+ (Homebrew) | Native `arm64` (Homebrew) |
| Tesseract | https://github.com/tesseract-ocr/tesseract | `5.5.6` (`ede20859cf5d`) | Apache-2.0 (permissive) | Active; 78,174★; push 2026-12-29; rel 2026-12-19 | macOS 12+ | Native `arm64` |
| OCRmyPDF | https://github.com/ocrmypdf/OCRmyPDF | `v17.16.1` (`50ae272ba305`) | MPL-2.0 (file-level copyleft) | Active; 35,648★; push 2026-12-30; rel 2026-12-30 | macOS 12+ (Python) | Native `arm64` (Python) |
| SwiftOCR | https://github.com/garnele007/SwiftOCR | `1.2.1` (`99a1d90a5f3d`) | Apache-2.0 (permissive) | Stale/abandoned; 4,629★; last push 2020-12-13 | macOS 10.12+ (legacy) | Unverified (pre-Apple Silicon) |
| GRDB.swift | https://github.com/groue/GRDB.swift | `v7.12.1` (`ba709ef3c497`) | MIT (permissive) | Active; 8,797★; push 2026-12-11 | macOS 10.15+ (`tools 6.1`) | Native `arm64` |
| SQLite.swift | https://github.com/stephencelis/SQLite.swift | `0.18.0` (`7d35e977e777`) | MIT (permissive) | Active; 10,193★; push 2026-12-30; rel 2026-12-20 | macOS 12+ (`tools 6.1`) | Native `arm64` |
| Realm Swift | https://github.com/realm/realm-swift | `v10.54.x` / `v20.x` (not in `github_candidates.tsv` [A]) | Apache-2.0 (permissive) | Maintenance mode (Sync deprecated) | macOS 10.15+ | Native `arm64` |
| rembg | https://github.com/danielgatis/rembg | `v2.0.100` (`34b427b27e51`) | MIT (runtime); model weights vary | Active; 26,498★; push 2026-12-30; rel 2026-12-30 | macOS 12+ (Python) | Native `arm64` (ONNX) |
| U-2-Net | https://github.com/xuebinqin/U-2-Net | HEAD `ac7e1c817eca` (no release tag) | Apache-2.0 (permissive) | Inactive; 9,922★; last push 2024-06-26 | macOS 13+ (CoreML conv.) | Native `arm64` (ANE/GPU) |
| BiRefNet | https://github.com/ZhengPeng7/BiRefNet | `v1` (`f795b9a2a2a8`) | MIT (code + HF model `mit`) | Active; 4,586★; push 2026-12-23 | macOS 13+ (CoreML conv.) | Native `arm64` (ANE/GPU) |
| DIS | https://github.com/xuebinqin/DIS | HEAD `b6764e20381f` (no release tag) | Apache-2.0 (permissive) | Inactive; 2,606★; last push 2024-09-23 | macOS 13+ (CoreML conv.) | Native `arm64` (ANE/GPU) |
| RMBG-1.4 | https://huggingface.co/briaai/RMBG-1.4 | `lastModified 2026-11-16` (HF `license:other`) | **Gated non-commercial** (custom BRIA terms; commercial use restricted) | Maintained on HF; 184,709 downloads | macOS 13+ (CoreML conv.) | Native `arm64` (ANE/GPU) |
| AltTab | https://github.com/lwouis/alt-tab-macos | `v11.12.0` (`88e404ca3722`) | GPL-3.0 (copyleft; reference only) | Active; 16,714★; push 2026-12-15; rel 2026-12-15 | macOS 10.15+ | Native `arm64` |
| DockDoor | https://github.com/ejbills/DockDoor | `1.42.7` (`e5cedae95f42`) | GPL-3.0 (copyleft; reference only) | Active; 6,749★; push 2026-12-30; rel 2026-12-22 | macOS 14+ | Native `arm64` |
| Ice | https://github.com/jordanbaird/Ice | `0.11.12` (`11edd39115f3`) | GPL-3.0 (copyleft; reference only) | Active; 30,306★; push 2026-10-06 | macOS 14+ | Native `arm64` |
| Hidden Bar | https://github.com/dwarvesf/hidden | `v1.15.0` (`12bfb883f0aa`) | MIT (permissive) | Active; 16,015★; push 2026-12-30; rel 2026-12-27 | macOS 13+ (private bridge on 27) | Native `arm64` |
| Stats | https://github.com/exelban/stats | `v3.1.6` (`54a5e2c10af6`) | MIT (permissive) | Active; 44,352★; push 2026-12-30; rel 2026-12-27 | macOS 10.15+ | Native `arm64` |
| AirBattery | https://github.com/lihaoyun6/AirBattery | `1.6.3` (`134e02f2861f`) | AGPL-3.0 (copyleft; reference only) | Slowing; 3,019★; push 2025-11-02; rel 2025-06-10 | macOS 11+ | Native `arm64` |
| yabai | https://github.com/asmvik/yabai | `v7.1.25` (`b96339d1f8c2`) | MIT (permissive) | Active; 29,931★; push 2026-12-03 | macOS 12–15+ | Native `arm64` (`arm64e` + SIP off for SA) |
| AeroSpace | https://github.com/nikitabobko/AeroSpace | `v0.23.0-Beta` (`0f0fc0e36e61`) | MIT (permissive) | Active; 24,232★; push 2026-12-28; rel 2026-12-24 | macOS 13+ | Native `arm64` |
| SwiftBar | https://github.com/swiftbar/SwiftBar | `v2.1.1` (`cf1bb5a90934`) | MIT (permissive) | Active; 4,920★; push 2026-12-29; rel 2026-08-11 | macOS 12+ | Native `arm64` |
| xbar | https://github.com/matryer/xbar | `v2.1.7-beta` (`d62423905899`) | MIT (permissive) | Stale; 18,089★; last push 2024-09-10 | macOS 10.15+ | Universal / `arm64` |
| Defaults | https://github.com/sindresorhus/Defaults | `9.0.9` (`00a7465a0668`) | MIT (permissive) | Active; 2,509★; push 2026-06-23; rel 2026-06-23 | macOS 12+ | Native `arm64` |
| KeyboardShortcuts | https://github.com/sindresorhus/KeyboardShortcuts | `3.1.0` | MIT (permissive) | Active | macOS 10.15+ | Native `arm64` |

### 0b. Open-source & model candidates — Interop, Dependencies, Packaging, Performance, Security, Limitations & Evidence

| Candidate | Swift Interop | Required Dependencies | Install / Packaging | Performance / Memory | Security Implications | Known Limitations | Evidence |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| libvips | C shim required | glib, expat, libjpeg/png/webp | Homebrew / custom xcframework | Very fast streaming; low RAM | Large C image-codec surface | LGPL dynamic-link + relink burden | `[W][A]` |
| ImageMagick | C shim (`MagickWand`) | zlib, libpng, jpeg, freetype, etc. | Homebrew / custom build | High peak RAM on large images | Broad parser CVE history | Heavy dependency tree; C shim | `[W][A]` |
| OpenCV | C++/ObjC++ wrapper | C++ stdlib, Accelerate/BLAS | Homebrew / xcframework | Fast SIMD; ~30+ MB binary | Large C++ codebase | Overkill for UI image edits | `[W][A]` |
| MetalPetal | ObjC/Swift bridged | Metal, CoreVideo, Accelerate | SPM / CocoaPods | Fast GPU Metal pipeline | Low; local GPU only | Stale since 2024-04; redundant w/ CI | `[W]` |
| FFmpeg | C shim or CLI `Process` | x264/x265/dav1d (codec-dep.) | Homebrew CLI / static libs | Fast hardware/SW transcoding | Media demuxer/decoder CVEs | GPL if `--enable-gpl`; LGPL relink if linked | `[P][W]` |
| HandBrake | CLI / app only | FFmpeg, x264, x265, libass | Standalone app / CLI | Fast batch encode | Media parser surface | GPL-2.0 prohibits MIT linking | `[W][A]` |
| GPAC | C shim / CLI | zlib, openssl (optional) | Homebrew / build | Good MP4 muxing | C parser surface | LGPL-2.1 relink burden; smaller ecosystem | `[W][A]` |
| qpdf | C++ wrapper or CLI | zlib, libjpeg, crypto | Homebrew / build | Fast structural PDF ops | Low; C++ PDF parser | No visual/content-stream redaction | `[W][A]` |
| pdfium-binaries | C API (`fpdfview.h`) | None (self-contained binary) | Prebuilt binary / xcframework | Fast rendering & text extraction | PDF parser attack surface | No redaction API; ~15–25 MB binary | `[W][A]` |
| MuPDF | C API (`mupdf/fitz.h`) | freetype, harfbuzz, openjpeg | Build from source / xcframework | Fast render + real redaction | PDF/font parser surface | AGPL-3.0 infects linked app | `[W][A]` |
| Poppler | C++/GObject or CLI | fontconfig, freetype, cairo | Homebrew (`pdftotext`) | Fast text/render | C++ PDF parser surface | GPL-2.0 prohibits MIT linking | `[V][A]` |
| Tesseract | C API or CLI `Process` | leptonica, traineddata files | Homebrew CLI / xcframework | ~201 ms/page (POC04); +data size | Low; offline OCR | Needs bundled `.traineddata` | `[P][W]` |
| OCRmyPDF | CLI `Process` only | Python, Tesseract, Ghostscript, qpdf | Homebrew / pipx | Heavy multi-process pipeline | Python + GS surface | Unsuitable to bundle (Python runtime) | `[W][A]` |
| SwiftOCR | Native Swift | None | SPM (legacy) | Legacy CPU neural net | Low | Abandoned 2020; inferior to Vision | `[W][A]` |
| GRDB.swift | Native Swift | System `libsqlite3` | SPM | Fast WAL/FTS5; low overhead | Local DB only | Requires `swift-tools-version:6.1` | `[W][A]` |
| SQLite.swift | Native Swift | System `libsqlite3` | SPM | Low overhead | Local DB only | Requires `swift-tools-version:6.1` | `[W][A]` |
| Realm Swift | Native Swift | `realm-core` C++ | SPM | +5–10 MB binary; higher RAM | Local DB (optional AES) | Heavy object-schema overhead | `[A]` |
| rembg | CLI `Process` only | Python, onnxruntime, ~176 MB models | pip / Homebrew | ~1–2 s/image + Python startup | Python runtime + model load | Unsuitable to bundle (Python) | `[W][A]` |
| U-2-Net | CoreML Swift wrapper | CoreML + ~176 MB `.mlmodelc` | Bundled CoreML model | ~100–250 ms ANE | Offline weights | Unmaintained; coarser edges | `[W][A]` |
| BiRefNet | CoreML Swift wrapper | CoreML + ~200 MB `.mlmodelc` | Bundled CoreML model | ~150–400 ms ANE | Offline weights | Large model size (~200 MB) | `[W][A]` |
| DIS | CoreML Swift wrapper | CoreML + ~170 MB `.mlmodelc` | Bundled CoreML model | ~150–300 ms ANE | Offline weights | Inactive repo (2024-09) | `[W][A]` |
| RMBG-1.4 | CoreML Swift wrapper | CoreML + ~176 MB `.mlmodelc` | Bundled CoreML model | ~100–250 ms ANE | Offline weights | **Gated non-commercial** licence | `[W][A]` |
| AltTab | Swift/ObjC app (ref.) | Private/AX APIs | Standalone app | Low-latency window switcher | Screen Recording + AX | GPL-3.0; standalone app | `[W]` |
| DockDoor | Swift/SwiftUI app (ref.) | AX + ScreenCaptureKit | Standalone app | Low-latency dock previews | Screen Recording + AX | GPL-3.0; standalone app | `[W]` |
| Ice | Swift app (ref.) | CGWindow + private menu bridge | Standalone app | Low overhead | Screen Recording + AX | GPL-3.0; macOS 27 menu limits | `[W]` |
| Hidden Bar | Swift app (ref.) | `NSStatusItem` (+ private bridge on 27) | Standalone app | Negligible | Private entitlement on 27 | Private service unusable in MIT/App Store | `[W]` |
| Stats | Swift app (ref.) | IOKit / SMC / CoreAudio | Standalone app | Low background CPU | Hardware sensor reads | Standalone app; reference only | `[W]` |
| AirBattery | Swift app (ref.) | IOKit / private BT | Standalone app | Low | Private BT APIs | AGPL-3.0; reference only | `[W]` |
| yabai | C / CLI `Process` | SIP-disabled SA for full ops | Homebrew daemon/CLI | Fast C daemon | Uses private SkyLight APIs | Violates no-private-API constraint | `[W][A]` |
| AeroSpace | Swift / CLI `Process` | Accessibility permission | Homebrew app/CLI | Fast AX tree | Accessibility permission | Window manager; cannot replace Iume WM | `[W][A]` |
| SwiftBar | Swift app (ref.) | `NSStatusItem` + plugin scripts | Standalone app | Script-dependent | Executes shell plugins | Plugin host, not a library | `[W]` |
| xbar | Go app (ref.) | `NSStatusItem` + plugin scripts | Standalone app | Higher Go runtime RAM | Executes shell plugins | Stale; plugin host | `[W]` |
| Defaults | Native Swift | Foundation `UserDefaults` | SPM | Negligible | Local plist only | Unnecessary for JSON journal | `[W]` |
| KeyboardShortcuts | Native Swift | Carbon / AppKit | SPM | Negligible | Global hotkey registration | Key-combos only; no double-tap `⌥` | `[W][A]` |

*Generic category rows* in §1 (`Path-library wrappers`), §8 (`Drag-and-drop helper libraries`), §10 (`FSEventStream wrapper libraries`), and §11 (`Third-party SwiftUI glass libraries`) represent unselected small/unmaintained wrapper categories with no single recommended project (URL/SHA: N/A; evaluated at category level `[A]`).

### 0c. Native macOS Frameworks & System CLI Baseline (13-field summary)

| Candidate | Source / SDK | Version / Availability | Licence | Maintenance | macOS & `arm64` | Swift Interop & Deps | Install / Packaging | Perf / Memory | Security / Privacy | Known Limitations | Evidence |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| Foundation / AppKit (`FileManager`, `NSWorkspace`, `NSPanel`, `NSUndoManager`, `NSStatusItem`, `NSVisualEffectView`) | Apple `MacOSX27.sdk` | macOS 14+ (AppKit `NSGlassEffectView` 26+) | Apple SDK (proprietary system) | Apple-maintained | macOS 14+, native `arm64` | 1st-class Swift; zero external deps | Built-in OS frameworks | Sub-ms file ops; ~1–2 ms UI; 0 extra binary size | Sandboxed/TCC-compliant; no private APIs | `NSStatusItem` reflow fails on macOS 27; `NSGlassEffectView` requires `@available(macOS 26, *)` | `[P][S][V]` |
| Core Image / ImageIO / CoreGraphics / PDFKit / AVFoundation / VideoToolbox | Apple `MacOSX27.sdk` | macOS 14+ (`export(to:as:)` macOS 15+) | Apple SDK | Apple-maintained | macOS 14+, native `arm64` (HW accel) | 1st-class Swift; zero external deps | Built-in OS frameworks | 3–94 ms video trim/HEVC; hardware-accelerated | Local in-process; no external parsers | PDFKit lacks content-stream redaction (needs bitmap burn-in) | `[P][S]` |
| Vision (`VNRecognizeTextRequest`, `VNGenerateForegroundInstanceMaskRequest`) / ScreenCaptureKit / FSEvents / CGEvent / AX / `sqlite3` | Apple `MacOSX27.sdk` | macOS 14+ (PersonSeg 12+, SCK 12.3+, `SCScreenshotManager` 14+) | Apple SDK (sqlite3 public domain) | Apple-maintained | macOS 14+, native `arm64` (ANE) | 1st-class Swift (`sqlite3` via C import); zero external deps | Built-in OS frameworks | 12–20 ms bg mask; 177 ms OCR; 0.02 ms FTS5 | TCC-gated where required (AX / Screen Recording) | Vision OCR supports 33 langs; `CGWindowListCreateImage` deprecated/error at target 15 | `[P][S][V]` |
| System CLIs (`/usr/bin/sips`, `/usr/bin/avconvert`, `ls`/`find`/`mdfind`/`mdls`, `osascript`, `/usr/bin/sqlite3`) | macOS `/usr/bin/` | Built into macOS 14+ | Apple system binaries | Apple-maintained | macOS 14+, native `arm64` | Invoked via `Process`; zero external deps | Pre-installed on every Mac | 50–2100 ms process spawn + IPC overhead | Runs as child process; `mdfind` misses non-indexed folders | No streaming/in-memory buffers; `avconvert` preset-only; `mdfind` unreliable on custom paths | `[P][V][A]` |
| MediaRemote (Private) | `/System/Library/PrivateFrameworks/MediaRemote.framework` | Private SPI (not in public SDK) | **Disqualified** (App Store / private API policy) | Unstable SPI | Undocumented; `arm64` | Private ObjC symbols (`dlopen`/bridging) | Not linkable via public SDK | Low overhead | **Violates no-private-APIs constraint & App Store policy** | Breaks across macOS releases; **Disqualified** | `[V][A]` |

---

## 1. File navigation, folder hover, type-to-jump, file safety

### Candidates

| Strategy | Candidate | Coverage | Compat | Licence | Reliability | Swift | Perf | Sec/foot | **Score** |
| :--- | :--- | --: | --: | --: | --: | --: | --: | --: | --: |
| A | **FileManager / URL / NSFileCoordinator / bookmarks / replaceItemAt** | 10 | 10 | 10 | 10 | 10 | 10 | 10 | **10.0** |
| B | Path-library wrappers (generic folder-tree libs) | 6 | 8 | 8 | 4 | 6 | 8 | 8 | 6.7 |
| C | `ls`/`find`/`mdfind` CLI | 5 | 9 | 10 | 8 | 5 | 5 | 9 | 7.2 |

**Evidence (POC03, POC09):** hover-level directory listing 0.03 ms median (n=60, 4,680-folder tree); full-depth enumeration 169 ms; in-memory subsequence type-to-jump 3 ms; collision-safe folder naming; plain and security-scoped bookmarks round-trip unsandboxed; 1 MB atomic write 0.7 ms with no `.tmp` residue; `NSFileCoordinator` coordinated write/read OK; `replaceItemAt` with backup after validation OK **[P]**.

**Decision: A (native).** No dependency is justified: the measured costs are far below any interaction budget and the app already persists atomically (`LayoutPersistenceManager`). Type-to-jump is a ~20-line subsequence matcher (POC03) — no fuzzy-search library needed.

---

## 2. Image editing and image processing

| Strategy | Candidate | Coverage | Compat | Licence | Reliability | Swift | Perf | Sec/foot | **Score** |
| :--- | :--- | --: | --: | --: | --: | --: | --: | --: | --: |
| A | **Core Image + ImageIO + CoreGraphics (+ Accelerate vImage)** | 9 | 10 | 10 | 10 | 10 | 9 | 10 | **9.65** |
| B | libvips 8.19.0 (LGPL-2.1) | 9 | 8 | 5 | 9 | 4 | 10 | 6 | 7.55 |
| B | ImageMagick 7.1.2-39 (ImageMagick Licence) | 9 | 8 | 7 | 9 | 3 | 7 | 5 | 7.35 |
| B | OpenCV 5.1.0 (Apache-2.0) | 7 | 8 | 9 | 9 | 3 | 8 | 4 | 7.15 |
| B | MetalPetal 1.25.2 (MIT, stale since 2024-04) | 7 | 8 | 9 | 5 | 7 | 9 | 6 | 7.25 |
| C | `/usr/bin/sips` (system) | 6 | 10 | 10 | 10 | 6 | 6 | 9 | 8.1 |
| C | `magick` CLI (if installed) | 9 | 8 | 7 | 9 | 4 | 6 | 5 | 7.35 |

**Notes.** Core Image gives crop/resize/convert/filters (gaussian/pixellate blur for faces, colour adjustments, compositing for collage); ImageIO gives format read/write (JPEG, PNG, TIFF, HEIC/HEIF, GIF, BMP, WebP read, RAW via ImageIO) without external codecs. `sips` covers a few conversions but not face blur/OCR/collage. `libvips` is fast and memory-light for batches but requires an LGPL-compliant dynamic build, a C shim target and relink provision. **Decision: A**, with `libvips`/`ImageMagick` kept as optional slots only if batch RAW/AVIF throughput becomes a requirement (never embedded in v1).

---

## 3. Video processing and compression

| Strategy | Candidate | Coverage | Compat | Licence | Reliability | Swift | Perf | Sec/foot | **Score** |
| :--- | :--- | --: | --: | --: | --: | --: | --: | --: | --: |
| A | **AVFoundation (`AVAssetExportSession` presets, `AVAssetReader`/`Writer`, `AVAssetImageGenerator`) + VideoToolbox** | 9 | 10 | 10 | 10 | 10 | 9 | 10 | **9.65** |
| C | `/usr/bin/avconvert` (system) | 7 | 10 | 10 | 10 | 7 | 6 | 9 | 8.45 |
| C | FFmpeg CLI (Homebrew/external; LGPL-2.1+ default) | 10 | 8 | 4 | 8 | 4 | 9 | 5 | 7.3 |
| B | FFmpeg libraries (LGPL/GPL) statically linked | 10 | 8 | 3 | 8 | 3 | 9 | 4 | 6.95 |
| B | GPAC 26.07 (LGPL-2.1) | 7 | 7 | 5 | 7 | 3 | 7 | 5 | 6.1 |
| B | HandBrake 1.12.0 (GPL-2.0 app) | 8 | 8 | 2 | 9 | 2 | 9 | 4 | 6.35 |

**Evidence (POC05):** AVAssetExportSession trim 0.5–2.0 s + preset → valid 1.50 s file in 3.4–5.5 ms; HEVC preset → `hvc1` 1.00 s in 91–94 ms; `/usr/bin/avconvert PresetHEVC1920x1080` → `hvc1` 1.50 s in 2.0–2.1 s exit 0; ffmpeg CLI → `avc1` 960×540 in 317–382 ms; all validated with AVFoundation (`playable=true`) and `ffprobe` **[P]**. 22 export presets compatible with the source **[P]** **[S]**.

**Decision: A** for trim/convert/compress through presets and reader/writer pipelines. `/usr/bin/avconvert` is a zero-install fallback for preset-only conversion. FFmpeg is an *optional external CLI* (user-installed; not bundled — avoids LGPL relink obligations on Iume). Note the API migration: `AVAssetExportSession.exportAsynchronouslyWithCompletionHandler` is deprecated (macOS 15) → use `export(to:as:) async` when target allows; availability-gate it **[S]**.

---

## 4. PDF editing, document operations, redaction

| Strategy | Candidate | Coverage | Compat | Licence | Reliability | Swift | Perf | Sec/foot | **Score** |
| :--- | :--- | --: | --: | --: | --: | --: | --: | --: | --: |
| A | **PDFKit (read/render/annotate/merge/split/text/thumbnails) + own burn-in redaction (CoreGraphics)** | 9 | 10 | 10 | 10 | 10 | 9 | 10 | **9.65** |
| B | PDFium (BSD-3; binaries MIT) | 7 | 8 | 9 | 8 | 4 | 8 | 5 | 7.2 |
| B | MuPDF (AGPL-3.0; real redaction engine) | 8 | 8 | 3 | 8 | 3 | 9 | 6 | 6.65 |
| B | qpdf 12.4.4 (Apache-2.0; structural, no redaction) | 5 | 8 | 9 | 9 | 3 | 8 | 6 | 6.85 |
| B | Poppler (GPL-2.0) | 7 | 8 | 3 | 8 | 3 | 7 | 5 | 6.1 |
| C | `qpdf` CLI (Apache-2.0) | 5 | 8 | 9 | 9 | 5 | 6 | 5 | 6.75 |
| C | `pdftotext` / `gs` CLI (GPL-2.0 / AGPL-3.0) | 5 | 8 | 3 | 9 | 5 | 6 | 5 | 5.85 |

**Evidence (POC06):** PDFKit has no content-removal API — a `kPDFMarkupTypeRedact` markup annotation or square annotation is visual only: secret still extractable by `PDFDocument.string` **and** `pdftotext` **[P][S]**. Permanent approach that works: rasterise the redacted page into a bitmap inside a new PDF and copy untouched pages vectorially → secret gone from both extractors; page 2 still selectable; page count/media box preserved; 16.5 KB → 55 KB **[P]**. Redrawing a page through `CGPDFContext` and painting a black rect on top **keeps** text operators (still extractable) **[P]**.

**Decision: A** (PDFKit + own burn-in engine). MuPDF is the only candidate with a real content-stream redaction API but is AGPL-3.0 (whole linked work becomes AGPL) — record as the escape hatch if burn-in's "page loses text" trade-off is unacceptable (owner decision D-04). PDFium is a permissive fallback renderer/extractor; qpdf does not redact.

---

## 5. OCR, indexing and search

| Strategy | Candidate | Coverage | Compat | Licence | Reliability | Swift | Perf | Sec/foot | **Score** |
| :--- | :--- | --: | --: | --: | --: | --: | --: | --: | --: |
| A | **Vision `VNRecognizeTextRequest` (accurate/fast, rev3, 33 languages)** | 9 | 10 | 10 | 10 | 10 | 9 | 10 | **9.65** |
| B | Tesseract 5.5.6 (Apache-2.0) linked | 9 | 9 | 9 | 9 | 5 | 8 | 6 | 8.2 |
| C | Tesseract CLI (Homebrew) | 9 | 9 | 9 | 9 | 5 | 8 | 6 | 8.2 |
| C | OCRmyPDF 17.16.1 (MPL-2.0, Python) | 8 | 7 | 8 | 9 | 2 | 6 | 4 | 6.8 |
| B | SwiftOCR 1.2.1 (Apache-2.0, stale 2020) | 4 | 7 | 9 | 3 | 8 | 6 | 8 | 6.05 |
| A | Spotlight `NSMetadataQuery` / MDItem | 5 | 10 | 10 | 4 | 9 | 9 | 10 | 7.65 |
| A | **System SQLite FTS5 (sqlite3, public domain)** | 9 | 10 | 10 | 10 | 9 | 10 | 8 | **9.45** |
| B | GRDB.swift v7.12.1 (MIT, tools 6.1, macOS 10.15+) | 8 | 10 | 10 | 10 | 9 | 8 | 6 | 8.8 |
| B | SQLite.swift 0.18.0 (MIT, tools 6.1, macOS 12+) | 8 | 10 | 10 | 10 | 8 | 8 | 6 | 8.7 |

**Evidence (POC04):** Vision accurate: 6/6 expected tokens, confidence 1.00, **177 ms warm** (28.8 s on the very first ever request), 33 supported languages; `.fast` 24 ms **[P]**. Tesseract CLI: 6/6 tokens, 201 ms **[P]**. FTS5 created/queried in 0.02–0.24 ms; DB persisted **[P]**. Spotlight on the user's actual screenshot folder: `mdls` could not find the file → not indexed **[V]**.

**Decision: A — Vision for OCR, system SQLite FTS5 for the index, FSEvents for new files.** Tesseract stays an optional external CLI provider for languages Vision lacks (100+ vs 33). No OCRmyPDF (Python). GRDB/SQLite.swift only if a relational ORM becomes desirable (cost: tools-version bump to 6.1 + CI Xcode change).

---

## 6. Background removal

| Strategy | Candidate | Coverage | Compat | Licence | Reliability | Swift | Perf | Sec/foot | **Score** |
| :--- | :--- | --: | --: | --: | --: | --: | --: | --: | --: |
| A | **Vision `VNGenerateForegroundInstanceMaskRequest` (macOS 14+)** | 8 | 10 | 10 | 10 | 10 | 10 | 10 | **9.5** |
| A | Vision `VNGeneratePersonSegmentationRequest` (macOS 12+) | 6 | 10 | 10 | 10 | 10 | 10 | 10 | 9.0 |
| B | BiRefNet → CoreML (MIT) | 9 | 8 | 8 | 7 | 5 | 7 | 4 | 7.3 |
| B | U²-Net → CoreML (Apache-2.0) | 8 | 8 | 8 | 6 | 5 | 7 | 4 | 6.9 |
| B | DIS → CoreML (Apache-2.0, stale 2024-09) | 8 | 8 | 8 | 6 | 5 | 7 | 4 | 6.9 |
| B | RMBG-1.4 → CoreML (gated non-commercial) | 9 | 7 | 4 | 7 | 4 | 7 | 4 | 6.45 |
| C | rembg CLI 2.0.100 (MIT; Python runtime) | 9 | 7 | 7 | 9 | 2 | 6 | 4 | 6.9 |

**Evidence (POC08/08b):** `VNGenerateForegroundInstanceMaskRequest` returned 1–2 instances in 12–20 ms on 15/18 system sample photos; no observation on 3 landscape images ("no salient subject"); synthetic subject cut out correctly (15 ms); masked PNG written via `generateMaskedImage(ofInstances:from:croppedToInstancesExtent:)`; person segmentation returned a 2016×1512 mask in 48 ms warm (1.7 s cold) **[P]**. Quality vs dedicated matting models was **not** compared (no models shipped/offline) — flagged `[A]`.

**Decision: A** as the default engine (zero footprint, offline, fast). A `BackgroundRemovalEngine` protocol leaves a **CoreML slot** (BiRefNet MIT preferred over gated non-commercial RMBG-1.4) for Phase 3 if quality proves insufficient on real portraits.

---

## 7. Window discovery and activation

| Strategy | Candidate | Coverage | Compat | Licence | Reliability | Swift | Perf | Sec/foot | **Score** |
| :--- | :--- | --: | --: | --: | --: | --: | --: | --: | --: |
| A | **Existing Iume: `CGWindowListCopyWindowInfo` + AX `kAXWindowsAttribute` + `NSRunningApplication.activate` + AX raise** | 9 | 10 | 10 | 9 | 10 | 10 | 10 | **9.6** |
| A | `ScreenCaptureKit.SCShareableContent` (previews, macOS 12.3+) | 9 | 9 | 10 | 10 | 9 | 9 | 8 | 9.2 |
| A | `SCScreenshotManager` (macOS 14+) replacing `CGWindowListCreateImage` | 9 | 9 | 10 | 10 | 9 | 9 | 8 | 9.2 |
| B | AltTab / DockDoor code (GPL-3.0) | 9 | 9 | 2 | 9 | 6 | 8 | 5 | 7.15 |
| B | AeroSpace (MIT) / yabai v7.1.25 (MIT, private APIs) | 8 | 8 | 9 | 9 | 7 | 8 | 5 | 7.9 |
| C | `yabai` / `aerospace` / `osascript` (System Events) CLI | 6 | 8 | 9 | 8 | 4 | 4 | 6 | 6.65 |

**Evidence (POC01):** `CGWindowListCopyWindowInfo` returned 103 windows in the final run (49 layer-0 across 12 owners; 111/57/14 in an earlier run) with owner/pid/bounds/layer/number and no TCC permission; only 8/103 carried `kCGWindowName` without Screen Recording; `AXIsProcessTrusted=false` in the CLI harness so AX enumeration was skipped; `CGPreflightScreenCaptureAccess=false`; `NSRunningApplication.activate(Finder)` returned `true` but did not change frontmost in the untrusted CLI context **[P]**. `_AXUIElementGetWindow` and `GetProcessForPID` are already in Iume (`WindowController.swift:7-11`) **[V]**. Approach C (`yabai`/`aerospace`/`osascript` CLI) incurs 50–150 ms subprocess spawn overhead per query/focus, cannot share in-memory window preview buffers, and requires an external daemon or brittle UI scripting **[A]**.

**Decision: A — reuse Iume's existing window intelligence** (the constraint explicitly forbids replacing the window manager with AeroSpace/yabai). Add ScreenCaptureKit as the preview engine behind a protocol; migrate `WindowPreviewCapturer` when the deployment target is raised to 15 (currently `CGWindowListCreateImage` is a compile error at target 15) **[V][S]**.

---

## 8. File-to-window drag and drop

| Strategy | Candidate | Coverage | Compat | Licence | Reliability | Swift | Perf | Sec/foot | **Score** |
| :--- | :--- | --: | --: | --: | --: | --: | --: | --: | --: |
| A | **`NSWorkspace.open(_:withApplicationAt:configuration:)` + AX raise + pasteboard + (optional) CGEvent ⌘V** | 7 | 10 | 10 | 8 | 10 | 10 | 10 | **8.95** |
| A | Own drop destination panel (`NSDraggingDestination` + NSPasteboard file URL) | 9 | 10 | 10 | 10 | 10 | 10 | 10 | 9.75 |
| C | AppleScript `open`/System Events | 5 | 9 | 10 | 6 | 6 | 6 | 8 | 7.0 |
| B | Drag-and-drop helper libraries (generic) | 6 | 8 | 8 | 5 | 5 | 8 | 8 | 6.75 |

**Evidence (POC02/POC03):** `NSWorkspace.open([fileURL], withApplicationAt: helperApp, configuration:)` delivered the URL to the target app in **479 ms**, received file confirmed; cross-process `NSPasteboard` file URL read OK; `CGWarpMouseCursorPosition` moved the cursor without permission; `CGPreflightPostEventAccess=false` in the harness so synthesized mouse-move posts were not applied; the drop-target `NSPanel` registers `public.file-url`, renders, and a mock `NSDraggingInfo` yields the file URL with `.copy` operation **[P]**.

**Decision: A.** There is **no public API to address a particular window** as a drop target: the public route is raise the chosen window via Accessibility (`kAXRaiseAction` + `kAXMainAttribute`) and then `NSWorkspace.open` or pasteboard paste (with CGEvent ⌘V only if post-event access is available — Accessibility permission normally grants it for an app). This is documented as acceptance risk R5.

---

## 9. Menu bar management and contextual information

| Strategy | Candidate | Coverage | Compat | Licence | Reliability | Swift | Perf | Sec/foot | **Score** |
| :--- | :--- | --: | --: | --: | --: | --: | --: | --: | --: |
| A | **`NSStatusItem` (own item) + tracking areas + NSEvent hover** | 8 | 10 | 10 | 10 | 10 | 10 | 10 | **9.5** |
| A | Separator-length reflow trick (public; **macOS ≤26 only**) | 8 | 7 | 10 | 8 | 9 | 10 | 10 | 8.65 |
| A | Hidden Bar 1.15's native visibility on macOS 27 (**private framework + private entitlement — Disqualified**) | 9 | 7 | 10 | 8 | 4 | 9 | 5 | 7.8 |
| B | Hidden Bar 1.15.0 (MIT) code | 8 | 9 | 9 | 9 | 7 | 8 | 6 | 8.15 |
| B | Ice 0.11.12 (GPL-3.0) | 9 | 9 | 2 | 8 | 6 | 8 | 5 | 7.0 |
| A | EventKit / IOPS / CoreAudio info providers | 7 | 10 | 10 | 10 | 10 | 10 | 9 | 9.15 |
| A | MediaRemote (private framework — **Disqualified**, Lic/Policy=0) | 7 | 8 | 0 | 6 | 5 | 9 | 4 | 5.65 |
| C | AppleScript Music/Spotify now-playing | 5 | 9 | 10 | 6 | 6 | 6 | 7 | 6.9 |

**Evidence (POC07):** own status item created and removed successfully (button window frame 55×33, `NSStatusBar.system.thickness=22`, `autosaveName='Item-0'`, `isVisible` API); other apps' status items visible in `CGWindowListCopyWindowInfo` at layer 26 (e.g. `Vorssaint` x=645 w=179), the menu bar window at layer 24; **inflating own item length to 3000 on macOS 27.0.1 shifted no other item** **[P]**. Hidden Bar's own docs (v1.13.4 / macOS 27.2.1) state macOS hides some system items anyway, and its `MenuBarEngineFactory` uses a native visibility bridge backed by a private service (`MenuBarClientCore.VisibilityRestrictionError`, "private entitlement") on macOS 27, while the App Store sandboxed build cannot **[W]**. `NSStatusItem.visible` docs: own item only, "even if it is obscured by the application menu" **[S]**. `NSCalendarsFullAccessUsageDescription` needed for EventKit macOS 14 `requestFullAccessToEvents:` **[S]**. IOPS power-source API present in IOKit headers **[S]**. `kAudioHardwarePropertyDefaultOutputDevice` present in CoreAudio headers **[S]**. MediaRemote.framework exists at `/System/Library/PrivateFrameworks/` but is not in the public SDK (**Disqualified**: Licence/Policy = 0) **[V]**. IOBluetooth public headers expose no battery API (only an SDP attribute constant) **[S]**.

**Decision: A for own tray + info providers; the separator-length trick is the public route to "dishonest" hiding on macOS ≤26; macOS 27 degraded behaviour documented as owner decision D-01.** Ice/DockDoor/AltTab used as behaviour references only (GPL-3.0).

---

## 10. Screenshot and file collection

| Strategy | Candidate | Coverage | Compat | Licence | Reliability | Swift | Perf | Sec/foot | **Score** |
| :--- | :--- | --: | --: | --: | --: | --: | --: | --: | --: |
| A | **FSEvents / DispatchSource vnode watch + `com.apple.screencapture location` + Downloads + NSDraggingSource** | 9 | 10 | 10 | 10 | 10 | 10 | 10 | **9.75** |
| A | Spotlight `NSMetadataQuery` / `kMDItemIsScreenCapture` | 5 | 10 | 10 | 4 | 9 | 9 | 10 | 7.65 |
| C | `mdls` / `mdfind` CLI | 4 | 10 | 10 | 4 | 5 | 6 | 9 | 6.6 |
| B | `FSEventStream` wrapper libraries (generic) | 8 | 9 | 7 | 6 | 6 | 9 | 7 | 7.5 |

**Evidence:** `defaults read com.apple.screencapture` on this Mac: `location = "/Users/bves/Developer/Projects/ScreenShot"` (a **custom** path, not `~/Desktop`) **[V]**; `mdls` could not find a real screenshot file in that folder and `mdfind` returned nothing → Spotlight cannot be relied on **[V]**; `kMDItemIsScreenCapture` did not appear in the CoreSpotlight/Metadata headers searched **[S]**. OCR text search for captured files proven via Vision + FTS5 (POC04) **[P]**.

**Decision: A — FSEvents on the runtime-configured screenshot location + Downloads, own OCR/FTS5 index.** Watch for new image files, classify screenshot-like names (`Screenshot …`/`Screen Shot …`) and AirDrop arrivals (Downloads + quarantine xattr heuristic `[A]`); the shelf is an `NSPanel` at the screen edge using `NSDraggingSource` to drag items out.

---

## 11. Floating panels, animations and visual themes

| Strategy | Candidate | Coverage | Compat | Licence | Reliability | Swift | Perf | Sec/foot | **Score** |
| :--- | :--- | --: | --: | --: | --: | --: | --: | --: | --: |
| A | **NSPanel non-activating + NSVisualEffectView + NSAnimationContext/CoreAnimation/CADisplayLink** | 9 | 10 | 10 | 10 | 10 | 10 | 10 | **9.75** |
| A | Liquid Glass — `NSGlassEffectView` / `glassEffect` (macOS 26+) | 9 | 7 (availability-gated at target 14) | 10 | 10 | 10 | 9 | 9 | 9.1 |
| A | Custom Core Image/Metal glass shader (edge refraction on 14–15) | 7 | 10 | 10 | 7 | 7 | 8 | 7 | 8.0 |
| B | Third-party SwiftUI glass/visual-effect libraries (generic) | 5 | 8 | 8 | 4 | 7 | 7 | 7 | 6.35 |
| C | External dialog/overlay CLIs (`swiftDialog` / `osascript`) | 2 | 8 | 9 | 7 | 3 | 3 | 7 | 5.4 |

**Evidence (SDK):** `NSGlassEffectView` and `NSGlassEffectContainerView` are `API_AVAILABLE(macos(26.0))`; `effectIsInteractive` is macOS 27.0; SwiftUI `glassEffect(_:in:)` and `GlassEffectContainer` are `@available(macOS 26.0, *)` **[S]**. Iume already ships `NSVisualEffectView` wrapper (`Overlays.swift:1573`) and CADisplayLink animation; POC03 rendered its non-activating floating `NSPanel` drop panel **[P][V]**. Approach C (`swiftDialog` / `osascript`) spawns a separate blocking/activating process that cannot host Iume's interactive non-activating floating shelf, CADisplayLink spring animations, or live drag-and-drop targets **[A]**.

**Decision: A.** Implement six looks as a `MorphTheme` enum → material/level/blur/tint parameters; on macOS 26+ use system glass (`NSGlassEffectView`/`glassEffect`) for "Liquid glass"/"Clear"/"Glass"; on 14–15 fall back to `NSVisualEffectView` materials plus an optional own edge-highlight shader. No third-party UI dependency.

---

## 12. Persistence, operation history and Undo

| Strategy | Candidate | Coverage | Compat | Licence | Reliability | Swift | Perf | Sec/foot | **Score** |
| :--- | :--- | --: | --: | --: | --: | --: | --: | --: | --: |
| A | **`NSUndoManager` + atomic Codable journal + hash + recoverable undo store** | 10 | 10 | 10 | 10 | 10 | 10 | 10 | **10.0** |
| A | SwiftData / Core Data (macOS 14+) | 7 | 10 | 10 | 8 | 8 | 8 | 9 | 8.45 |
| B | GRDB.swift v7.12.1 (MIT) | 8 | 10 | 10 | 10 | 9 | 8 | 6 | 8.8 |
| B | SQLite.swift 0.18.0 (MIT) | 8 | 10 | 10 | 10 | 8 | 8 | 6 | 8.7 |
| B | Realm Swift (Apache-2.0) | 6 | 9 | 8 | 7 | 8 | 7 | 5 | 7.1 |
| C | `/usr/bin/sqlite3` / `git` CLI | 5 | 10 | 10 | 9 | 4 | 4 | 8 | 7.2 |

**Evidence (POC09):** journal-first move then action (hash intact), sibling edit leaves original hash unchanged, `undoLast` restores source and parks the derived file in an undo store, atomic journal decodes cleanly after rewrite, security-scoped bookmark persists and resolves, `replaceItemAt` with backup after validation **[P]**. `Data.write(options: .atomic)` and `NSUndoManager` are public Foundation APIs **[S]**. Approach C (`/usr/bin/sqlite3` or `git` CLI) adds subprocess spawn latency per operation/undo, cannot integrate natively with in-memory `NSUndoManager`, and complicates security-scoped bookmark persistence when `libsqlite3` is already available in-process **[A]**.

**Decision: A** — JSON journal + `NSUndoManager` + FTS5 only for full-text. A relational store (GRDB.swift `v7.12.1`) is a Phase 3 option if history grows; SwiftData is viable (macOS 14+) but adds schema-migration weight Iume does not need yet.

---

## 13. Trigger (double-tap ⌥) and hover monitoring

| Strategy | Candidate | Coverage | Compat | Licence | Reliability | Swift | Perf | Sec/foot | **Score** |
| :--- | :--- | --: | --: | --: | --: | --: | --: | --: | --: |
| A | **CGEvent tap `.flagsChanged` (listen-only) + existing `NSEvent` mouse monitor** | 10 | 10 | 10 | 10 | 10 | 10 | 10 | **10.0** |
| A | `NSEvent.addGlobalMonitorForEvents` only | 7 | 10 | 10 | 9 | 10 | 10 | 10 | 9.1 |
| B | Hotkey libraries (e.g. `sindresorhus/KeyboardShortcuts` 3.1.0, MIT) | 7 | 9 | 9 | 9 | 9 | 9 | 7 | 8.3 |
| C | External hotkey/HID CLIs (`skhd` / `karabiner_cli` / `hidutil`) | 4 | 7 | 9 | 8 | 3 | 4 | 4 | 5.7 |

**Evidence (POC10):** `CGEvent.tapCreate(.listenOnly, flagsChanged|mouseMoved)` succeeded even with `CGPreflightListenEventAccess=false`; `NSEvent.addGlobalMonitorForEvents` returned an active monitor; the double-tap Option detector logic returned press1=false, second=true, slowSecond=false; `NSEvent.mouseLocation` works permission-free; Iume already runs a CGEvent tap and a mouseMoved monitor **[P][V]**. The pointer-context resolution via `AXUIElementCopyElementAtPosition` + `kAXURLAttribute` needs Accessibility (already granted by Iume users) — not executed in the untrusted CLI harness **[S][A]**. Approach C (`skhd` / `karabiner_cli` / `hidutil`) cannot cheaply stream per-frame hover coordinates or sub-200 ms double-tap modifier state without IPC overhead, separate daemon lifecycle, and extra Input Monitoring/Accessibility grants **[A]**.

**Decision: A** — add `.flagsChanged` handling to the existing event-tap infrastructure (or a second listen-only tap), a pure `DoubleTapModifierDetector`, and reuse the existing mouse monitor. No library.

---

## 14. Overall ranked candidate comparison

Weighted scores from the per-capability tables, strictly sorted descending by recalculated weighted score (grouping the *recommended* stack and the strongest non-disqualified alternatives):

| Rank | Candidate stack | Weighted | Verdict |
|---:|:---|--:|:---|
| 1 | Native-first stack (all winning A rows: 9.5–10.0) | **9.65–10.0** | **Recommended** |
| 2 | Native + system SQLite FTS5 (§5) | **9.45** | Included in stack |
| 3 | Native + ScreenCaptureKit previews (§7) | **9.20** | Included (Phase 2 engine slot) |
| 4 | Native + GRDB.swift v7.12.1 (§5 / §12) | **8.80** | Optional (requires tools 6.1 bump) |
| 5 | Native + `/usr/bin/avconvert` (§3) | **8.45** | Built-in CLI fallback |
| 6 | Native + Tesseract CLI (§5 OCR languages) | **8.20** | Optional external CLI slot |
| 7 | Native + libvips 8.19.0 (§2 large-format/batch) | **7.55** | Fallback only (LGPL dynamic link) |
| 8 | Native + CoreML matting model (BiRefNet MIT, §6) | **7.30** | Upgrade path |
| 9 | Native + FFmpeg CLI (§3) | **7.30** | Optional external CLI |
| 10 | Native + PDFium renderer (§4) | **7.20** | Fallback |
| 11 | Native + MuPDF redaction (AGPL-3.0, §4) | **6.65** | Escape hatch (D-04; AGPL risk) |

### Disqualified candidates (excluded from ranking regardless of score)

| Candidate | Weighted | Disqualification reason |
| :--- | --: | :--- |
| Hidden Bar 1.15 native macOS 27 visibility bridge (§9) | 7.80 | Uses private framework & private entitlement (`MenuBarClientCore.VisibilityRestrictionError`); violates no-private-API & MIT/App Store constraints |
| MediaRemote now-playing (§9) | 5.65 | Private framework (`/System/Library/PrivateFrameworks/MediaRemote.framework`, Lic/Policy = 0); violates public-SDK constraint |
| RMBG-1.4 CoreML model (§6) | 6.45 | Gated non-commercial licence (`license:other`); blocks MIT commercial redistribution |

**Bottom line:** none of the optional libraries beats the native-first stack on weighted score inside Iume's constraints (macOS 14 target, no new runtime dependencies, no private APIs, MIT distribution, offline). They remain scoped as protocol-backed slots with explicit licence notes in `LICENSE_AUDIT.md`.

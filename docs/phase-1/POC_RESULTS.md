# Proof-of-Concept Results — Phase 1

**Environment for every run:** macOS 27.0.1 (build 26A434), arm64 (Apple Silicon), Swift 6.4.2 (`swift-driver` 1.168.6), Command Line Tools SDK (`MacOSX27.sdk`), 1 display 1470×956 @2×.
**Build target of every POC:** `arm64-apple-macos14.0` (Iume's declared deployment target) — `swiftc -O -swift-version 5 -target arm64-apple-macos14.0`.
**Location:** `experiments/phase1-poc/` — completely separate from `Sources/`; no Iume source file exists in this directory and no Iume file was modified.
**Runner:** `experiments/phase1-poc/run_all.sh` (compiles all POCs, runs them, writes `results/run_summary.txt`).
**Last full run:** 2026-12-31T16:59:25Z — **11/11 PASS**, 40 s wall clock (TCC-enabled shell; prior TCC-disabled run: 2026-12-30T23:57:51Z — **11/11 PASS**, 26 s; intermediate verification run: 2026-12-31T16:54:01Z — **11/11 PASS**, 35 s).
**Raw outputs:** `experiments/phase1-poc/results/` (`poc01_…txt`, `poc02_…txt`, …, `poc03_drop_panel.png`, `poc06_redacted_page1.png`, `poc08_masked_*.png`, `github_candidates.tsv`).

**Harness permission caveat (applies to all POCs):**
- **Prior run (`2026-12-30T23:57:51Z`):** POCs were executed as ad-hoc CLI binaries from a shell that was **not** Accessibility-trusted and had **not** been granted Screen Recording:

```
AXIsProcessTrusted=false  CGPreflightScreenCaptureAccess=false  CGPreflightPostEventAccess=false  CGPreflightListenEventAccess=false
```

- **Re-run (`2026-12-31T16:54:01Z` / `16:59:25Z`):** Executed from a TCC-enabled shell environment where all four flags were `true`:

```
AXIsProcessTrusted=true   CGPreflightScreenCaptureAccess=true   CGPreflightPostEventAccess=true   CGPreflightListenEventAccess=true
```

Both sets of observations are recorded below. ScreenCaptureKit (`SCShareableContent`) remains unexercised in the harness even when `CGPreflightScreenCaptureAccess=true`. Each POC entry states exactly what ran and what did not.

---

## POC 01 — Window enumeration and activation

- **Source:** `pocs/poc01_window_enumeration.swift` · **Output:** `results/poc01_window_enumeration.txt`, `results/poc01_windows.json`.
- **Objective:** confirm which public window APIs work without TCC; measure what is visible with and without Screen Recording; check activation.
- **Procedure:** enumerate all windows (`CGWindowListCopyWindowInfo` `.optionOnScreenOnly`+`.optionAll`); histogram by layer; group layer-0 by owner; list `NSWorkspace.runningApplications`; attempt AX enumeration (if trusted); call `NSRunningApplication.activate()` on Finder and poll `NSWorkspace.frontmostApplication`; check Screen-Recording preflight.
- **Results:**
  - `CGWindowListCopyWindowInfo`:
    - Prior TCC-disabled run: **103 windows total (111 in an earlier run), 4 on-screen, 49 layer-0 across 12 owners** (Brave Browser, Ghostty, FreeMilk, Finder…). `kCGWindowName` present for only **8/103** windows (8/111 in the earlier run); AX enumeration skipped (`AXIsProcessTrusted=false`, expected `-25211`). **[P]**
    - TCC-enabled re-run (`2026-12-31T16:59:25Z`): **84 windows total, 8 on-screen, 39 layer-0 across 8 owners** (Brave Browser×17, Ghostty×6, Finder×6, WindowManager×3, CursorUIViewService×3, AutoFill×2, Vorssaint×1, Cloudflare WARP×1). `kCGWindowName` present for **84/84** windows; **AX windows read: 4** (Finder + Brave Browser windows). **[P]**
  - Layer histogram includes desktop layers (`-2147483626` … `-2147483602`), normal `0`, and menu-bar layers 24/26 — see POC07.
  - `NSWorkspace`: 3–4 regular apps (Finder, Brave Browser, Ghostty[, FreeMilk]); frontmost Brave Browser.
  - `activate(Finder)` → `true` in both runs, but `frontmostApplication` remained Brave (Finder had no open window). Not a contradiction of Iume's in-app focus path (which also uses AX + SLPS). **[P]**
  - ScreenCaptureKit (`SCShareableContent`) not exercised in harness.
- **Failure conditions:** no GUI session (`CGSessionCopyCurrentDictionary()` returned nil inside FreeMilk's sandbox before running unconfined — all POCs were run unconfined to obtain WindowServer access) **[V]**.
- **Limitations:** no AX data (permission); no ScreenCaptureKit data.
- **Screenshots/artefacts:** `poc01_windows.json` (full window list with bounds/layer/alpha/onScreen).

---

## POC 02 — File delivery to a target application

- **Sources:** `pocs/poc02_file_delivery.swift`, `pocs/poc02_helper_app.swift` (a tiny receiver app bundle `POC02Helper.app`, bundle id `com.iume.poc02helper`, `application(_:open:)` logs received URLs).
- **Output:** `results/poc02_file_delivery.txt`.
- **Objective:** prove that a file can be delivered to a specific target application with public APIs, and test which non-TCC routes work.
- **Procedure:**
  1. Write a temp file `deliver-me.txt`.
  2. `NSWorkspace.shared.open([fileURL], withApplicationAt: helper.app, configuration: {activates=false, addsToRecentItems=false})`; wait for completion; poll whether the helper recorded the URL.
  3. Put the file URL on `NSPasteboard.general` and launch the helper binary with `--read-pasteboard` in a second process; verify it reads the URL.
  4. `CGWarpMouseCursorPosition` and a posted `mouseMoved` CGEvent; compare cursor location before/after.
- **Results:**
  - `NSWorkspace.open` completion: launched `com.iume.poc02helper` after **479 ms** (prior run) / **96 ms** (2026-12-31T16:59:25Z re-run); helper received `…/deliver-me.txt` — **YES**. **[P]**
  - Cross-process pasteboard read: the helper read the file URL. **[P]**
  - Cursor warp applied (`true`); posted mouse move **not** applied when `CGPreflightPostEventAccess=false` (prior run), and **applied (`true`)** when `CGPreflightPostEventAccess=true` (re-run). **[P]**
  - Activation step: helper had already quit in the prior run (skipped) and `activate(target helper)` returned `true` in the `16:59:25Z` re-run (`false` in `16:54:01Z` when it had already exited).
- **Failure conditions:** posting synthetic events (⌘V / simulated drag) requires post-event access; in the app this comes with Accessibility.
- **Limitations:** does not demonstrate targeting a *specific window* — no public API exists; the public recipe is "raise window via AX, then open/paste" (documented as acceptance risk R5).
- **Evidence for:** F5 (file→window), `NSWorkspace.open` route; no private API.

---

## POC 03 — Folder hover navigation

- **Source:** `pocs/poc03_folder_navigation.swift` · **Output:** `results/poc03_folder_navigation.txt`, `results/poc03_drop_panel.png`.
- **Objective:** verify the performance and mechanics of hover-driven folder traversal, type-to-jump, bookmarks, atomic writes and a drop-target panel.
- **Procedure:** build a synthetic tree of 4 levels × 8 branches (**4,680 folders, 14,040 files**); time `contentsOfDirectory` per folder (n=60); time a full-depth enumeration; time in-memory subsequence search over all folder names; collision-safe folder creation; plain + security-scoped bookmark round-trips; 1 MB atomic write; `NSFileCoordinator` coordinate write/read; build a `NSPanel(styleMask: [.borderless, .nonactivatingPanel])` with a `DropView` registering `.fileURL`, render it to PNG; feed a mock `NSDraggingInfo` drop and read URLs back.
- **Results:**
  - Hover-level listing: **median 0.03 ms, p95 0.05 ms, max 0.42 ms**.
  - Full-depth enumeration: **4,680 folders in 169.4 ms**.
  - Type-to-jump: `Fld3-4` → 512 hits in **3.0 ms**; `folder-2-7` → 64 hits 3.0 ms; `fl-1-3` → 8 hits 2.8 ms.
  - Collision-safe naming: `New Folder` → `New Folder 2`.
  - Plain bookmark round-trip OK (1,152 B, stale=false); security-scoped bookmark round-trip OK (860 B); read-only security-scoped OK.
  - 1 MB `write(options: .atomic)`: **0.7 ms**, on-disk 1,000,000 bytes, no `.tmp` residue.
  - `NSFileCoordinator` write+read OK.
  - Drop panel rendered: `results/poc03_drop_panel.png` (22,808 B); registered types `public.file-url`; mock drop → operation `1` (`.copy`), URLs `["New Folder"]`.
- **Failure conditions:** folder access in TCC-protected locations (Desktop/Documents/Downloads) may prompt when run from a real app **[A]**.
- **Screenshots:** `results/poc03_drop_panel.png` (420×300 rounded dark panel with drop prompt text).
- **Limitations:** no real Finder drag session (would need Accessibility); the mock `NSDraggingInfo` exercises our drop handler, not macOS drag delivery.

---

## POC 04 — OCR extraction and search

- **Source:** `pocs/poc04_ocr_search.swift` · **Output:** `results/poc04_ocr_search.txt`.
- **Objective:** compare Apple Vision OCR with Tesseract; validate a persistent FTS5 search index.
- **Procedure:** render a 1400×900 test document with six known lines via CoreText → PNG; run `VNRecognizeTextRequest` `.accurate` and `.fast` (en-US, language correction) with timing; list supported languages; run Homebrew `tesseract` CLI on the same image; create a SQLite FTS5 virtual table, insert three documents (OCR text + 2 synthetic), run MATCH queries.
- **Results:**
  - Vision `.accurate`: **6/6 expected tokens** (`INVOICE`, `2026-0042`, `MorphGlass`, `Juniper`, `1,240.00`, `2027-01-15`), confidence 1.00 on every line, **176.6 ms warm**; very first `.accurate` request on this machine (earlier run, cold) took **28.8 s**. `.fast`: 6 lines, **23.9 ms**. Supported languages: **33** (`en-US, fr-FR, it-IT, de-DE, es-ES, pt-BR, zh-Hans, zh-Hant, yue-Hans, yue-Hant, ko-KR, ja-JP, …`).
  - Tesseract CLI: exit 0, **200.9 ms**, 6/6 tokens, 193 chars output.
  - FTS5: `invoice` → invoice.pdf (0.24 ms); `Juniper` → receipt-juniper.txt, invoice.pdf (0.02 ms); `background` → notes.md, invoice.pdf (0.02 ms); **`2026-0042` → 0 hits** (FTS5 tokeniser splits on the hyphen — requires a quoted phrase or custom tokeniser); DB persisted (24,576 bytes).
- **Failure conditions:** none.
- **Limitations:** Vision accuracy measured only on a rendered, clean, high-contrast document; real photos/screenshots are harder. Vision is on-device as far as the API goes; an offline run (Wi-Fi off) is a Phase 2 check **[A]**.
- **Evidence for:** F2.5, F6.4, the whole OCR/index recommendation; Tesseract optional slot.

---

## POC 05 — Video editing and output validation

- **Source:** `pocs/poc05_video.swift` · **Output:** `results/poc05_video.txt`.
- **Objective:** verify AVFoundation trim/transcode, validate output programmatically, and compare with system `avconvert` and Homebrew `ffmpeg`.
- **Procedure:** generate a 3 s 640×360 30 fps H.264 clip with `AVAssetWriter`; probe via `AVURLAsset`; export trim 0.5–2.0 s with `AVAssetExportPreset960x540`; export 1.0 s with `AVAssetExportPresetHEVCHighestQuality`; run `/usr/bin/avconvert --preset PresetHEVC1920x1080 --start 0.5 --duration 1.5`; run `ffmpeg -ss 0.5 -t 1.5 -vf scale=960:540 -c:v libx264`; probe every output with AVFoundation and `ffprobe`.
- **Results:**
  - Source: 3.00 s, `avc1`, 640×360, 615 kbps, playable.
  - AVAssetExportSession 960×540 preset + trim: status 3 (completed), **3.4–5.5 ms** across runs (3.4 ms in `16:59:25Z` re-run), 134,025 B, duration 1.50 s, 640×360 (preset does not upscale), `avc1`, 512 kbps, playable.
  - AVAssetExportSession HEVC preset: **89.8–94.2 ms** across runs (89.9 ms in `16:59:25Z` re-run), 145,324 B, 1.00 s, `hvc1`, 1,150 kbps, playable.
  - `avconvert PresetHEVC1920x1080`: exit 0, **2,027.9–2,092.3 ms** across runs (2,091.5 ms in `16:59:25Z` re-run), 228,849 B, 1.50 s, `hvc1`, 1,212 kbps, playable.
  - `ffmpeg` (libx264): exit 0, **191.0–382.4 ms** across runs (191.0 ms in `16:59:25Z` re-run), 93,804 B, 960×540, `avc1`, 492 kbps; `ffprobe` confirms `codec_name=h264 width=960 height=540 duration=1.500000`.
  - 22 `AVAssetExportSession` presets compatible with the source.
- **Failure conditions:** none after fixing non-interactive stdin handling (`poc05_video.swift` now passes `-nostdin` to `/opt/homebrew/bin/ffmpeg` and sets `p.standardInput = FileHandle.nullDevice` so `run_all.sh` never stops on `SIGTTIN` when launched from a non-interactive shell without `< /dev/null`; verified by running `bash experiments/phase1-poc/run_all.sh` directly).
- **Limitations:** synthetic source only; no audio track; AVFoundation export of long/high-res sources not timed; the deprecation (`exportAsynchronously` → `export(to:as:)` macOS 15+) was compiled with a warning only because the target is 14.
- **Evidence for:** F2.7; exclusive use of AVFoundation for default video ops; `/usr/bin/avconvert` and FFmpeg as optional external slots.

---

## POC 06 — Permanent PDF redaction

- **Source:** `pocs/poc06_pdf_redaction.swift` · **Output:** `results/poc06_pdf_redaction.txt`, `results/poc06_redacted_page1.png`.
- **Objective:** prove that a visual overlay is not redaction and that a reproducible burn-in technique removes text from extraction.
- **Procedure:** build a 2-page PDF with CoreText text (page 1: `CONFIDENTIAL REPORT`, `SECRET-TOKEN-12345`, `Public summary…`; page 2: `Page two stays selectable…`). Check extraction with `PDFDocument.string` and `/opt/homebrew/bin/pdftotext`. (A) add a black filled square `PDFAnnotation`. (B) rasterise page 1 at 2× into a bitmap, paint the black box, write the bitmap as page 1 of a new PDF, copy page 2 via `drawPDFPage` (vector). (C) draw page 1 into a `CGPDFContext`, paint black rect on top. Re-check extraction of all three.
- **Results:**

| Variant | PDFKit string contains secret | `pdftotext` contains secret | Notes |
| :--- | :---: | :---: | :--- |
| Source | true | true | 2 pages, 16,525 B |
| A — black annotation overlay | **true** | **true** | not redaction |
| B — burn-in page 1, copy page 2 | **false** | **false** | page 2 text still extractable (`Page two` true in both); pages = 2; media box 612×792 preserved; page 1 extracted string is empty (page is an image); size 55,237 B |
| C — CGPDFContext redraw + black rect | — | **true** | content operators copied |

- **Screenshot:** `results/poc06_redacted_page1.png` — page 1 thumbnail shows the black redaction bar where the secret was.
- **Failure conditions:** none.
- **Limitations:** page 1 text becomes non-selectable after burn-in (trade-off); no OCR text layer was added back; only one redaction rectangle was tested; border/annotation removal not needed on burn-in path.

---

## POC 07 — Menu bar API restrictions

- **Source:** `pocs/poc07_menu_bar.swift` · **Output:** `results/poc07_menu_bar.txt`.
- **Objective:** measure what a third-party app can do with `NSStatusItem` and what it can see of other apps' status items on macOS 27.
- **Procedure:** snapshot status-bar window list (`CGWindowListCopyWindowInfo`, layers 20…30); create an `NSStatusItem` with title "POC7"; record frame, `isVisible`, `autosaveName`, `NSStatusBar.system.thickness`; set `length = 3000`; re-snapshot and diff; restore; remove item.
- **Results (two runs recorded):**
  - Baseline (both runs): 3 windows — `Vorssaint` x=0 w=2 (layer 26), Window Server x=0 w=1470 (layer 24 = menu bar), `Vorssaint` x=645 w=179 (layer 26).
  - `NSStatusBar.system.thickness = 22.0`; own button window frame `(863, 923, 55, 33)` (AppKit coords), `visible=true`, `autosaveName='Item-0'` (both runs).
  - **Run A (and `2026-12-31T16:59:25Z` re-run):** with the item at normal length and after `length = 3000`, the snapshot stayed the same 3 windows; no shift at all (`status windows shifted by inflation: []`).
  - **Run B (final):** while the item existed, the snapshot showed **6** windows — extra layer-24 “menu bar” windows at x=-2983, -1449, 85, 1619 and the two `Vorssaint` items appearing at 645/1619 — i.e. macOS 27’s menu-bar window copies/transients make a single snapshot noisy; after `length = 3000` the snapshot returned **exactly the baseline 3-window layout** (x=0 / x=645), i.e. **no other item was pushed off-screen**.
  - Conclusion: on macOS 27.0.1 the legacy separator-length reflow did **not** occur in either run; the status bar is replicated/transient while an item is being created (treat menu-bar window snapshots as noisy, diff only stable layouts).
  - Removed item cleanly.
- **Failure conditions:** none (snapshot noise noted above).
- **Limitations:** only the current API (`NSStatusItem.length`) tested; AX inspection of other items not exercised (no trust); macOS 14–26 behaviour is taken from Hidden Bar's documented engine **[W]**, not measured here.
- **Evidence for:** F3; **D-01**.

---

## POC 08 / 08b — Background removal

- **Sources:** `pocs/poc08_background_removal.swift`, `pocs/poc08b_foreground_scan.swift` · **Outputs:** `results/poc08_background_removal.txt`, `results/poc08b_foreground_scan.txt`, `results/poc08_masked_*.png` (16 masked images).
- **Objective:** verify Vision macOS 14 foreground-instance masking, person segmentation, timing and behaviour when no subject exists.
- **Procedure:** run `VNGenerateForegroundInstanceMaskRequest` and `VNGeneratePersonSegmentationRequest` on system sample photos (Monument Valley / Big Sur previews and the 16 Photo-Book preview photos) plus a synthetic image (red apple-like disc on a gradient); when instances exist, produce the masked image with `generateMaskedImage(ofInstances:from:croppedToInstancesExtent:)` and save PNG.
- **Results:**
  - **15 of 18** system sample photos produced **1–2 instances in 12–20 ms** each; 3 photos (landscape, no salient subject) returned "no observation" (one was the first-ever call at 92 ms). In the earlier POC08 run the Monument Valley photo-book image gave no observation after a 1.9 s cold call, and the Big Sur Coastline thumbnail gave none in 12 ms.
  - Synthetic subject: **1 instance, 15 ms**, masked PNG saved and visually verified — background removed, subject retained (`results/poc08_masked_synthetic-apple.png`).
  - `VNGeneratePersonSegmentationRequest`: mask 2016×1512, **48 ms warm** (1.7 s cold), returned on all inputs incl. both POC08 landscape images (people-only).
  - Masked PNGs written for every observation (`results/poc08_masked_*.png`).
- **Failure conditions:** image without a salient subject → `req.results?.first` may be nil → UI must handle "nothing found".
- **Limitations:** quality vs dedicated matting models (BiRefNet etc.) **not compared**; offline behaviour not explicitly tested; no real portrait tested (system sample photos only).

---

## POC 09 — File safety, history and undo

- **Source:** `pocs/poc09_file_safety.swift` · **Output:** `results/poc09_file_safety.txt`.
- **Objective:** verify a journal-first file operation model with undo, atomicity, bookmarks and validated replacement.
- **Procedure:** write a file; append a `Codable` journal entry, atomically persist the journal, then move; create a sibling "edit" (original untouched); undo each step (reverse move; park derived file in an undo store); check SHA-256; rewrite journal atomically; security-scoped bookmark round-trip; validate-then-`replaceItemAt` with backup.
- **Results:** move journaled + executed (source gone, dest exists, hash intact); sibling edit leaves original hash unchanged; undo restores source with identical hash, parks the derived file (undo store count 1), sibling gone; journal atomic rewrite decodes cleanly; security-scoped bookmark (856 B) resolves stale=false; `replaceItemAt` after validation content `9,9,9` with backup created.
- **Failure conditions:** none.
- **Limitations:** crash-recovery reconciliation on launch is a design task for Phase 2 (not executed as a kill test); undo-store is simulated by a temp folder (in the app it is Application Support).

---

## POC 10 — Trigger and hover monitoring

- **Source:** `pocs/poc10_trigger_monitor.swift` · **Output:** `results/poc10_trigger_monitor.txt`.
- **Objective:** verify double-tap-modifier detection logic, global monitors, event tap creation and permission-free pointer APIs.
- **Procedure:** run the pure `DoubleTapModifierDetector` state machine on synthetic flagsChanged sequences; `NSEvent.addGlobalMonitorForEvents([.mouseMoved, .flagsChanged, .leftMouseDown])`; `CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap, options: .listenOnly, mask: flagsChanged|mouseMoved)`; run run-loop 2 s; read `NSEvent.mouseLocation`, `NSScreen.screens`.
- **Results:** detector: press1=false, second=true, slow=false (expected); global monitor returned **active**; listen-only **CGEvent tap created** (both with `CGPreflightListenEventAccess=false` in the prior run and `true` in the `2026-12-31T16:59:25Z` re-run); events observed in 2 s: 0 (no user input needed for the POC); `NSEvent.mouseLocation` (1164.6, 551.5 prior / 1469.0, 288.0 re-run) works permission-free; screens `["1470.0x956.0@2.0"]`.
- **Failure conditions:** none.
- **Limitations:** no live keypress was generated, so event delivery through the tap was not observed; in Iume the tap already receives events under Accessibility trust.

---

## Cross-POC summary

| POC | Runs? | Evidence type | Permission-limited? |
| :--- | :---: | :--- | :---: |
| 01 window enumeration & activation | ✅ | live CGWindowList (84–111 windows), NSWorkspace, AX (4 windows when trusted), activation attempt | ScreenCaptureKit |
| 02 file delivery | ✅ | live delivery (96–479 ms), pasteboard cross-process, cursor warp, posted move (when trusted) | — (when trusted) |
| 03 folder hover navigation | ✅ | live timings, bookmarks, atomic write, coordinator, panel render, mock drop | real Finder drag |
| 04 OCR + search | ✅ | live Vision/Tesseract timings & accuracy, FTS5 index | — |
| 05 video | ✅ | live generation, export, validation, 3 engines compared | — |
| 06 PDF redaction | ✅ | live PDF creation, three redaction approaches, two extractors, thumbnail | — |
| 07 menu bar | ✅ | live status item + window-list measurement | AX inspection of items |
| 08/08b background removal | ✅ | live Vision masks on 18 `PictureBook2015*` PNGs + 1 synthetic subject (plus 2 system images in `08`) | — |
| 09 file safety | ✅ | live journal/undo/hash/bookmark/replace | — |
| 10 trigger monitor | ✅ | detector logic, monitor/tap creation, pointer APIs | live event delivery |

**Conclusion of POC phase:** every mandated risk has been investigated with runnable code and recorded results; the four permission-limited areas are explicitly listed and carry into Phase 2 as the first things to re-run inside the installed Iume app (which already has Accessibility).

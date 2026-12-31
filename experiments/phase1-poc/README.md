# Phase 1 proof-of-concepts (isolated experiments)

Everything here is research-only: it does **not** import, modify or restructure Iume production code.
Each POC is a standalone Swift file compiled with `swiftc -O -swift-version 5 -target arm64-apple-macos14.0` (Iume's deployment target) and run from a GUI session.

## Run

```bash
cd experiments/phase1-poc
bash run_all.sh          # compiles every POC, runs it, writes results/run_summary.txt
```

`run_all.sh` must be started from a process attached to the GUI/WindowServer session (a normal terminal does this; a sandboxed helper may not).
The run creates, for ~2 s, one `NSStatusItem` (POC07), briefly warps the pointer by ~12 px (POC02) and tries to activate Finder (POC01) — all restored afterwards.

## Layout

| Path | Purpose |
| :--- | :--- |
| `pocs/poc01_window_enumeration.swift` | Window enumeration (CGWindowList/AX/NSWorkspace), activation attempt, permission preflight |
| `pocs/poc02_file_delivery.swift` + `poc02_helper_app.swift` | File delivery to a target app (`NSWorkspace.open`), cross-process pasteboard, cursor/event rights |
| `pocs/poc03_folder_navigation.swift` | Folder traversal timings, type-to-jump, bookmarks, atomic write, NSFileCoordinator, drop-panel render + mock drop |
| `pocs/poc04_ocr_search.swift` | Vision OCR (.accurate/.fast) vs Tesseract CLI, SQLite FTS5 index & search |
| `pocs/poc05_video.swift` | AVAssetWriter source, AVAssetExportSession trim/HEVC, avconvert CLI, ffmpeg CLI, AVFoundation + ffprobe validation |
| `pocs/poc06_pdf_redaction.swift` | Visual overlay vs burn-in vs vector redraw; PDFKit + pdftotext extraction checks; page thumbnail |
| `pocs/poc07_menu_bar.swift` | NSStatusItem surface + status-item window discovery + separator-length reflow measurement |
| `pocs/poc08_background_removal.swift` | Vision foreground instance mask + person segmentation |
| `pocs/poc08b_foreground_scan.swift` | Foreground mask scan over system sample photos + synthetic subject |
| `pocs/poc09_file_safety.swift` | Journal-first move/edit, undo, atomic journal, bookmark round-trip, validated replaceItemAt |
| `pocs/poc10_trigger_monitor.swift` | Double-tap ⌥ detector logic, global monitor, CGEvent tap creation, pointer/screen APIs |
| `run_all.sh` | Compile + run everything, write `results/run_summary.txt` |
| `fetch_candidates.sh` | Pulls GitHub metadata for every open-source candidate → `results/github_candidates.tsv` |
| `results/` | Outputs: text logs, JSON window list, masked PNGs, panel render, redacted page thumbnail, candidate metadata |
| `build/` | Compiled binaries and compile logs (generated) |

## Host used

macOS 27.0.1 (26A434), arm64, Swift 6.4.2, Command Line Tools SDK. Full results and caveats: `docs/phase-1/POC_RESULTS.md`.

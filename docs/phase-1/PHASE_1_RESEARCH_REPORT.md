# Phase 1 — Open-Source Technology Research & Feasibility Report

**Project:** Iume (`https://github.com/Bvesroy/Iume`) — macOS 14+ window manager (Swift 6 + Rust strip engine, MIT).
**Target feature set:** MorphGlass 1.1.0 (`https://morphglass.app/#inside`) — file-drop folder navigation, quick file edits (photo/video/PDF), menu-bar tidy + contextual info, window finder, drop-file-into-window, screenshot/AirDrop shelf, join windows (`#m-melt`, new in v1.1.0), six visual looks, double-tap ⌥ trigger, undo-safe file operations.
**Phase:** 1 (research & feasibility only — no production code changed).
**Date:** 2026-12-31.
**Host used for verification:** macOS 27.0.1 (build 26A434), arm64 (Apple Silicon), Swift 6.4.2 (Command Line Tools SDK `MacOSX27.sdk`; SDKs 14.5 / 15.5 / 26.5 also installed), no full Xcode installed.
**Repository state examined:** branch `main`, HEAD `6b1ed60` (2026-12-15, "docs: add 3-word folder description"), **plus a large uncommitted working tree** (40 files changed, +3,731 / −2,008 — see §2.4).

---

## 0. Evidence convention

Every material claim in this document is tagged:

| Tag | Meaning |
| :--- | :--- |
| **[V]** | Verified directly on this Mac during Phase 1 (POC run, SDK header read, `defaults read`, `gh api`, repo file read). |
| **[S]** | Verified from the installed macOS SDK headers (availability annotations, deprecations, API surface). |
| **[W]** | Verified from the cited public repository / release / licence file via GitHub or Hugging Face API on 2026-12-30/31. |
| **[P]** | Backed by a runnable proof-of-concept in `experiments/phase1-poc/` with recorded output in `experiments/phase1-poc/results/`. |
| **[A]** | Assumption or inference — explicitly flagged, to be closed in Phase 2. |

---

## 1. Executive summary

**Verdict: PASS — Phase 1 complete, no disqualifying blocker for the recommended stack.**

1. **A native-first stack covers every MorphGlass capability** with Apple frameworks already available at Iume's declared macOS 14 deployment target: **Core Image / ImageIO** (image edits), **AVFoundation** (video), **PDFKit + CoreGraphics** (PDF, with an own burn-in redaction engine), **Vision** (OCR, face detection, foreground mask / background removal), **Accessibility + CoreGraphics window list** (window intelligence; already in Iume), **NSStatusItem** (menu bar), **NSVisualEffectView / NSPanel** (panels, themes; **NSGlassEffectView / SwiftUI `glassEffect`** on macOS 26+), **SQLite FTS5** via the system library (search index), **FSEvents** (file watches), **NSUndoManager + an atomic JSON journal** (history/undo), and a **CGEvent tap / NSEvent global monitor** for the double-tap ⌥ trigger (Iume already runs a CGEvent tap).
2. **Only one new runtime dependency is plausibly justified, and none is required for v1**: no third-party library must be linked to deliver the full feature list. Optional slots are defined for **FFmpeg CLI** (exotic codecs), **Tesseract** (OCR languages beyond Vision's 33), a **CoreML matting model** (BiRefNet / U²-Net) and **GRDB.swift** — each behind a protocol boundary, each off by default.
3. **Licence safety is clean for the recommended stack**: Apple frameworks impose no redistribution obligations; the system SQLite (public domain) needs none. Every candidate with copyleft (Ice, DockDoor, AltTab, HandBrake = GPL; MuPDF, AirBattery = AGPL; FFmpeg/libvips/gpac = LGPL; Poppler = GPL) is either *reference-only* (read for behaviour, not linked) or *optional/external-CLI*, so Iume's MIT distribution stays MIT.
4. **Ten proof-of-concepts ran to completion** (11 binaries; all passed) and answered the eight mandated risk questions with measured numbers (see §8 and `POC_RESULTS.md`): permanent PDF redaction verified with PDFKit **and** `pdftotext`; OCR 6/6 tokens at 177 ms warm (Vision) vs 201 ms (Tesseract); foreground-instance mask 12–20 ms on 15/18 sample photos; AVFoundation HEVC trim/transcode validated with `ffprobe`; window enumeration via `CGWindowListCopyWindowInfo` (57 layer-0 windows / 14 owners) and `NSWorkspace.open` file delivery to a target app proven end-to-end.
5. **Three macOS-platform facts materially shape Phase 2** and must be accepted by the owner:
   - **Menu bar:** third-party apps can fully hide *other* apps' status items with public APIs **only up to macOS 26** (the separator-length trick). **macOS 27 removed that mechanism**; the open-source reference (Hidden Bar 1.15) now uses a **private framework + private entitlement** for native visibility, and our POC confirmed that inflating an `NSStatusItem.length` on macOS 27.0.1 no longer shifts other items **[P]**. Under the "no private APIs" constraint, macOS 27 support for "tidy menu bar" is degraded (own-item tray + AX-driven best effort), not full.
   - **Window previews / names:** `CGWindowListCreateImage` is **deprecated in macOS 14 and obsoleted in macOS 15** (`SCREEN_CAPTURE_OBSOLETE(10.5,14.0,15.0)`) — a compile error when the deployment target is raised to 15 **[S]**. Iume's `WindowPreviewCapturer` uses it today. ScreenCaptureKit (`SCScreenshotManager`, macOS 14+) is the replacement and needs **Screen Recording** permission, which Iume currently does not request.
   - **Contextual menu-bar data:** next-meeting (EventKit) and battery (IOPS) and audio-output switching (CoreAudio) are public; **"now playing" (MediaRemote)**, **per-bud AirPods battery**, and **per-app energy** have **no public API** — they are private-framework or approximation territory.
6. **All Phase 0 features have a recommended implementation approach** (`FEATURE_ENGINE_MAPPING.md`), all existing Iume capabilities are mapped to *preserve / reuse* (nothing in Iume is replaced or restructured), and no production file was modified.

**Phase 1 gate:** all eight required deliverables exist in `docs/phase-1/` (9 `.md` files total: 8 deliverables + `README.md` index), evidence is recorded (GitHub API metadata in `experiments/phase1-poc/results/github_candidates.tsv`, POC outputs in `experiments/phase1-poc/results/`), technical risks are documented (§12), and every feature has a recommendation. **Unresolved blockers:** none that stop Phase 2 — five owner decisions are carried into Phase 2 (§13, `D-01…D-05`).

---

## 2. Phase 0 baseline (what Iume already is)

### 2.1 Phase 0 document corpus

No file named "Phase 0" exists in the repository. The Phase 0 audit and feature inventory are the following committed documents, all read for this phase:

| Document | Lines | Role |
| :--- | ---: | :--- |
| `IUME_COMPLETE_INVENTORY.md` | 912 | Complete feature/issue/capability inventory (the de-facto Phase 0 feature inventory: §§9–11 API evaluation & shipped/partial features, §15 known issues, §18 roadmap) **[V]** |
| `docs/FEATURE_MAP.md` | 120 | Shipped features + gaps (P0–P4) |
| `docs/audit/01…11-*.md` | ~3,000 | Architecture map, ranked defects, baseline, phase plan, verification |
| `docs/REVERSE_ENGINEERING_MASTER_SPEC.md` | 290 | Full reverse-engineering spec (modules, physics, invariants) |
| `docs/FEASIBILITY_REPORT.md`, `docs/COMPATIBILITY.md`, `docs/PERMISSIONS.md`, `docs/SHORTCUTS.md` | — | Platform evaluation, compatibility matrix, permission model |
| `issue.md` (566), `INSTRUCTIONS.md` (231), `CHANGELOG.md` (403) | — | Issue registry, fix history |
| `README.md` | 203 | Product & build overview (macOS 14+, Swift 6, Rust engine, MIT) |

### 2.2 Repository shape (verified)

- `Package.swift`: `swift-tools-version: 6.0`, `platforms: [.macOS(.v14)]`, targets `CIumeEngine` (C shim), `IumeCore` (framework, links `libiume_engine.a`), `Iume` (executable, `LSUIElement=true` accessory app), `IumeLiveTest`, `IumeCoreTests`. **Zero external package dependencies** **[V]**.
- `crates/iume_engine/`: dependency-free Rust static library (layout math, springs, magnetic seams, FFI) — 36 Rust tests (`cargo test --release` verified; docs cite 30).
- Source tree: 60 Swift files, 33,909 lines in `Sources/`; `IumeCore` subsystems (18): Models, LayoutEngine, Registry, Permissions, Discovery, Observer, Controller, Interaction (`MouseStateKeeper.swift`), Display, Space, Shortcuts, Settings, Diagnostics, UI, Workspace, Persistence, Physics, Engine.
- `Resources/Info.plist`: bundle `com.iume.Iume`, `LSMinimumSystemVersion 14.0`, `LSUIElement = true`; only privacy strings present are `NSAppleEventsUsageDescription` and `NSAccessibilityUsageDescription`. **No `NSCalendarsFullAccessUsageDescription`, no `NSPhotoLibraryUsageDescription`, no `NSDesktopFolderUsageDescription`/`NSDocumentsFolderUsageDescription`/`NSDownloadsFolderUsageDescription`** yet **[V]**.
- `Resources/Iume.entitlements`: hardened-runtime style (`allow-jit`, `allow-unsigned-executable-memory`, `disable-library-validation`); **App Sandbox is NOT enabled** **[V]**.
- CI (`.github/workflows/ci.yml`): macOS 15 runner, Xcode 16 selected (Swift 6), Rust build, `swift build -c release`, scroll-lock verify, audit tests.

### 2.3 Existing capabilities that map onto MorphGlass (reuse candidates)

| Iume capability | Where | What MorphGlass needs | Verdict |
| :--- | :--- | :--- | :--- |
| AX window enumeration + classification | `Sources/IumeCore/Discovery/WindowDiscovery.swift:153` (`discoverWindows`), `:283` (`fetchCGWindowCatalog`), `:24` (`WindowClassifier`) | Find an app's windows (incl. minimised) for the window finder | **Reuse as-is** |
| Window focus/raise | `Sources/IumeCore/Controller/WindowController.swift:1438` (`focus`: private `_SLPSSetFrontProcessWithOptions` + AX `kAXRaiseAction` + `NSRunningApplication.activate()`) | Bring a chosen window forward before delivering a file | **Reuse** (note private SLPS symbols already in use) |
| Window thumbnails | `Sources/IumeCore/UI/WindowPreviewCapturer.swift:54` (`CGWindowListCreateImage`) | Window previews in the Dock hover list / drop target | **Reuse now; migrate to ScreenCaptureKit before deployment target 15** |
| AX observers / window events | `Sources/IumeCore/Observer/WindowObserver.swift` | Window lifecycle for the finder | **Reuse** |
| Global hotkeys (Carbon) | `Sources/IumeCore/Shortcuts/ShortcutManager.swift:196` (`RegisterEventHotKey`) | Remappable trigger chords | **Reuse** (add new `ShortcutAction`s) |
| Global mouse monitor & cursor warp | `Sources/IumeCore/Controller/InteractionManager.swift:52` (`NSEvent.addGlobalMonitorForEvents(.mouseMoved)` in `startFocusFollowsMouseMonitoringIfNeeded` at `:50`), `:119-125` (`CGWarpMouseCursorPosition` / `CGAssociateMouseAndMouseCursorPosition`) | Hover detection for edges / menu bar / Dock | **Reuse the pattern** |
| Drag/resize interaction state | `Sources/IumeCore/Interaction/MouseStateKeeper.swift` | Track active drag/resize state across pointer contexts | **Reuse** |
| CGEvent tap | `Sources/IumeCore/Controller/ScrollController.swift:2154` (`CGEvent.tapCreate`) | Double-tap ⌥ detection | **Reuse** (add flagsChanged handling) |
| `NSStatusItem` menu bar item | `Sources/IumeCore/UI/StatusBarController.swift:23` | Menu bar tray/anchor | **Reuse** |
| Floating non-activating panels | `Sources/IumeCore/UI/Overlays.swift:197` (`NonActivatingOverlayPanel`), `:1641`, `:1881` (`NSPanel`) | Hover panels, shelf, quick-action HUD | **Reuse** |
| `NSVisualEffectView` wrapper | `Sources/IumeCore/UI/Overlays.swift:1573` | Glass/translucent looks | **Reuse; add Liquid Glass (macOS 26+) via availability gate** |
| Accessibility permission management | `Sources/IumeCore/Permissions/PermissionManager.swift:53` (`checkPermission`), `:93` (`startAXWatchdog`) | Pointer context, window actions | **Reuse** |
| Settings store (UserDefaults) | `Sources/IumeCore/Settings/SettingsStore.swift` (1116 lines) | New settings keys for all MorphGlass features | **Extend** |
| Layout persistence (atomic JSON) | `Sources/IumeCore/Persistence/LayoutPersistenceManager.swift` | Journal/undo persistence pattern | **Reuse pattern** |
| HUD/overlay controllers, sound engine | `MinimapHUDController`, `LaunchHUDController`, `HudSoundEngine`, `TabMotionProfile` (`Sources/IumeCore/UI/TabMotion.swift:8`) | Animation & feedback vocabulary | **Reuse** |
| Multi-display geometry | `DisplayManager`, `NSScreen` caching in `WorkspaceManager.cachedScreen(for:)` | Edge shelves on every display | **Reuse** |

### 2.4 Known gaps and risks found while inspecting the tree

1. **Large uncommitted working tree (with active compile error)** — `git diff --stat` at inspection: 40 files changed, +3,731/−2,008 (SettingsView, WorkspaceManager, LayoutEngine, shortcuts, minimap HUDs, etc.) plus 3 untracked entries (`WorkspaceTabBar.swift`, `docs/phase-1/`, `experiments/`). Notably, `Sources/IumeCore/Controller/ScrollController.swift:256,1069` currently fails to compile (`error: type 'SettingsStore' has no member 'applicationDefaults'`). Phase 2 must snapshot/commit/fix this before touching anything (`git status`: `main` is 1 commit ahead of `origin/main`) **[V]**.
2. **Private APIs already in production** (note for the "avoid private APIs" constraint — this applies to *new* code, existing code unchanged): `_AXUIElementGetWindow` and `GetProcessForPID` (`WindowController.swift:7-11`), `CGSDisableUpdate`/`SLS*`/`_SLPSSetFrontProcessWithOptions`/`SLPSPostEventRecordTo` via `dlsym` (`WindowController.swift:647-700`), CGS space APIs (`SpaceManager.swift:22-50`) **[V]**.
3. **Deprecated window capture API** — `WindowPreviewCapturer.swift:54` calls `CGWindowListCreateImage`, which is *unavailable* when compiling for macOS 15+ **[S][V]**.
4. **No Screen Recording, Vision, PDFKit, AVFoundation video, FSEvents, drag-and-drop, EventKit, IOPS or CoreAudio usage exists today** (grep over `Sources/` returned nothing for those; only `AVFoundation` is imported for `HudSoundEngine`) **[V]**. All MorphGlass engines are net-new modules.
5. **`Info.plist` lacks the privacy strings** the new features need (Calendar, Photos-library not needed if using file URLs, file-provider folders not needed outside sandbox). These must be added before the features can request permission.
6. **Inventory vs code drift**: `IUME_COMPLETE_INVENTORY.md` §11.7 (Privacy/Packaging) says "no Screen Recording" but `WindowPreviewCapturer` already depends on `CGWindowListCreateImage` (which needs Screen Recording to return other apps' pixels since macOS 10.15) **[V][A — behaviour without permission not measured]**.
7. **`swift-tools-version: 6.0`**: libraries requiring Swift 6.1 tools (GRDB 7, SQLite.swift 0.18) would force a tools-version bump and a CI Xcode change (CI currently selects Xcode 16 / Swift 6.0) **[S][W]**.
8. **Active P0/P1 defects (`docs/audit/02-static-findings.md` & `04-baseline.md`)**: `D01` `maxOffset` shrink mid-spring, `D02` `settle()` with `snapToColumn == false` leaving `isMoving == true` forever, `D03` loop-mode eligibility mismatch, `D04` raw 1:1 touch packet stutter, `D05` `lastAppliedFrames` intent cache without read-back, `D06` one-way `.strip` gesture latch (across `ScrollController`/`WindowController`/`WorkspaceManager`), plus an unbuilt/unverified `ScrollController.swift`/`SpringState.swift` rewrite in the dirty working tree **[V]**.
9. **Unwired `SMAppService` Launch at Login** (`IUME_COMPLETE_INVENTORY.md` §9 & §15 #7): `SettingsView` writes `UserDefaults` only without wiring `SMAppService.mainApp` **[V]**.
10. **CLT `SwiftUIMacros.StateMacro` full-Xcode requirement & baseline test status**: `swift build` and `swift test` fail under Command Line Tools alone (55 errors: missing `SwiftUIMacros.StateMacro` plugin for `@State` in `MinimapHUDChrome.swift`, `MinimapLoopCarouselView.swift`, `Overlays.swift`, `SettingsView.swift`, `StripOverviewView.swift`, `WorkspaceTabBar.swift`). `python3 tools/scroll_lock.py verify -v` passes; `scripts/audit/run-all-tests.sh` passes 3/4 suites — `[1/4] Layout Suite` (95 checks), `[3/4] Window Pipeline & AX Reliability Suite` (44 checks), `[4/4] Rust Engine Parity Suite` (`cargo test --release`: 36 passed) — while `[2/4] Physics & Scroll Resampling Suite` fails due to the dirty `ScrollController.swift:256,1069` compile error **[V]**.

---

## 3. MorphGlass feature decomposition

From `morphglass.app/#inside`, `#looks`, `#safe` (fetched 2026-12-31) **[V]** — every marketed behaviour, decomposed into testable capabilities:

| # | MorphGlass feature | Capabilities required |
| :--- | :--- | :--- |
| **F1** | **Drop into any folder** | Drag-session detection from Finder; hover-panel window at pointer; recursive folder listing on hover (≥0.5 s dwell); per-file-type destination memory; type-to-jump substring search at any depth with file in hand; create-new-folder without dropping; final move (file system move, undoable) |
| **F2** | **Quick file edits** (double-tap ⌥ on a file → context menu) | Trigger detection; pointer-context resolution (file URL under pointer); **photo**: crop & resize, convert, remove background / give portrait a new background, blur faces, copy words out (OCR), make collage; **video**: turn into a GIF, trim, join, speed up, get it under a size, keep only the sound, remove the sound (plus convert/compress); **PDF**: redact (permanent removal in copy), sign, combine, pick pages, shrink, add a password, copy all the text (plus edit/convert); every edit writes a **new sibling file**, original untouched; Undo note; all offline |
| **F3** | **Tidy menu bar** | Collapse other status items under an arrow; drip-down reveal on hover; drag the tray to a screen edge; edge reveal (with song, battery, next meeting above); per-icon contextual "drip" info: **clock** (next meeting + world clock), **battery** (time left + top energy app), **sound** (AirPods charge + switch to speakers), **now playing** song (`#m-drag` / `#safe`, Music Automation) |
| **F4** | **Find a window** | Hover a Dock icon → enumerate that app's windows incl. minimised; thumbnails (or names without Screen Recording); type-to-filter; click to activate that exact window |
| **F5** | **Drop a file into any window** | Drag a file over a Dock icon → that app's windows appear as drop targets; drop → deliver file to that window; window returns to its place |
| **F6** | **Catch screenshots & AirDrops** | Watch screenshot location (`com.apple.screencapture location`) and AirDrop drop point (Downloads); land at screen edge instead of desktop (move/collect); hover shelf reveals; OCR text search across old captures; drag out into any app |
| **F7** | **Six looks** | Liquid glass, Clear, Glass, Smoke, Paper, Solid — app-wide appearance for all panels/menus; edge-refracting glass on macOS 26+ |
| **F8** | **One shortcut: double-tap ⌥** (remappable) | Global modifier double-tap detection that types nothing; context dispatch by pointer location: on a file → actions; on a folder → contents; on a Dock app → windows; on the menu bar → menu-bar apps; at a screen edge → screenshots/AirDrops |
| **F9** | **Safe with your files** | Original stays (edits are siblings); Undo for every edit/move; nothing uploaded (offline); no Full Disk Access; permissions limited to: pointer context (Accessibility), Screen Recording (window pictures), Downloads (AirDrop move), plus Calendar / Music on demand |
| **F10** | **Join windows (`#m-melt`, *new in v1.1.0*)** | Bring one window up to another, slow down and let go → glass joins so they move & resize together (pull away to unjoin); drag outer glass to resize all proportionally; pick layout (Columns, Grid, One big window, Bento); minimise one → all melt into Dock & restore joined; save as a named "frame" reopened from screen edge |

---

## 4. Feature-to-technology mapping (summary)

Full detail with alternatives, scores and rationale lives in `TECHNOLOGY_COMPARISON.md`, `MACOS_API_FEASIBILITY.md`, and `FEATURE_ENGINE_MAPPING.md`. This is the recommended answer per capability:

| Capability | Recommended engine | Why (evidence) | Fallback (optional slot) |
| :--- | :--- | :--- | :--- |
| F1 Folder traversal / hover / type-to-jump | **Native**: `FileManager` + `URLResourceValues` + in-memory subsequence search + `NSFileCoordinator` + `replaceItemAt` + security-scoped bookmarks | POC03: hover listing 0.03 ms median; full-depth enumeration 4,680 folders in 169 ms; type-to-jump 3 ms; atomic write 0.7 ms; coordinator + bookmarks round-trip OK **[P]** | — |
| F1/F5 Drag & drop destination panel | **Native**: `NSPanel` (non-activating, `.floating`, `canJoinAllSpaces`) + `registerForDraggedTypes([.fileURL])` | POC03: panel renders; mock `NSDraggingInfo` drop extracts the file URL **[P]** | — |
| F2 Image edits (crop/resize/convert/blur/collage) | **Native**: Core Image + ImageIO + CoreGraphics | Zero dependency; ImageIO reads JPEG/PNG/HEIC/TIFF/GIF/BMP/WebP/RAW; Core Image has blur/pixellate/scale; collage is CG drawing | libvips (LGPL-2.1) only if large-batch RAW/AVIF pipeline is needed — C bridge + relink obligation |
| F2 Face blur | **Native**: Vision `VNDetectFaceRectanglesRequest` + Core Image blur | On-device, no dependency; same Vision stack as OCR | — |
| F2 Background removal & portrait bg replacement | **Native**: Vision `VNGenerateForegroundInstanceMaskRequest` (macOS 14+) [+ `VNGeneratePersonSegmentationRequest`] + Core Image `CIBlendWithMask` / `CISourceOverCompositing` for portrait background replacement | POC08/08b: instance mask 12–20 ms per photo, 15/18 sample photos produced instances, synthetic subject cut out correctly; zero model shipping **[P]** | CoreML matting model slot (BiRefNet MIT / U²-Net Apache-2.0) behind `BackgroundRemoving` protocol if quality insufficient |
| F2 OCR ("copy the words out") | **Native**: Vision `VNRecognizeTextRequest` (`.accurate`, 33 languages, revision 3) | POC04: 6/6 tokens, 177 ms warm (28.8 s first-ever cold load), confidence 1.00; ~24 ms `.fast` **[P]** | Tesseract 5.5.6 (Apache-2.0) external CLI slot for languages beyond Vision's 33 (6/6 tokens, 201 ms) **[P]** |
| F2 Video edits (GIF, trim, join, speed, target size, audio) | **Native**: AVFoundation (`AVAssetExportSession` presets, `AVMutableComposition` join / track strip, `scaleTimeRange` speed-up, `AVAssetReader`/`AVAssetWriter` target-size bitrate, `AVAssetImageGenerator` + `ImageIO` animated GIF) | POC05: trim 0.5–2.0 s + preset export 3.4–5.5 ms; HEVC export 91–94 ms; outputs validated (duration/size/codec `hvc1`/`avc1`, playable) **[P]** | `/usr/bin/avconvert` system CLI (POC: 2.0–2.1 s, HEVC 1080p preset, validated); optional **FFmpeg CLI** for exotic codecs (LGPL/GPL build care) |
| F2 PDF edits (redact, sign, combine, pick pages, shrink, password, copy text) | **Native**: PDFKit (`PDFAnnotation` ink/sign, `insert`/`removePage` combine & pick, `PDFDocumentWriteOption` password encryption, `PDFDocument.string` copy text) + ImageIO/CG downsampling (shrink) + own **burn-in redaction** via `CGPDFContext` + page rasterise | POC06: visual overlay leaves text extractable (PDFKit *and* pdftotext still find `SECRET-TOKEN-12345`); burn-in removes it from both while keeping other pages vector; 16.5 KB → 55 KB; page size preserved **[P]** | MuPDF (AGPL-3.0) = real content-stream redaction but AGPL; PDFium (BSD-3) render/extract only, no redaction |
| F3/F6.5 FTS index for OCR'd captures | **Native**: system `libsqlite3` FTS5 (`unicode61`) + own Swift wrapper | POC04: FTS5 available and queries in 0.02 ms; zero dependency; persisted DB **[P]** | GRDB.swift (MIT) / SQLite.swift (MIT) if a full ORM is wanted (both need swift-tools 6.1) |
| F3 Menu bar tray | **Native**: `NSStatusItem` (own item), `NSStatusBarButton`, tracking areas, `NSEvent` monitors | POC07: own item window frame (863,923,55,33), `isVisible`, `autosaveName`; status items visible to others as layer-26 windows (x=645,w=179) **[P]** | For hiding *other* apps' items: separator-length trick (public, **works ≤ macOS 26 only** — on macOS 27 POC showed no reflow; Hidden Bar uses a private entitlement there) |
| F3 Context info | **Native**: EventKit (next meeting, macOS 14 full-access API), IOPS power sources (battery), CoreAudio output-device switch (sound) | SDK headers verified **[S]** | "Now playing" = private `MediaRemote` (exists at `/System/Library/PrivateFrameworks/MediaRemote.framework` **[V]**) or AppleScript Automation; AirPods per-bud battery = private/undocumented; top-energy app = approximation via `proc_pid_rusage` |
| F4 Window finder | **Native (existing Iume)**: AX `kAXWindowsAttribute` (+ minimized), `CGWindowListCopyWindowInfo`, `NSRunningApplication`, `AXUIElementPerformAction(kAXRaiseAction)`; thumbnails via **ScreenCaptureKit** (macOS 14+) | POC01: 49–57 layer-0 windows across 12–14 owners enumerated via CGWindowList; names need Screen Recording (8/103 had names); AX needs Accessibility **[P]** | Reference implementations only: AltTab / DockDoor (both GPL-3.0 — read, don't copy) |
| F5 File→window delivery | **Native**: `NSWorkspace.open(_:withApplicationAt:configuration:)` for app-targeted open; pasteboard (`NSPasteboard` file URL) + AX raise + (optional) synthesized ⌘V via CGEvent | POC02: `NSWorkspace.open` delivered the file URL to a target app in 479 ms; cross-process pasteboard read OK; `CGWarpMouseCursorPosition` works without permission; CGEvent **posting** requires post-event access (`CGPreflightPostEventAccess=false` here) **[P]** | — (no public API targets a specific window; raise-then-open/paste is the only public route) |
| F6 Screenshot/AirDrop shelf | **Native**: FSEvents (`FSEventStreamCreate`) or vnode `DispatchSource` on the configured screenshot folder + Downloads; `NSDraggingSource` to drag out | POC: `defaults read com.apple.screencapture` returned a **custom location** (`/Users/bves/Developer/Projects/ScreenShot`) — must be read at runtime **[V]**; Spotlight `mdls` could not find files there → **don't rely on Spotlight** **[V]** | — |
| F7 Looks & animations | **Native**: `NSVisualEffectView` materials + `NSGlassEffectView` / `glassEffect` (macOS 26+), `NSAnimationContext`, Core Animation, `CADisplayLink` | SDK: `NSGlassEffectView` macOS 26.0+, `effectIsInteractive` 27.0+, `glassEffect` macOS 26.0+ **[S]**; Iume already ships `NSVisualEffectView` wrapper and display-link animation **[V]** | optional custom Metal/CoreImage shader for the "liquid glass edge refraction" on macOS 14–15 |
| F8 Trigger + pointer context | **Native**: CGEvent tap `.flagsChanged` (listen-only) or `NSEvent.addGlobalMonitorForEvents`, existing `mouseMoved` monitor; AX hit-test (`AXUIElementCopyElementAtPosition`) + `kAXURLAttribute` for the file under the pointer; `CGWindowList` for window under pointer | POC10: listen-only tap created; global monitor active; double-tap detector logic verified; `NSEvent.mouseLocation` works permission-free **[P]** | — |
| F9 History / undo / persistence | **Native**: `NSUndoManager` + operation journal (`Codable`, atomic writes, hash check, move-to-undo-store semantics), `replaceItemAt`, security-scoped bookmarks | POC09: journal-first move, sibling edit, undo restore (hash identical, derived file parked), atomic journal, bookmark round-trip, validated replace all OK **[P]** | GRDB.swift (MIT) if a relational history DB is preferred |
| F10 Join windows (`#m-melt`, v1.1.0) | **Native**: reuse Iume's `LayoutEngine` / `WorkspaceManager` tiling, grid, column, magnetic-adhesion, and resize primitives + new `Morph/WindowJoin/` (or `LayoutEngine`/`WorkspaceManager` extension) for drag-to-join glass, Bento layout, proportional outer-glass resize, group minimise/restore, and JSON-persisted edge "frames" | Iume already ships tiling, grid, column, magnetic-adhesion, and resize primitives (`FEATURE_ENGINE_MAPPING.md` §2); Bento, glass join, group minimise/restore, and saved frames are net-new in v1.1.0 **[V]** | Scope decision **D-05** (Phase 2 vs Phase 3) |

---

## 5. Ranked candidate comparison (weighted)

Scoring per the mandated rubric: **Feature coverage 25% · macOS compatibility 15% · licence suitability 15% · reliability & maintenance 15% · Swift integration 10% · performance 10% · security/dependency footprint 10%.** Any critical licence, security or platform restriction is disqualifying regardless of score. Note: `TECHNOLOGY_COMPARISON.md` scores were recalculated against this rubric and are authoritative for exact per-capability weighted totals; raw candidate data is in `results/github_candidates.tsv`.

| Rank | Candidate (per capability) | Coverage | Compat | Licence | Reliability | Swift | Perf | Sec/foot | **Weighted** | Outcome |
|---:|:---|--:|--:|--:|--:|--:|--:|--:|--:|:---|
| 1 | Native Apple frameworks (CoreImage/ImageIO, AVFoundation, PDFKit, Vision, AX/CGWindowList, NSVisualEffectView/NSGlassEffectView, NSUndoManager) | 10 | 10 | 10 | 10 | 10 | 9 | 10 | **9.85** | **Recommended** |
| 2 | System SQLite FTS5 (libsqlite3) | 9 | 10 | 10 | 10 | 9 | 10 | 8 | **9.50** | **Recommended** (search index) |
| 3 | ScreenCaptureKit (window previews, macOS 12.3+/14+) | 9 | 9 | 10 | 10 | 9 | 9 | 8 | **9.20** | **Recommended for previews** |
| 4 | Tesseract 5.5.6 (Apache-2.0) CLI | 9 | 9 | 9 | 9 | 5 | 8 | 6 | **8.10** | Optional CLI slot (non-English OCR) |
| 5 | GRDB.swift 7 (MIT) | 8 | 10 | 10 | 10 | 9 | 8 | 6 | **8.65** | Optional (needs tools 6.1) |
| 6 | `/usr/bin/avconvert` (system CLI) | 7 | 10 | 10 | 10 | 7 | 6 | 9 | **8.35** | Optional fallback (presets only) |
| 7 | libvips 8.19.0 (LGPL-2.1) | 9 | 8 | 5 | 9 | 4 | 10 | 6 | **7.35** | Fallback only (LGPL C bridge) |
| 8 | FFmpeg (LGPL-2.1+ default) CLI | 10 | 8 | 4 | 8 | 4 | 9 | 5 | **7.15** | Optional CLI engine (codecs) |
| 9 | PDFium (BSD-3) | 7 | 8 | 9 | 8 | 4 | 8 | 5 | **7.25** | Fallback for PDF render/extract only |
| 10 | CoreML matting model (BiRefNet MIT / U²-Net Apache-2.0) | 9 | 8 | 8 | 7 | 5 | 7 | 4 | **7.35** | Upgrade path for background removal |
| 11 | ImageMagick 7.1.2-39 (ImageMagick Licence) | 9 | 8 | 7 | 9 | 3 | 7 | 5 | **7.25** | Fallback (format breadth, CLI) |
| 12 | OpenCV 5.1.0 (Apache-2.0) | 7 | 8 | 9 | 9 | 3 | 8 | 4 | **7.05** | Not needed for Phase 2 |
| 13 | qpdf 12.4.4 (Apache-2.0) | 5 | 8 | 9 | 9 | 3 | 8 | 6 | **6.50** | Not needed (no redaction feature) |
| 14 | MuPDF (AGPL-3.0) | 8 | 8 | 3 | 8 | 3 | 9 | 6 | **6.20** | Only if content-stream redaction is required (AGPL) |
| 15 | Poppler (GPL-2.0, GitLab) | 7 | 8 | 3 | 8 | 3 | 7 | 5 | **5.85** | Validation tool only (`pdftotext`) |
| 16 | GPAC 26.07 (LGPL-2.1) | 7 | 7 | 5 | 7 | 3 | 7 | 5 | **6.00** | Not needed |
| 17 | HandBrake 1.12.0 (GPL-2.0, app) | 8 | 8 | 2 | 9 | 2 | 9 | 4 | **5.85** | Not linkable into MIT app |
| 18 | Ice 0.11.12 / DockDoor 1.42.7 / AltTab 11.12.0 (GPL-3.0) | 8 | 9 | 2 | 9 | 6 | 8 | 5 | **6.35** | **Reference only** (behaviour study, no code copied) |
| 19 | yabai (MIT) / AeroSpace (MIT) | 8 | 8 | 9 | 9 | 7 | 8 | 5 | **7.80** | Reference only; not to replace Iume's window manager |
| 20 | Hidden Bar 1.15.0 (MIT) | 8 | 9 | 9 | 9 | 7 | 8 | 6 | **8.15** | Behaviour reference; legacy length trick reimplementable from its public-API idea |
| 21 | rembg 2.0.100 (MIT, Python) | 9 | 7 | 7 (models vary) | 9 | 2 | 6 | 4 | **6.55** | Not embeddable without Python runtime |
| 22 | BRIA RMBG-1.4 (licence "other", gated non-commercial only) | 9 | 7 | 4 | 7 | 4 | 7 | 4 | **6.15** | Disqualified for MIT/commercial shipping — prefer BiRefNet (MIT) if a model is used |
| 23 | Stats 3.1.6 (MIT) / AirBattery 1.6.3 (AGPL-3.0) | 8 | 9 | 5 | 8 | — | 8 | 5 | — | Behaviour references (AirBattery shows AirPods battery needs private "Nearbility") |

Disqualifications applied: **Ice / DockDoor / AltTab / HandBrake** — GPL-family code cannot be linked into the MIT-licensed, closed-binary Iume without making the combined work GPL; **MuPDF / AirBattery** — AGPL network-copyleft is acceptable for a local app but AGPL terms would attach to the whole linked binary; **BRIA RMBG-1.4** — gated non-commercial only (`license:other`, cannot ship in MIT/commercial redistribution); **MediaRemote** — private framework (constraint: avoid private APIs).

---

## 6. Licence and distribution assessment (summary)

Full audit: `LICENSE_AUDIT.md`. Method: GitHub `GET /repos/{owner}/{repo}` licence + latest release + HEAD SHA via `gh api` on 2026-12-30/31, plus direct reads of licence files for `NOASSERTION` projects, and Hugging Face model API for model licences **[W][V]**.

| Candidate | Licence (verified) | Obligation if *linked/embedded* | Obligation if *external CLI/reference only* |
| :--- | :--- | :--- | :--- |
| Apple frameworks | Apple SDK terms | none for redistribution (OS-provided) | — |
| SQLite (system) / FTS5 | Public domain | none | — |
| Tesseract 5.5.6 | Apache-2.0 | NOTICE/attribution + patent grant | attribution note only |
| qpdf 12.4.4 | Apache-2.0 | NOTICE | — |
| OpenCV 5.1.0 | Apache-2.0 | NOTICE | — |
| PDFium | BSD-3-Clause (binaries packaging MIT) | copyright notice in binary distribution | — |
| libvips 8.19.0 | LGPL-2.1-only | dynamic link + allow relink; provide licence text | — |
| FFmpeg (default build) | LGPL-2.1+ (GPL-2.0+ if `--enable-gpl`) | dynamic link + relink provision; avoid GPL build | ship as separately-installed user tool → no obligation on Iume binary |
| ImageMagick 7.1.2-39 | ImageMagick Licence (Apache-2.0-like, attribution required) | include licence + attribution | — |
| MuPDF | AGPL-3.0 | whole combined work AGPL | — |
| Poppler | GPL-2.0 (GitLab freedesktop) | GPL applies to linked work | `pdftotext` used only as a test tool **[V]** |
| HandBrake 1.12.0 | GPL-2.0 (app) | — | reference only |
| Ice 0.11.12 / DockDoor 1.42.7 / AltTab 11.12.0 | GPL-3.0 | copyleft on linked work | reference only (no code copied) |
| Hidden Bar 1.15.0 | MIT | attribution if copied | reference; MIT is compatible anyway |
| Stats 3.1.6 / SwiftBar 2.1.1 / xbar 2.1.7 | MIT | attribution | — |
| AirBattery 1.6.3 | AGPL-3.0 | copyleft | reference only |
| yabai (asmvik/yabai) / AeroSpace | MIT | attribution | reference only |
| GRDB.swift 7 / SQLite.swift 0.18 | MIT | attribution | — |
| rembg 2.0.100 | MIT (models: U²-Net Apache-2.0, BiRefNet MIT, RMBG-1.4 "other") | Python runtime not embeddable | — |
| U²-Net / DIS | Apache-2.0 | attribution | — |
| BiRefNet | MIT | attribution | — |
| BRIA RMBG-1.4 | "other" (Hugging Face `license:other`, gated non-commercial only) | **disqualified for commercial/MIT shipping** | — |

**Conclusion:** the recommended stack (Apple frameworks + system SQLite) adds **zero licence obligations** to Iume's existing MIT distribution. Optional engines are licence-safe when invoked as *external, separately installed* tools (FFmpeg, Tesseract) or embedded only under permissive licences (Tesseract Apache-2.0, GRDB/SQLite.swift MIT). Avoid linking GPL/AGPL code.

---

## 7. Public macOS API feasibility (summary)

Full detail with SDK header citations: `MACOS_API_FEASIBILITY.md`.

| Question | Answer (verified) |
| :--- | :--- |
| **Window discovery** | Public: `CGWindowListCopyWindowInfo` (owner/pid/bounds/layer/number, no TCC) + AX `kAXWindowsAttribute` (titles/frames/minimised, needs Accessibility) + `ScreenCaptureKit.SCShareableContent` (needs Screen Recording). Iume already implements the first two **[P][V]**. Window *names* need Screen Recording (8/103 had names in POC01) **[P]**. |
| **Window activation** | Public: `NSRunningApplication.activate`, AX `kAXRaiseAction` + `kAXMainAttribute`. Iume combines those with private `_SLPSSetFrontProcessWithOptions` (existing) **[V]**. In the untrusted CLI harness `activate(Finder)` returned `true` but frontmost stayed — CLI context, not an app with AX trust **[P][A]**. |
| **File delivery to a specific window** | No public API targets a window. Proven: `NSWorkspace.open(_:withApplicationAt:configuration:)` routes a file to an app (479 ms, URL received) **[P]**; cross-process pasteboard file URL works **[P]**; raising the chosen window via AX first is the public way to make it the target — app-dependent (acceptance risk). Simulated drag/paste (`CGEvent.post`) needs `CGPreflightPostEventAccess` (false in CLI harness) **[P]**. |
| **Menu bar management** | Public: own `NSStatusItem` (create/remove/length/visible/autosaveName/button tracking). Other apps' items: **not controllable** by public API except the **separator-length reflow trick on macOS ≤ 26**; on macOS 27 reflow no longer happens (POC07: inflation to 3000 shifted nothing) **[P]**, and the open-source reference uses a **private framework + private entitlement** for native hiding **[W]**. `isVisible` only affects your own item **[S]**. |
| **Menu bar contextual info** | Public: EventKit (macOS 14 `requestFullAccessToEvents`, needs `NSCalendarsFullAccessUsageDescription`), IOPS power sources, CoreAudio default-output switch, Foundation time zones. **Not public**: now-playing (MediaRemote private framework present on disk) **[V]**, AirPods per-bud battery (IOBluetooth public headers expose no battery API — only an SDP constant) **[S]**, per-app energy (use `proc_pid_rusage` CPU as a proxy) **[S]**. |
| **PDF redaction** | PDFKit has **no content-removal API** (only a `kPDFMarkupTypeRedact` markup annotation) **[S]**. Permanent redaction proven by burning the redacted page into a bitmap inside a new PDF (`PDFKit` string + `pdftotext` no longer find the secret; other pages stay vector) **[P]**. Redrawing the page into a `CGPDFContext` and painting a black rect **does not** remove text (content operators copied) **[P]**. |
| **File safety** | Public: atomic `Data.write(options: .atomic)` (0.7 ms for 1 MB, no `.tmp` residue) **[P]**, `NSFileCoordinator` read/write **[P]**, security-scoped bookmarks round-trip unsandboxed **[P]**, `replaceItemAt` with backup **[P]**, `FileManager.trashItem`. Iume is **not sandboxed** → file access is broad but TCC-protected folders (Desktop/Documents/Downloads) prompt on first access **[A — to verify]**. |
| **OCR & indexing** | Vision `VNRecognizeTextRequest` on-device: 33 languages, accurate revision 3, 6/6 tokens @ 177 ms warm; first-ever request 28.8 s cold **[P]**. Tesseract CLI comparison 201 ms **[P]**. `NSMetadataQuery`/Spotlight unreliable for user-chosen folders (`mdls` could not find the user's screenshot folder) **[V]** → own FSEvents + FTS5 index **[P]**. |
| **Video** | AVFoundation: trim + transcode via `AVAssetExportSession` presets (validated output), HEVC (`hvc1`) and H.264 (`avc1`) available; `AVAssetExportSession.exportAsynchronously` deprecated macOS 15 → use `export(to:as:)` async **[S]**. `avconvert` system CLI works (2.0–2.1 s, HEVC) **[P]**. ffmpeg CLI works (317–382 ms, H.264 960×540) **[P]** — external only. |
| **Background removal** | Vision `VNGenerateForegroundInstanceMaskRequest` (macOS 14+) works: 12–20 ms, 1–2 instances on 15/18 sample photos, correct cut-out on a synthetic subject; returns no observation when no salient subject **[P]**. `VNGeneratePersonSegmentationRequest` (macOS 12+) always returns a mask (people only) **[P]**. |
| **Screenshots collection** | `defaults read com.apple.screencapture` exposes a **custom** location on this Mac (`/Users/bves/Developer/Projects/ScreenShot`) **[V]** — must read it at runtime; FSEvents watch; drag out via `NSDraggingSource`. No special permission to *read* the folder path, but TCC prompts may appear for Desktop/Documents/Downloads **[A]**. |
| **Floating panels / themes / animation** | Public: `NSPanel` non-activating, `.floating` level, `canJoinAllSpaces` + `fullScreenAuxiliary`; `NSVisualEffectView`; **Liquid Glass**: `NSGlassEffectView` / `NSGlassEffectContainerView` macOS 26.0+, `glassEffect(_:in:)` SwiftUI macOS 26.0+, `effectIsInteractive` macOS 27.0+ **[S]**. Deployment target 14 → must availability-gate and fall back to `NSVisualEffectView` + custom edge highlight. |
| **Trigger & hover** | Public: CGEvent tap `.listenOnly` on `flagsChanged` (created in POC even when `CGPreflightListenEventAccess=false`, tap = Accessibility permission in Iume) **[P]**, `NSEvent` global monitor for `.mouseMoved` (already used by Iume), `AXUIElementCopyElementAtPosition` → `kAXURLAttribute` for the item under the pointer (needs Accessibility; not exercised in CLI POC) **[S]**. |
| **Persistence / Undo** | Public: `NSUndoManager`, atomic JSON journal + hash check + recoverable undo store — verified in POC09 **[P]**; system SQLite FTS5 for search index **[P]**. |

**Private APIs currently in Iume (unchanged, not expanded by Phase 1 recommendations):** `_AXUIElementGetWindow`, `GetProcessForPID`, `CGSDisableUpdate`/`CGSReenableUpdate`, `SLS*`/`_SLPSSetFrontProcessWithOptions`/`SLPSPostEventRecordTo`, CGS space APIs **[V]**.

---

## 8. Proof-of-concept results (summary)

All sources in `experiments/phase1-poc/pocs/`, raw outputs in `experiments/phase1-poc/results/`, runner `experiments/phase1-poc/run_all.sh` (compiles everything for the deployment target **`arm64-apple-macos14.0`**). Run summary: **11/11 PASS**, 26 s total on the warm run **[P]**. Host: macOS 27.0.1 (arm64).

| POC | Mandated risk | Key measured result | Result |
| :--- | :--- | :--- | :--- |
| **01** `poc01_window_enumeration` | Window enumeration & activation | CGWindowListCopyWindowInfo: 103 windows total (111 in an earlier run), 49 layer-0 across 12 owners (57/14 earlier); only 8/103 names without Screen Recording; AX skipped (not trusted: `AXIsProcessTrusted=false`, `CGPreflightScreenCaptureAccess=false`, post/listen event access false); `activate(Finder)` returned true but frontmost didn't change in this untrusted CLI context | **PASS (partial by permission)** |
| **02** `poc02_file_delivery` | File delivery to a specific app | `NSWorkspace.open([fileURL], withApplicationAt: helper.app)` delivered the URL to the helper in **479 ms** (received file confirmed); cross-process `NSPasteboard` file URL read OK; `CGWarpMouseCursorPosition` moved cursor without permission; CGEvent post not applied (`PreflightPostEventAccess=false`) | **PASS** |
| **03** `poc03_folder_navigation` | Folder hover navigation | 4,680-folder/14,040-file synthetic tree: hover listing **0.03 ms median** (p95 0.05, max 0.42); full-depth enumeration 169 ms; type-to-jump subsequence search **3 ms** over 4,680 folders; collision-safe "New Folder 2"; plain + security-scoped bookmarks round-trip OK; 1 MB atomic write 0.7 ms no tmp residue; `NSFileCoordinator` OK; non-activating drop panel renders (PNG artifact); mock `NSDraggingInfo` drop returns `.copy` + file URL | **PASS** |
| **04** `poc04_ocr_search` | OCR extraction and search | Vision `.accurate`: 6/6 expected tokens, confidence 1.00, **177 ms warm** (28.8 s first-ever cold), 33 languages; `.fast` 24 ms; Tesseract CLI 6/6 tokens, 201 ms; SQLite **FTS5** index created/queried in 0.02–0.24 ms | **PASS** |
| **05** `poc05_video` | Video editing and output validation | AVAssetWriter generated 3 s H.264 clip; `AVAssetExportSession` preset 960×540 trim 0.5–2.0 s → 1.50 s, 134 KB, 3.4–5.5 ms; HEVC preset → `hvc1`, 1.00 s, 145 KB, 91–94 ms; `avconvert` CLI → `hvc1`, 2.0–2.1 s, 229 KB, exit 0; `ffmpeg` CLI → H.264 960×540, 317–382 ms; all outputs validated by AVFoundation (`playable=true`) and `ffprobe` | **PASS** |
| **06** `poc06_pdf_redaction` | Permanent PDF redaction | Overlay → secret still extractable by PDFKit and pdftotext; **burn-in page 1** → secret gone from both, page 2 text still selectable, pages=2, media box 612×792 preserved, size 16.5 KB → 55 KB; `CGPDFContext` redraw + black rect → text still extractable (operators kept); redacted page thumbnail saved | **PASS** |
| **07** `poc07_menu_bar` | Menu bar API restrictions | Own `NSStatusItem` created/removed (button frame 55×33, `autosaveName Item-0`, thickness 22); other apps' status items appear as layer-26 windows (owner/pid/bounds); **inflating own item to length 3000 on macOS 27.0.1 shifted nothing** (matches Hidden Bar's macOS 27 rewrite); menu bar window is layer 24 in CGWindowList | **PASS** |
| **08 / 08b** `poc08_background_removal`, `poc08b_foreground_scan` | Background removal | `VNGenerateForegroundInstanceMaskRequest`: 12–20 ms per image, 1–2 instances on 15/18 sample photos, masked PNGs written (incl. correct cut-out of a synthetic subject 15 ms); "no observation" on 3 photos without a salient subject; `VNGeneratePersonSegmentationRequest` returned 2016×1512 mask in 48 ms warm | **PASS** |
| **09** `poc09_file_safety` | File safety / history / undo | Journal-first move (hash intact), sibling edit keeps original hash, undo restores source + parks derived file, atomic journal decodes cleanly, security-scoped bookmark persists (856 B) + resolves, `replaceItemAt` after validation with backup | **PASS** |
| **10** `poc10_trigger_monitor` | Trigger & hover monitoring | Double-tap ⌥ detector logic verified (press1 false, second true, slow false); `NSEvent.addGlobalMonitorForEvents` active; `CGEvent.tapCreate(.listenOnly)` created; `NSEvent.mouseLocation` permission-free; 1 display 1470×956@2.0 | **PASS** |

**Permission limitation of the harness (honest caveat):** all POCs were run as ad-hoc CLI binaries from the chat shell, which is **not** Accessibility-trusted and does **not** hold Screen Recording permission (`AXIsProcessTrusted=false`, `CGPreflightScreenCaptureAccess=false`). AX-dependent paths (AX window titles/frames, AX raise, `AXUIElementCopyElementAtPosition`, Dock AX hover, real cross-app drag sessions) therefore compile and are API-verified but were **not executed live** — except as documented per POC.

---

## 9. Known unsupported or restricted capabilities

| Capability | Restriction | Consequence for Iume | Evidence |
| :--- | :--- | :--- | :--- |
| Hiding **other apps'** menu bar items on **macOS 27** | Public separator-length reflow no longer works; reference apps use a private framework + private entitlement | Under "no private APIs": on macOS 27 only own-item tray + AX best-effort; full tidy works on macOS 14–26 with the public length trick | **[P]** POC07; **[W]** Hidden Bar `docs/macos27-known-limits.md`, `NativeVisibilityBridge.swift` |
| Targeting a **specific window** for a dropped file | No public API addresses a window as a drop target | Must raise the window via AX first, then `NSWorkspace.open` or pasteboard paste — per-app behaviour varies | **[P]** POC02; **[S]** AX API surface |
| **Now playing** song (menu bar info) | No public API; `MediaRemote` is private | Use AppleScript Automation to Music/Spotify (prompts) or omit | **[V]** `/System/Library/PrivateFrameworks/MediaRemote.framework` exists; not in public SDK |
| **AirPods per-bud battery** | No public API in IOBluetooth headers; AirBattery uses private "Nearbility Engine" | Use system-provided battery info via IOPS for Mac battery only; AirPods display is restricted | **[S]** IOBluetooth headers; **[W]** AirBattery README |
| **"App using most energy"** | No public per-app energy API | Approximate with `proc_pid_rusage` CPU deltas (public libproc) — label as CPU, not energy | **[S]** `libproc.h:111` |
| Window **names/previews without Screen Recording** | Required for `kCGWindowName` and any pixel capture | Window finder shows app icon + title only if Screen Recording granted (else "names only" fallback — exactly MorphGlass's stated fallback); previews need permission | **[P]** POC01 (8/103 names) |
| **Window capture API on macOS 15+** | `CGWindowListCreateImage` obsoleted in 15.0 (compile error when target ≥15) | Phase 2 should add a ScreenCaptureKit path behind `availability(macOS 14+)`; keep target 14 unless approved | **[S]** `CGWindow.h:223,274`; **[V]** compile test: warning at target 14, **error** at target 15 |
| **Liquid Glass look on macOS 14–15** | `NSGlassEffectView`/`glassEffect` are macOS 26+ | Availability-gated: Liquid Glass on 26+, `NSVisualEffectView` + custom edge treatment on 14–15 | **[S]** `NSGlassEffectView.h`, SwiftUICore swiftinterface |
| **Cold-start latency of Vision accurate OCR** | First-ever request took 28.8 s; subsequent processes 177 ms | Warm up the request at app launch/idle (e.g. run a tiny OCR once) or show progress | **[P]** POC04 |
| **Spotlight for OCR/text search of captures** | User screenshot folder was not indexed (`mdls` could not find the file) | Own FSEvents + Vision + FTS5 index, no Spotlight dependency | **[V]** |
| **Public `NSStatusItem` visibility** | `isVisible` only affects own item | Menu-bar tray lists *own* anchor + system-provided info; other apps' items require the techniques above | **[S]** `NSStatusItem.h:70-76` |

---

## 10. Recommended technology stack

**Zero new runtime dependencies for v1** (native-first):

| Layer | Framework | Notes |
| :--- | :--- | :--- |
| App shell, panels, looks | AppKit (`NSPanel`, `NSVisualEffectView`, `NSGlassEffectView` on 26+), SwiftUI where Iume already uses it | availability-gate 26+ glass |
| Window intelligence | Existing `WindowDiscovery`/`WindowController`/`WindowObserver`; add `ScreenCaptureKit.SCScreenshotManager` for previews (macOS 14+) | replaces deprecated `CGWindowListCreateImage` when target ≥15 |
| Trigger & pointer context | Existing CGEvent tap + `NSEvent.mouseMoved` global monitor; add `.flagsChanged` tap + AX hit-test (`AXUIElementCopyElementAtPosition`, `kAXURLAttribute`) | Accessibility already required by Iume |
| File & folder engine | `FileManager`, `URLResourceValues`, `NSFileCoordinator`, security-scoped bookmarks, `replaceItemAt`, `FileManager.trashItem` | POC03/09 |
| Images | Core Image, ImageIO, CoreGraphics, Vision (faces, OCR) | POC04/08 |
| Background removal | Vision `VNGenerateForegroundInstanceMaskRequest` (+ person segmentation) | POC08 |
| Video | AVFoundation (`AVAssetExportSession`/`AVAssetReader`/`AVAssetWriter`), VideoToolbox codecs | POC05 |
| PDF | PDFKit + own burn-in redaction engine (CoreGraphics) | POC06 |
| OCR / index / search | Vision + system SQLite **FTS5** + FSEvents | POC04 |
| Menu bar | `NSStatusItem` own tray + Mac default-length separator trick (≤26) + EventKit/IOPS/CoreAudio info | POC07 |
| History / undo | `NSUndoManager` + atomic JSON journal (hash + recoverable undo store) in Application Support | POC09 |
| Screenshot/AirDrop shelf | FSEvents + configured screenshot location (`com.apple.screencapture`) + Downloads; `NSDraggingSource` | **[V]** custom location observed |

**Optional slots (behind protocols, off by default):** `OCRService` (`TesseractCLIService` CLI), `VideoEditing` (`ExternalVideoEngine` via FFmpeg CLI / `avconvert`), `BackgroundRemoving` (`MattingModelEngine` via CoreML BiRefNet/U²-Net), `SearchIndexing` (`GRDBSearchIndex` / `SQLiteSwiftIndex`), `PDFEditing` (`PDFiumEngine`).

**Explicitly not recommended for v1:** libvips, ImageMagick, OpenCV, MetalPetal (stale since 2024-04), MuPDF, Poppler-embed, HandBrake, Ice/DockDoor/AltTab code, rembg, any private API.

---

## 11. Recommended module boundaries (summary)

Proposed new code lives in **new `IumeCore` modules** and calls into existing Iume types only through their public interfaces (see `ARCHITECTURE_RECOMMENDATION.md` for full contracts):

```
IumeCore/Morph/                      # new namespace (no changes to existing files except wiring)
  Trigger/       DoubleTapModifierDetector · PointerContextResolver · MorphTriggerRouter
  FileNav/       FolderHoverModel · FolderTraversal · DestinationMemory · TypeToJumpIndex
  DropPanel/     MorphPanelController (NSPanel) · FolderDropView (NSDraggingDestination)
  Actions/       QuickActionCatalog · QuickActionRouter
  ImageOps/      ImageEditing (NativeImageEditEngine: CoreImage/ImageIO/Vision) · FaceBlurOp · CollageOp · ConvertOp
  VideoOps/      VideoEditing (NativeVideoEditEngine: AVFoundation) · VideoValidation
  PDFOps/        PDFEditing (NativePDFEditEngine: PDFKit) · PDFRedactionEngine (burn-in)
  OCR/           OCRService (NativeOCREngine: Vision) · SearchIndexing (NativeSearchIndex: SQLite FTS5)
  Background/    BackgroundRemoving (NativeBackgroundRemovalEngine: Vision)
  MenuBar/       MenuBarTrayController · InfoProviders (Clock/Battery/Audio)
  WindowFinder/  WindowFinderModel · WindowThumbnailProviding (NativeWindowThumbnailProvider) · FileDelivering (NativeFileDeliveryService)
  WindowJoin/    WindowJoinCoordinator · WindowGroupModel · FramePresetStore · BentoLayoutAdapter (v1.1.0 #m-melt)
  Shelf/         ScreenshotWatcher (FSEvents) · CaptureShelfController
  Appearance/    MorphTheme (six looks) · GlassBackgroundView (availability-gated)
  History/       OperationJournal · UndoCoordinator · UndoStore
IumeCore/MorphSupport/
  MorphPaths · MorphPermissions · MorphSettings
```

Rules: **pure logic** (models, matchers, scoring) separate from **AppKit**; every engine behind a protocol with a `Native*` implementation first; **validate before replace/export** (every product is written to a temp sibling, re-opened and validated, then atomically installed; original is never written); **offline only** (no `URLSession`); **no new private APIs**; all file writes through `OperationJournal` first.

---

## 12. Risks and mitigations

| # | Risk | Likelihood | Impact | Mitigation |
|---:|:---|:---|:---|:---|
| R1 | macOS 27 menu-bar hiding impossible with public APIs | High (already true) | Medium (one MorphGlass feature degraded) | Ship macOS 14–26 full public trick; on 27 show own tray + AX best-effort; document limitation; owner decision D-01 (private entitlement?) |
| R2 | Screen Recording permission UX (currently Iume claims none) | Medium | Medium | New permission onboarding screen; make previews optional (names-only fallback, as MorphGlass does); request via `CGRequestScreenCaptureAccess()` only on user action |
| R3 | TCC prompts when listing Desktop/Documents/Downloads folders | Medium | Low–Medium | Only traverse where the user drags/points; explain in onboarding; no Full Disk Access |
| R4 | Cold Vision OCR latency (29 s first-ever) | Low–Medium | Medium (feels broken) | Warm-up request at launch/idle; progress UI; `.fast` level first then refine |
| R5 | File-to-window delivery unreliable for multi-window apps | Medium | Medium | Raise via AX first + verify frontmost; fall back to `NSWorkspace.open`; per-app overrides table; never claim "(window) only" |
| R6 | PDF burn-in loses selectable text on redacted pages | Known | Acceptable (standard practice) | Only burn redacted pages; keep other pages vector; warn user; offer "flatten whole document" option |
| R7 | Vision background removal quality below dedicated models | Unknown (not measured vs models) | Medium | Protocol boundary `BackgroundRemovalEngine`; optional CoreML slot (BiRefNet MIT) in Phase 3; ship native default now |
| R8 | Deployment target raised to 15 in future breaks `CGWindowListCreateImage` compile | Medium | Medium | Add ScreenCaptureKit preview engine now behind protocol; switch when target ≥15 approved |
| R9 | Large uncommitted tree lost/diffused during Phase 2 | Medium | High | Snapshot commit of current working tree before Phase 2 starts |
| R10 | Added dependencies bloat/slow Iume | Low | Medium | Native-first; optional slots as external CLI/Protocol; no new SPM dependency in Phase 2 |
| R11 | Vision/EventKit/IOPS facts vary by OS version (macOS 14 vs 27) | Medium | Medium | All POCs compiled at target 14.0; availability annotations cited; runtime availability gates; Phase 2 CI on macOS 14 + 15 if possible |
| R12 | Model/Vision foreground mask needing network or model download | Low [A] | Low | Verify offline with Wi-Fi off in Phase 2; Vision models ship with OS per Apple docs [A] |

---

## 13. Exact implementation prerequisites for Phase 2

1. **Owner decisions** (see `PHASE_1_DECISIONS.md` §Open decisions): **D-01** macOS 27 menu-bar approach (public-only degraded vs private entitlement); **D-02** Screen Recording permission UX / whether to request it; **D-03** menu-bar contextual sources (accept private MediaRemote/AirPods limits vs AppleScript/omit); **D-04** PDF redaction burn-in trade-off (non-selectable redacted page vs MuPDF AGPL); **D-05** Phase 2 start order & v1.1.0 `Join windows` (`#m-melt`) scope.
2. **Snapshot the working tree** (`git status` shows 40 modified files) — commit or stash before Phase 2 branches, and fix the `ScrollController.swift:256,1069` compile error (`SettingsStore.applicationDefaults`).
3. **Approve the module plan** (`ARCHITECTURE_RECOMMENDATION.md`): new `IumeCore/Morph/*` folders, existing files touched only at wiring points (`SettingsStore`, `ShortcutManager`, `StatusBarController`, `WorkspaceManager` setup, `Info.plist`).
4. **Info.plist additions**: `NSCalendarsFullAccessUsageDescription` (EventKit); `NSAppleEventsUsageDescription` already exists in `Resources/Info.plist`, but its current string describes Accessibility window organization rather than Music/AppleScript (update if Music Automation is enabled), plus any chosen explanation strings; keep `LSMinimumSystemVersion 14.0`.
5. **Permission flow**: reuse `PermissionManager` for Accessibility; add an opt-in Screen Recording request path (`CGPreflightScreenCaptureAccess`/`CGRequestScreenCaptureAccess`) — do not call automatically at launch.
6. **Non-negotiable guardrails**: offline only (no `URLSession`), no new private APIs, no new SPM dependency in Phase 2, originals never modified (sibling outputs + journal + undo), validate before replace, keep macOS 14 target, do not touch scroll-lock sections (`.scroll_lock.json` / `// [LOCKED SECTION…]`) without the password protocol.
7. **Test gates for Phase 2**: each engine gets pure-Swift unit tests (mirroring POC inputs) plus one integration test; `swift test` (requires full Xcode for `SwiftUIMacros.StateMacro` — fails under CLT alone) and the audit suite (`scripts/audit/run-all-tests.sh`, 3/4 passing on clean baseline after fixing `ScrollController.swift`) must stay green.
8. **POC artefacts to carry forward**: `experiments/phase1-poc/pocs/*` are reference implementations for Phase 2 (drop-panel, OCR±FTS5, burn-in redaction, video validate, journal/undo, double-tap detector) — treat as prototype, rewrite to Iume conventions.

---

## 14. Phase completion gate

| Gate item | Status |
| :--- | :--- |
| All 8 deliverables present in `docs/phase-1/` (9 `.md` files total: 8 deliverables + `README.md` index) | **PASS** |
| Evidence collected and linked (SDK headers, GitHub API metadata, POC outputs) | **PASS** |
| Technical risks documented (§12 + `MACOS_API_FEASIBILITY.md`) | **PASS** |
| Every Phase 0 / MorphGlass feature has a recommended implementation approach (`FEATURE_ENGINE_MAPPING.md`) | **PASS** |
| Existing Iume functionality preserved (no production file modified; reuse map in §2.3) | **PASS** |
| Isolated POCs built and executed (separate directory, no Iume code touched) | **PASS** (11/11 run, permission-limited items flagged) |
| Licence and maintenance verified for every recommended and optional candidate | **PASS** (`LICENSE_AUDIT.md`) |

**PASS — with 5 owner decisions carried into Phase 2 (`D-01` menu-bar macOS 27, `D-02` Screen Recording UX, `D-03` contextual info sources, `D-04` PDF redaction trade-off, `D-05` Phase 2 start order & v1.1.0 Join windows scope). No disqualifying blocker. Do not proceed to Phase 2 automatically.**

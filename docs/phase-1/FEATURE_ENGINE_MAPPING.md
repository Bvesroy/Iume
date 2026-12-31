# Feature → Engine Mapping — Phase 1

This document maps **every MorphGlass v1.1.0 feature** (`morphglass.app/#inside`; Phase 1 feature inventory in `PHASE_1_RESEARCH_REPORT.md` §3: F1–F10 plus sub-features) to a recommended engine, the existing Iume code it must reuse, the gap it must fill, and its Phase 2 work package. It also records the **preservation map** for every shipped Iume capability: nothing in Iume is replaced, renamed or restructured.

Legend: **Engine** = recommended implementation. **Iume reuse** = existing types/methods (file:line verified). **Gap** = net-new work. **WP** = proposed Phase 2 work package id (`ARCHITECTURE_RECOMMENDATION.md`).

---

## 1. MorphGlass feature → engine mapping

### F1 — Drop into any folder

| Sub-feature | Recommended engine | Iume reuse | Gap | WP |
| :--- | :--- | :--- | :--- | :--- |
| 1.1 Drag-session awareness (file in hand) | `NSEvent.addGlobalMonitorForEvents(.leftMouseDragged/.leftMouseUp)` + `NSPasteboard(name: .drag)` changeCount → file URLs (`NSURL` reading options `.urlReadingFileURLsOnly`). Public. | Existing global mouse monitor pattern (`InteractionManager.swift:52`), `MouseStateKeeper` | New `DragSessionWatcher` | WP-F1a |
| 1.2 Hover folders at pointer (0.5 s dwell, nested) | Own `NSPanel` (borderless, non-activating, `.floating`, `canJoinAllSpaces`) positioned near the pointer showing folder contents; on hover of a child folder → descend (stack of levels); `FileManager.contentsOfDirectory(at:includingPropertiesForKeys:options:[.skipsHiddenFiles])`. POC03: 0.03 ms median per level. | `NonActivatingOverlayPanel` (`Overlays.swift:197`), screen geometry (`DisplayManager`) | New `FolderHoverModel` + `FolderHoverPanel` | WP-F1b |
| 1.3 Accept the drop and move the file | `NSDraggingDestination` on the panel (`registerForDraggedTypes([.fileURL])`, `draggingEntered` → `.copy`, `performDragOperation` → read URLs); move via `FileManager.moveItem` inside a journal entry (POC09). | — | New `FolderDropView` + `OperationJournal` | WP-F1b/WP-HIST |
| 1.4 Remember destination per file kind | `UniformTypeIdentifiers` (`UTType`) → `UserDefaults` (or journal) map `[utTypeIdentifier: folderBookmark]`; promote to top of panel. Security-scoped bookmark for persistence (POC03: round-trip OK). | `SettingsStore` (UserDefaults) | New `DestinationMemory` | WP-F1c |
| 1.5 Type to jump (partial name, any depth) | In-memory subsequence matcher over lazily enumerated folder names (POC03: 4,680 folders in 169 ms; query 3 ms). Enumeration on a background queue, debounced. | — | New `TypeToJumpIndex` | WP-F1c |
| 1.6 Make a folder without letting go | Collision-safe name generator + `createDirectory` (POC03: "New Folder", "New Folder 2"), row + inline text field inside the same panel | — | part of `FolderHoverModel` | WP-F1c |
| 1.7 Undo note after move | Journal entry + `NSUndoManager` registration; toast/panel with Undo (POC09) | `Overlays` HUD patterns | New `OperationJournal` + undo toast | WP-HIST |

**Constraints:** non-sandboxed app → TCC prompt for Desktop/Documents/Downloads folders when first listed **[A]**; drag-in URLs are user-intended access (no prompt for the dropped item itself).

### F2 — Quick file edits (double-tap ⌥ on a file)

| Sub-feature | Recommended engine | Iume reuse | Gap | WP |
| :--- | :--- | :--- | :--- | :--- |
| 2.0 Context menu at the file | `NSMenu` / SwiftUI panel anchored at pointer; action list by `UTType` (image/video/PDF/text) | `Overlays` panel controllers | New `QuickActionCatalog` + `QuickActionRunner` | WP-F2a |
| 2.1 Crop and resize | Core Image (`CILanczosScaleTransform`/`CIAffineTransform`/`CICrop`) + ImageIO write | — | New `ImageEditEngine` | WP-F2b |
| 2.2 Convert (format) | ImageIO `CGImageDestination` (JPEG/PNG/HEIC/TIFF/…); quality params per UTType | — | part of `ImageEditEngine` | WP-F2b |
| 2.3 Remove background / give a portrait a new background | Vision `VNGenerateForegroundInstanceMaskRequest` + Core Image `CIBlendWithMask` (POC08: 12–20 ms; 15/18 sample photos OK; no subject → no instances, must show a message). For background replacement: user-selected replacement image (`NSOpenPanel`) scaled/cropped to subject bounds and composited behind the masked foreground | — | New `BackgroundRemovalService` (protocol `BackgroundRemovalEngine`) + background image picker/compositor | WP-F2b |
| 2.4 Blur faces | Vision `VNDetectFaceRectanglesRequest` → Core Image `CIGaussianBlur`/`CIPixellate` composited per face rect | — | New `FaceBlurOp` | WP-F2b |
| 2.5 Copy the words out | Vision `VNRecognizeTextRequest` (`.accurate`, `recognitionLanguages`) → `NSPasteboard.general` string (POC04) | `NSPasteboard` usage exists (`StatusBarController.swift:658`) | New `OCRService` | WP-OCR |
| 2.6 Make a collage | CoreGraphics/Core Image composition to a new image file; layout presets as pure value types | — | New `CollageOp` | WP-F2b |
| 2.7 Video edits (trim/convert/compress) | AVFoundation `AVAssetExportSession` presets + `AVAssetReader/Writer` for custom (POC05); validate output by reopening `AVURLAsset`; optional `/usr/bin/avconvert` or FFmpeg CLI slot | — | New `VideoEditEngine` + `VideoValidation` | WP-F2c |
| 2.7a Turn into GIF | `AVAssetImageGenerator` frame sampling + ImageIO `CGImageDestination` (`UTType.gif`, frame delay & loop count properties) | — | part of `VideoEditEngine` | WP-F2c |
| 2.7b Join (concatenate clips) | `AVMutableComposition` sequential video/audio track insertion (`insertTimeRange(_:of:at:)`) + `AVAssetExportSession` | — | part of `VideoEditEngine` | WP-F2c |
| 2.7c Speed up | `AVMutableComposition` `scaleTimeRange(_:toDuration:)` on video/audio tracks + `AVAssetExportSession` | — | part of `VideoEditEngine` | WP-F2c |
| 2.7d Get it under a size | Target-bitrate `AVAssetReader`/`AVAssetWriter` (bitrate derived from target byte budget ÷ duration, minus audio) + output size validation | — | part of `VideoEditEngine` | WP-F2c |
| 2.7e Keep only the sound | `AVAssetExportSession` audio-only preset (`.m4a`) or `AVMutableComposition` with audio track only | — | part of `VideoEditEngine` | WP-F2c |
| 2.7f Remove the sound | `AVMutableComposition` inserting video track only (omitting audio tracks) + `AVAssetExportSession` | — | part of `VideoEditEngine` | WP-F2c |
| 2.8 PDF edits (merge/split/rotate/extract/convert) | PDFKit (`PDFDocument`/`PDFPage`, thumbnails, text extraction) | — | New `PDFEditEngine` | WP-F2d |
| 2.8a Shrink (compression) | PDFKit page re-render / image downsampling via CoreGraphics `CGContext` PDF destination at target DPI/JPEG quality | — | part of `PDFEditEngine` | WP-F2d |
| 2.8b Add a password (encryption) | PDFKit `PDFDocument.write(to:withOptions:)` with `.userPasswordOption` / `.ownerPasswordOption` | — | part of `PDFEditEngine` | WP-F2d |
| 2.8c Sign | PDFKit `PDFAnnotation` (ink/stamp signature image) placed on target page and flattened/written to sibling copy | — | part of `PDFEditEngine` | WP-F2d |
| 2.9 PDF redaction (permanent) | Own burn-in engine: rasterise redacted page, burn box, copy other pages vector (POC06, verified with PDFKit + pdftotext) | — | New `PDFRedactionEngine` | WP-F2d |
| 2.10 Original stays; new file next to it | Staged sibling `name-edited.ext`, validate, `replaceItemAt` not needed (new file); journal + undo store (POC09) | `LayoutPersistenceManager` atomic JSON pattern | `OperationJournal` + naming policy | WP-HIST |
| 2.11 Offline only | No `URLSession`; Vision/AVFoundation/PDFKit/CoreImage all local **[P]** | README "zero network calls" invariant | CI grep guard | WP-QA |

### F3 — Tidy menu bar + contextual info

| Sub-feature | Recommended engine | Iume reuse | Gap | WP |
| :--- | :--- | :--- | :--- | :--- |
| 3.1 Own tray/anchor item | `NSStatusItem` (POC07), `NSStatusBarButton` tracking areas for hover | `StatusBarController.swift:23` | New `MenuBarTrayController` (separate from Iume's main item) | WP-F3a |
| 3.2 Collapse other status items under an arrow (macOS 14–15) | Own `NSStatusItem.length` inflated as a separator (Hidden Bar public technique). MorphGlass v1.1.0 `#questions` notes menu bar apps do not go under the arrow on macOS 26 yet; POC07 also measured no reflow on macOS 27 | — | `MenuBarTrayController` separator mode | WP-F3a |
| 3.3 macOS 26+ behaviour | Own tray + AX-based discovery; **no private entitlement** (D-01) → documented degradation (menu bar hiding under arrow unavailable on macOS 26/27) | `PermissionManager` (Accessibility) | same | WP-F3a |
| 3.4 Drip-down hover reveal | `NSPanel` below the item (`button.window.frame` → screen coords), tracking area, fade/spring animation | `LaunchHUDController`, `TabMotionProfile` (`Sources/IumeCore/UI/TabMotion.swift:8`) | part of tray | WP-F3a |
| 3.5 Drag tray to a screen edge | Store edge/offset in `SettingsStore`; edge hover monitor (mouseMoved + geometry) | `DisplayManager`, `SettingsStore` | part of tray | WP-F3a |
| 3.6 Clock → next meeting + world clock | EventKit `requestFullAccessToEvents` (macOS 14+, `EKEventStore.h:84`) + `NSDateFormatter`/`TimeZone` | — | New `MenuBarInfoProviders` | WP-F3b |
| 3.7 Battery → time left + top app | IOPS `IOPSCopyPowerSourcesInfo`/`IOPSKeys`; top app = `proc_pid_rusage` CPU deltas (approximation, labelled) | — | `MenuBarInfoProviders` | WP-F3b |
| 3.8 Sound → AirPods charge + switch to speakers | CoreAudio default output switch (`kAudioHardwarePropertyDefaultOutputDevice`); AirPods per-bud battery **has no public API** → show Mac audio state; AirPods optional via private engine (D-03) | — | `MenuBarInfoProviders` (audio) | WP-F3b |
| 3.9 Per-icon contextual drip | AX hit-test on status items (Accessibility) for known owners + own providers | `PermissionManager` | `MenuBarInfoProviders` | WP-F3b |
| 3.10 Now-playing song (tray & edge reveal) | Music Automation (AppleScript / ScriptingBridge to `Music.app`, on-demand permission); system-wide now-playing has no public non-restricted API → `MediaRemote` private framework restricted (D-03) | `MorphPermissionCoordinator` (Automation opt-in) | `MenuBarInfoProviders` (now-playing) | WP-F3b |

### F4 — Find a window (Dock hover)

| Sub-feature | Recommended engine | Iume reuse | Gap | WP |
| :--- | :--- | :--- | :--- | :--- |
| 4.1 Detect Dock icon hover | Accessibility on `com.apple.dock` AX tree (AX hit-test at pointer or Dock layout parsing); fallback: geometry-only "Dock zone" without per-icon identity | `InteractionManager` mouse monitor; `PermissionManager` | New `DockHoverResolver` | WP-F4a |
| 4.2 Enumerate app windows incl. minimised | AX `kAXWindowsAttribute` per app (`WindowDiscovery.swift:153`) + `CGWindowListCopyWindowInfo(.optionAll)`; filter minimised (`kAXMinimizedAttribute`) | `WindowDiscovery`, `WindowRegistry` | thin adapter `WindowFinderModel` | WP-F4a |
| 4.3 Thumbnails (or names) | ScreenCaptureKit `SCScreenshotManager` (macOS 14+) per `SCWindow`; **without Screen Recording → names + app icon only** (MorphGlass's own fallback) | `WindowPreviewCapturer` (to be reimplemented on SCK) | New `WindowThumbnailProvider` protocol | WP-F4b |
| 4.4 Type to filter | In-memory filter over window titles/app names (reuse the F1 matcher) | — | `WindowFinderModel` | WP-F4a |
| 4.5 Click → activate that window | Existing `WindowController.focus(element:pid:cgWindowID:)` (`WindowController.swift:1438`) | **Reuse directly** | — | WP-F4a |

### F5 — Drop a file into any window

| Sub-feature | Recommended engine | Iume reuse | Gap | WP |
| :--- | :--- | :--- | :--- | :--- |
| 5.1 Drag file over Dock icon → show its windows as drop targets | Same `DragSessionWatcher` + `DockHoverResolver`; `NSPanel` with the window cards (F4) as `NSDraggingDestination` | F4 panels + F1 drop view | `WindowDropTargetController` | WP-F5 |
| 5.2 Deliver file to chosen window | Raise the chosen window: AX `kAXMainAttribute` + `kAXRaiseAction` (reuse `WindowController.focus`) then `NSWorkspace.open([url], withApplicationAt: appURL, configuration:)` (POC02: 479 ms), or pasteboard + ⌘V via CGEvent when post-event access is available | `WindowController.focus`, `ApplicationDiscovery` | New `FileDeliveryService` | WP-F5 |
| 5.3 Window returns to its place | No persistent UI change — the panel closes; Iume's window manager may re-assert layout (if the armed workspace reflows, that's existing behaviour) | `WorkspaceManager` | — | WP-F5 |
| 5.4 App-agnostic fallback | If the app is not running or has no windows: launch it (`NSWorkspace.openApplication`) and deliver by open (`NSWorkspace.open`) | `WorkspaceManager` launch logic | `FileDeliveryService` | WP-F5 |

### F6 — Catch screenshots & AirDrops

| Sub-feature | Recommended engine | Iume reuse | Gap | WP |
| :--- | :--- | :--- | :--- | :--- |
| 6.1 Read screenshot location | `defaults read com.apple.screencapture location` equivalent via `UserDefaults(suiteName: "com.apple.screencapture")` / `CFPreferencesCopyAppValue`; fallback `~/Desktop`. **Custom location verified on this Mac** | — | `ScreenshotWatcher` | WP-F6a |
| 6.2 Watch new captures / AirDrops | FSEvents stream (`FSEventStreamCreate`) on screenshot folder + `~/Downloads`; classify by UTType + filename/AirDrop heuristics | — | `ScreenshotWatcher` | WP-F6a |
| 6.3 Land at edge instead of desktop | Move captured file into app-managed store (`Application Support/Iume/Shelf`), journaled + undoable; panel at screen edge (per display via `DisplayManager`), hover reveals | `DisplayManager`, `NonActivatingOverlayPanel` | `CaptureShelfController` | WP-F6a |
| 6.4 Search by words in old captures | Vision OCR at ingest (POC04) → SQLite FTS5 index; query UI in the shelf | — | `SearchIndex` + `OCRService` | WP-OCR |
| 6.5 Drag into any app | `NSDraggingSource` (`beginDraggingSession(with:event:source:)`) with file URL; `NSFilePromiseProvider` if deferring a copy is needed | — | `CaptureShelfController` | WP-F6a |

### F7 — Six looks

| Sub-feature | Recommended engine | Iume reuse | Gap | WP |
| :--- | :--- | :--- | :--- | :--- |
| 7.1 Theme model + switching | `MorphTheme` value type (Codable) → `MorphThemeController` observing `SettingsStore` | `SettingsStore`, `SettingsDesignSystem` | New `MorphThemeController` | WP-F7 |
| 7.2 Liquid glass on macOS 26+ | `NSGlassEffectView` / SwiftUI `glassEffect(_:in:)` (availability-gated; `NSGlassEffectView.h`, SwiftUICore) | `NSVisualEffectView` wrapper (`Overlays.swift:1573`) | `GlassBackgroundView` with availability switch | WP-F7 |
| 7.3 Three looks on macOS 14–15 (Glass/Clear/Smoke/Paper/Solid subset) | `NSVisualEffectView` materials + tint + `cornerRadius` + optional edge-highlight layer. Aligns with MorphGlass v1.1.0 `#questions`: 3 looks on macOS 14–15; full 6 looks (with Liquid Glass) on macOS 26+ | reuse wrapper | `MorphTheme` presets (3-look 14–15 mapping) | WP-F7 |
| 7.4 Animation presets | `NSAnimationContext`, Core Animation, existing `TabMotionProfile` vocabulary | `TabMotionProfile` (`Sources/IumeCore/UI/TabMotion.swift:8`), `HudSoundEngine`, CADisplayLink | `MorphMotion` constants | WP-F7 |

### F8 — Double-tap ⌥ trigger

| Sub-feature | Recommended engine | Iume reuse | Gap | WP |
| :--- | :--- | :--- | :--- | :--- |
| 8.1 Detect double-tap of a modifier, typing nothing | Pure `DoubleTapModifierDetector` (POC10 logic) fed by a `.listenOnly` CGEvent tap on `.flagsChanged` (POC10 created one; Iume has a tap at `ScrollController.swift:2154`) or a global flags monitor | existing event tap infra | `DoubleTapModifierDetector` | WP-F8 |
| 8.2 Remappable (any modifier / other keys) | `SettingsStore` key + `ShortcutRecord`-style capture UI (existing recorder is for Carbon chords; modifier double-taps need their own recorder) | `SettingsView` shortcut recorder conventions | `MorphTriggerSettings` | WP-F8 |
| 8.3 Context dispatch by pointer location | `PointerContextResolver`: `CGWindowList` hit-test (window/app under pointer, existing pattern in `InteractionManager.swift:78-97`) + AX hit-test (`AXUIElementCopyElementAtPosition`, `kAXURLAttribute`) for file/folder; Dock zone → app; menu bar zone → tray; screen edge → shelf | `InteractionManager`, `WindowRegistry` | `PointerContextResolver` + `MorphTriggerRouter` | WP-F8 |

### F9 — Safe with your files / trust

| Sub-feature | Recommended engine | Iume reuse | Gap | WP |
| :--- | :--- | :--- | :--- | :--- |
| 9.1 Originals never modified | Sibling output policy; staging + validation + atomic install; hash check (POC09) | — | `OperationJournal` | WP-HIST |
| 9.2 Undo after every edit/move | `NSUndoManager` registration + journal reverse ops + recoverable undo store (POC09) | — | `UndoCoordinator` | WP-HIST |
| 9.3 Nothing sent / offline | No `URLSession`; CI check greps `Sources/` for networking symbols | existing README claim | CI guard | WP-QA |
| 9.4 No Full Disk Access | Only touch user-pointed locations; no protected-folder sweep | — | permission docs/onboarding | WP-SETUP |
| 9.5 Minimal permissions | Accessibility (existing), Screen Recording (opt-in, for pictures), Calendars (opt-in, for next meeting), Automation (opt-in, for Music), Downloads (folder TCC) | `PermissionManager` | `MorphPermissionCoordinator` | WP-SETUP |

### F10 — Join windows (`#m-melt`, MorphGlass v1.1.0)

| Sub-feature | Recommended engine | Iume reuse | Gap | WP |
| :--- | :--- | :--- | :--- | :--- |
| 10.1 Drag-to-join glass (slow down & let go) & pull away to unjoin | Drag velocity + proximity dwell detector (`MouseStateKeeper` drag state + cursor delta) snapping adjacent window frames into a joined group; pulling a member past decouple threshold detaches it | `MagneticWindowEngine` (`MagneticWindowEngine.swift`, magnetic adhesion & chain decoupling), `MouseStateKeeper`, `WindowController` | New `WindowMeltDetector` + `WindowGroupCoordinator` | WP-F10 |
| 10.2 Proportional outer-glass group resize | Shared `NonActivatingOverlayPanel` bounding the joined group; dragging outer-glass edges/corners scales all member window rects proportionally and applies via AX | `NonActivatingOverlayPanel` (`Overlays.swift:197`), `BoxTilingEngine.resizeTiledWindow` / `resizeCornerIntersection` (`BoxTilingEngine.swift:658,746`), `WindowController` | New `OuterGlassResizeController` | WP-F10 |
| 10.3 Pick group layout (Columns, Grid, One big window, Bento) | Compute member frames within group bounding box for Columns, Grid, One big window (Tall/Wide), and Bento presets | `LayoutEngine` (`LayoutEngine.swift`), `BoxTilingEngine`, `crates/iume_engine/src/types.rs` (`LayoutMode`) | New `BentoLayoutPreset` + group layout adapter | WP-F10 |
| 10.4 Group minimise / restore | Observe AX `kAXWindowMiniaturizedNotification` on any member → set `kAXMinimizedAttribute` across all group members; unminimising one restores all and re-attaches group | `WindowObserver` (`WindowObserver.swift:16,105`), `WindowController` (`focus`, AX attributes) | New `GroupMinimizeCoordinator` | WP-F10 |
| 10.5 Saved "frames" reopened from screen edge | Persist named group layout + member app/window descriptors as JSON; edge-hover `NSPanel` drawer restores/launches apps and re-applies joined frame | `LayoutPersistenceManager` atomic JSON pattern (`LayoutPersistenceManager.swift:6`), `DisplayManager`, `NonActivatingOverlayPanel`, `WorkspaceManager` launch logic | New `SavedFramesStore` + edge frames drawer | WP-F10 |

---

## 2. Preservation map — existing Iume features (must not regress)

| Existing Iume capability (source of truth: `docs/FEATURE_MAP.md` §1, `IUME_COMPLETE_INVENTORY.md` §11) | How Phase 2 must treat it |
| :--- | :--- |
| Scroll strip, focus column, centred focus, manual layout | untouched (`LayoutEngine`, `ScrollController` — scroll physics sections are password-locked in `.scroll_lock.json`) |
| Grid / Tall / Wide / BSP / Row / Column modes, adaptive grid | untouched (`LayoutEngine`, `BoxTilingEngine`) |
| Column stacks, tabbed columns, tab bar, drag-to-reorder, tab effects | untouched (`WorkspaceManager`, `WorkspaceTabBar`, `TabMotionProfile`) |
| Gaps, margins, zero-gap mode, width presets | untouched |
| Multi-display strips, send-to-display, migrations | untouched; new panels read `DisplayManager` only |
| Neighbour-aware resize, free edge/corner resize, magnetic snapping, box studio | untouched |
| Virtual workspaces, Space throwing, Mission Control space tracking | untouched (`SpaceManager`) |
| Persistence (atomic JSON), stop & restore, per-app rules, small-window float | untouched; new `OperationJournal` is a separate file under Application Support |
| Focus follows mouse, mouse follows focus, modifier drag, titlebar reorder | untouched (`InteractionManager`, `MouseStateKeeper`) — new monitors must not interfere with gesture ownership |
| 120 Hz spring physics, trackpad gestures, loop mode tick, sound cues | untouched |
| Minimap HUD (3 styles, dial, edge rail), focus border, dimming, launch HUD, overlays | reused as-is; new panels never become key/main (`NonActivatingOverlayPanel`) |
| Remappable shortcuts, cheatsheet, legacy ⌥ shortcuts | untouched; new actions appended to `ShortcutAction` + `ShortcutCatalog.defaults()` (pattern in `FEATURE_MAP.md` §3) |
| Settings (8 panes), searchable sidebar | extended with new Morph panes; existing keys untouched; `resetToDefaults()` includes new keys |
| Menu bar item, launch HUD, Mac Setup checker, diagnostics, TCC repair, single instance | untouched; `StatusBarController` gains a submenu entry, not a rewrite |
| Privacy: offline, local UserDefaults+JSON, no telemetry | preserved; no new network code; new on-disk stores documented |
| Packaging: `scripts/package.sh`, `Info.plist`, entitlements, MIT licence | extended with privacy strings; entitlements unchanged (no sandbox) |
| Rust engine + C ABI (`crates/iume_engine`) | untouched; new engines are Swift-only unless a later phase decides otherwise |
| Scroll lock policy (`.agentrules`, `.scroll_lock.json`) | any Phase 2 change to locked sections requires the password protocol; Phase 1 touched none |

---

## 3. Feature coverage check — every MorphGlass feature has an approach

| MorphGlass item (site text) | Mapped in | Covered? |
| :--- | :--- | :---: |
| Drag a file onto a folder to open it; folders inside open at your pointer as deep as you want | F1.1–1.2 | ✅ |
| Remembers where that kind of file went last time, at the top | F1.4 | ✅ |
| Type to jump — part of a name finds a folder at any depth | F1.5 | ✅ |
| Make a folder without letting go | F1.6 | ✅ |
| Double-tap ⌥ on a file → what you can do to it opens right there | F2.0, F8 | ✅ |
| Photo: crop and resize · convert · remove background / give portrait a new background · blur faces · copy the words out · make a collage | F2.1–2.6 | ✅ |
| Video: turn into GIF · trim · join · speed up · get it under a size · keep only the sound · remove the sound | F2.7, F2.7a–f | ✅ |
| PDF: redact · sign · combine · pick pages · shrink · add a password · copy all the text | F2.8, F2.8a–c, F2.9 | ✅ |
| New file next to yours; original stays | F2.10, F9.1 | ✅ |
| Undo after every edit and every move | F1.7, F9.2 | ✅ |
| Tidy menu bar: apps wait under one arrow (macOS 14–15; macOS 26 not yet); hover drips down; arrow still works | F3.1–3.4 | ⚠️ macOS 14–15 ✅; macOS 26/27 degraded (D-01) |
| Pull tray to left/right screen edge; touch edge reveals; song/battery/next meeting above | F3.5–3.8, F3.10 | ⚠️ song = restricted (D-03) |
| Now-playing song (tray & edge reveal) | F3.10, F9.5 | ⚠️ Music Automation opt-in ✅; system-wide `MediaRemote` restricted (D-03) |
| Clock → next meeting + time in one other city | F3.6 | ✅ |
| Battery → how long left + app using most of it | F3.7 | ✅ (CPU proxy for "energy") |
| Sound → what's left in each AirPod + one click to switch to speakers | F3.8 | ⚠️ switch ✅, AirPods ✗ public API (D-03) |
| Icons in the menu bar "tell more" — per-icon hover drip | F3.9 | ✅ (best-effort via AX) |
| Rest on an app in the Dock → every window, minimised too; type to narrow; click to open | F4.1–4.5 | ✅ |
| Drag a file to an app in the Dock → its windows drop out; steer into one; window returns | F5.1–5.4 | ✅ |
| Screenshots and AirDrops land at the edge, not the desktop; hover slides out; find old ones by words; drag into any app | F6.1–6.5 | ✅ |
| Six looks: Liquid glass, Clear, Glass, Smoke, Paper, Solid (3 looks on macOS 14–15) | F7.1–7.4 | ✅ (Liquid Glass macOS 26+ only; 3 looks on macOS 14–15 per v1.1.0 `#questions`) |
| Join windows: drag to join glass (pull away to unjoin), proportional outer-glass resize, layouts (Columns, Grid, One big window, Bento), group minimise/restore, saved "frames" from screen edge | F10.1–10.5 | ✅ |
| Double-tap ⌥ does it all; pick any other keys in Settings | F8.1–8.3 | ✅ |
| Nothing is sent; no Full Disk Access; permissions limited to pointer, Screen Recording, Downloads (+Calendar/Music on demand) | F9.3–9.5 | ✅ |
| "More morphs are on the way" | — | out of scope |

**Unresolved restrictions carried forward:** (1) AirPods per-bud battery — no public API; (2) now-playing song — private MediaRemote or Automation; (3) energy-per-app — CPU proxy; (4) menu bar hiding on macOS 27 — public API degraded; (5) file-to-window delivery targets the app after raising the window, not a guaranteed specific window.

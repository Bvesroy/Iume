# Architecture Recommendation — Phase 1

**Goal:** add the MorphGlass feature set to Iume as **new, modular, protocol-bounded engines** inside `IumeCore`, reusing Iume's existing window intelligence, panels, permissions and persistence patterns, without changing the window manager or touching the password-locked scroll physics.

---

## 1. Principles (from the brief)

1. Preserve the existing Iume architecture and every working capability (preservation map: `FEATURE_ENGINE_MAPPING.md` §2).
2. Do not replace the window manager (no AeroSpace/yabai/yabai-like layer).
3. Avoid unnecessary runtime dependencies → **zero new SPM dependencies in Phase 2**; native-first.
4. Keep processing engines modular → one protocol per engine, `Native*` implementation first, optional external engines behind the same protocol.
5. Require validation before replacing or exporting files → stage → validate → atomically install; originals never written.
6. Offline-first → no `URLSession` anywhere in new code.
7. No uploads of private files → all processing local (Vision, AVFoundation, PDFKit, Core Image, SQLite).
8. No new private macOS APIs → public API surface only (existing private usage untouched).
9. Keep macOS 14.0 deployment target → every macOS 15+/26+ API behind `if #available` with a fallback.

---

## 2. Module layout (new code)

New namespace inside `Sources/IumeCore/` — existing files are touched only at explicit wiring points (§6). Folder names follow Iume's existing convention (capability folders under `IumeCore/`).

```
Sources/IumeCore/
├── Morph/                              # NEW top-level feature namespace
│   ├── Trigger/
│   │   ├── DoubleTapModifierDetector.swift   # pure state machine (POC10)
│   │   ├── MorphTriggerMonitor.swift         # CGEvent tap (.listenOnly, flagsChanged) + NSEvent fallback
│   │   ├── PointerContextResolver.swift      # CGWindowList hit-test + AX hit-test → PointerContext
│   │   └── MorphTriggerRouter.swift          # context → action surface (file/folder/Dock/menu bar/edge)
│   ├── FileNav/
│   │   ├── FolderHoverModel.swift            # ObservableObject: level stack, dwell, keyboard focus
│   │   ├── FolderTraversal.swift             # contentsOfDirectory + UTType classification (pure-ish)
│   │   ├── TypeToJumpIndex.swift             # subsequence matcher over lazily enumerated names
│   │   ├── DestinationMemory.swift           # [UTType → folder bookmark] persisted in UserDefaults
│   │   └── FolderNameAllocator.swift         # "New Folder", "New Folder 2" (pure, testable)
│   ├── DropPanel/
│   │   ├── MorphPanelController.swift        # NSPanel host (borderless, non-activating, .floating)
│   │   ├── FolderDropView.swift              # NSDraggingDestination (.fileURL)
│   │   └── MorphPanelLayout.swift            # pure geometry (pointer-anchored, display-bounded)
│   ├── Actions/
│   │   ├── QuickActionCatalog.swift          # which actions per UTType (pure table)
│   │   ├── QuickActionRouter.swift           # menu → runner
│   │   └── QuickActionOutputNaming.swift     # "<name>-edited.ext" collision-safe naming
│   ├── ImageOps/
│   │   ├── ImageEditing.swift              # protocol + NativeImageEditEngine (CoreImage/ImageIO)
│   │   ├── CropResizeOp.swift · ConvertOp.swift · CollageOp.swift
│   │   └── FaceBlurOp.swift                  # Vision face rects + CIGaussianBlur
│   ├── VideoOps/
│   │   ├── VideoEditing.swift              # protocol + NativeVideoEditEngine (AVFoundation: trim/GIF/join/speed/size/audio)
│   │   ├── VideoValidation.swift             # duration/size/codec/playable checks (POC05)
│   │   └── ExternalVideoEngine.swift         # optional: /usr/bin/avconvert or FFmpeg CLI
│   ├── PDFOps/
│   │   ├── PDFEditing.swift                # protocol + NativePDFEditEngine (PDFKit: sign/combine/pick/shrink/password/text)
│   │   ├── PDFRedactionEngine.swift          # burn-in redaction (POC06) + a11y text warning
│   │   └── PDFValidation.swift               # page count/size/text extraction checks
│   ├── OCR/
│   │   ├── OCRService.swift                  # protocol + NativeOCREngine (Vision, POC04)
│   │   ├── TesseractCLIService.swift         # optional external CLI provider
│   │   └── SearchIndexing.swift              # protocol + NativeSearchIndex (SQLite FTS5)
│   ├── Background/
│   │   ├── BackgroundRemoving.swift          # protocol + NativeBackgroundRemovalEngine (Vision + portrait bg blend, POC08)
│   │   └── MattingModelEngine.swift          # optional CoreML slot (Phase 3)
│   ├── MenuBar/
│   │   ├── MenuBarTrayController.swift       # extra NSStatusItem tray + hover panel + edge mode
│   │   ├── MenuBarSeparatorEngine.swift      # public length trick (≤ macOS 26), no-op on 27
│   │   └── InfoProviders/                    # ClockProvider (EventKit+TimeZone), BatteryProvider (IOPS), AudioProvider (CoreAudio)
│   ├── WindowFinder/
│   │   ├── WindowFinderModel.swift           # app → windows (reuses WindowDiscovery)
│   │   ├── DockHoverResolver.swift           # AX on com.apple.dock (Phase 2 first-with-AX task)
│   │   ├── WindowThumbnailProviding.swift    # protocol + NativeWindowThumbnailProvider (SCK + icon/name fallback)
│   │   └── FileDelivering.swift              # protocol + NativeFileDeliveryService (WindowController.focus + NSWorkspace.open)
│   ├── WindowJoin/                           # v1.1.0 (#m-melt); extends LayoutEngine/WorkspaceManager primitives
│   │   ├── WindowJoinCoordinator.swift       # drag-to-join glass, pull-away unjoin, group minimise/restore
│   │   ├── WindowGroupModel.swift            # joined group state + proportional outer-glass resize math
│   │   ├── BentoLayoutAdapter.swift          # Bento layout adapter (alongside Columns/Grid/One-big)
│   │   └── FramePresetStore.swift            # named "frames" persisted as JSON, reopened from screen edge
│   ├── Shelf/
│   │   ├── ScreenshotWatcher.swift           # FSEvents on configured location + Downloads
│   │   ├── CaptureClassifier.swift           # screenshot/AirDrop heuristics (pure)
│   │   └── CaptureShelfController.swift      # edge NSPanel + NSDraggingSource
│   ├── Appearance/
│   │   ├── MorphTheme.swift                  # six looks, Codable value type (pure)
│   │   └── GlassBackgroundView.swift         # NSVisualEffectView (14+) / NSGlassEffectView (26+) gate
│   └── History/
│       ├── OperationJournal.swift            # Codable entries, atomic JSON, hash check (POC09)
│       ├── UndoCoordinator.swift             # NSUndoManager registrations + reverse ops
│       └── UndoStore.swift                   # recoverable parked derived files under Application Support
└── MorphSupport/ (or same folder)
    ├── MorphPaths.swift                      # Application Support/Iume/{Journal,Shelf,Index}/
    ├── MorphPermissions.swift                # Screen Recording opt-in, Calendar, TCC prompts
    └── MorphSettings.swift                   # Codable settings snapshot + defaults keys
```

**Why this shape:** each item matches an existing Iume convention (capability folders, pure `LayoutEngine`-style value logic, `*Controller` AppKit hosts, `SettingsStore` keys, `PermissionManager` ownership). No existing file is renamed or moved. `WorkspaceManager` (4,380 lines) is **not** the home for this code.

---

## 3. Engine protocols (contracts)

Every engine is a protocol with an async Swift 6 API; pure data types are `Sendable` value types.

```swift
public protocol OCRService: Sendable {
    func recognizeText(in imageURL: URL, languages: [String]) async throws -> OCRResult
}
public struct OCRResult: Sendable, Codable { public let lines: [OCRLine]; public let durationMs: Double }

public protocol SearchIndexing: Sendable {
    func upsert(document: IndexedDocument) async throws
    func search(_ query: String, limit: Int) async throws -> [SearchHit]
}

public protocol ImageEditing: Sendable {
    func crop(_ url: URL, to rect: CGRect) async throws -> URL
    func resize(_ url: URL, to size: CGSize) async throws -> URL
    func convert(_ url: URL, to type: UTType) async throws -> URL
    func blurFaces(_ url: URL) async throws -> URL
    func collage(_ urls: [URL], layout: CollageLayout) async throws -> URL
}
public protocol BackgroundRemoving: Sendable {
    func removeBackground(from url: URL) async throws -> URL   // throws .noSubject when no instance found
}
public protocol VideoEditing: Sendable {
    func trimAndConvert(_ url: URL, range: CMTimeRange, preset: VideoPreset) async throws -> URL
    func validate(_ url: URL) async throws -> VideoValidationReport
}
public protocol PDFEditing: Sendable {
    func redact(_ url: URL, regions: [PDFRedactionRegion], options: PDFRedactionOptions) async throws -> URL
    func merge(_ urls: [URL]) async throws -> URL
    func extractText(_ url: URL) async throws -> String
}
public protocol WindowThumbnailProviding: Sendable {
    func thumbnails(for windows: [WindowId], cgIDs: [CGWindowID]) async -> [CGWindowID: CGImage]  // empty without Screen Recording
}
public protocol FileDelivering: Sendable {
    func deliver(_ urls: [URL], to window: WindowId, app: NSRunningApplication) async throws
}
```

**Rule:** `QuickActionRouter` never calls a framework directly — only protocols. Native implementations are `NativeOCREngine`, `NativeSearchIndex`, `NativeImageEditEngine`, `NativeBackgroundRemovalEngine`, `NativeVideoEditEngine`, `NativePDFEditEngine`, `NativeWindowThumbnailProvider`, `NativeFileDeliveryService` in the same folder; optional external ones (`TesseractCLIService`, `ExternalVideoEngine`, `MattingModelEngine`) are initialised only when the user enables them in Settings.

---

## 4. Core data models (pure, Codable, Sendable)

```swift
public enum PointerContext: Sendable, Equatable {
    case file(URL) ; case folder(URL) ; case dockApp(pid_t, bundleID: String?)
    case menuBarItem(owner: pid_t?) ; case screenEdge(displayID: CGDirectDisplayID, edge: Edge)
    case none
}
public struct OperationJournalEntry: Codable, Sendable {
    public enum Kind: String, Codable, Sendable { case move, editCopy, convert, redact, shelfIngest }
    public let id: UUID ; public let kind: Kind ; public let sourcePath: String ; public let destinationPath: String
    public let backupPath: String? ; public let createdAt: Date ; public let sha256OfOutput: String?
    public let appVersion: String ; public let revertedAt: Date?
}
public struct MorphTheme: Codable, Sendable, CaseIterable {           // six looks
    public enum Look: String, Codable, Sendable { case liquidGlass, clear, glass, smoke, paper, solid }
    public let look: Look ; public let cornerRadius: CGFloat ; public let tint: ThemeColor?
}
```

**Persistence locations (all local):**
- `~/Library/Application Support/Iume/Morph/journal.json` — atomic rewrite each operation (POC09).
- `~/Library/Application Support/Iume/Morph/UndoStore/<uuid>` — parked derived files (recoverable).
- `~/Library/Application Support/Iume/Morph/Shelf/` — captures moved to the edge store.
- `~/Library/Application Support/Iume/Morph/index.sqlite` — FTS5 index.
- `UserDefaults` (via `SettingsStore`) — theme, trigger, separator edge, destination memory (bookmarks, base64), feature toggles.

No files outside these locations and the user-chosen output siblings.

---

## 5. Key flows

### 5.1 Folder hover drop (F1)
```
global mouse drag (DragSessionWatcher) + pasteboard file URLs
   → PointerContextResolver: is pointer over a folder row / folder icon under a drag?
   → FolderHoverModel: 0.5 s dwell on folder → FolderTraversal lists children (background)
   → DropPanel shows level stack at pointer (MorphPanelController, bounded to display)
   → type → TypeToJumpIndex filter (subsequence) → Enter opens match
   → "New Folder" row → FolderNameAllocator → createDirectory
   → drop → FolderDropView.performDragOperation → FileDelivery? no: FileMover.move(url, into: dest)
   → OperationJournal.append + save (atomic) → FileManager.moveItem → undo toast (UndoCoordinator)
```
Failure gates: destination exists (collision prompt), permission error (TCC/sandbox), source and dest on different volumes (`moveItem` falls back to copy+delete — must be journaled as copy+remove and validated).

### 5.2 Quick edit (F2)
```
double-tap ⌥ → MorphTriggerMonitor → MorphTriggerRouter → PointerContextResolver(.file(url))
→ QuickActionCatalog.actions(for: UTType(url)) → menu at pointer
→ action → engine writes staged file next to original ("name-edited.ext" via QuickActionOutputNaming)
→ Validation (reopen with the same engine: dimensions/duration/codec/page count/text)
→ OperationJournal.append(kind: .editCopy, sha256) → atomic rename staged → final
→ undo toast (UndoCoordinator: move product to UndoStore, journal.revertedAt)
```
Redaction flow: `PDFRedactionEngine.redact` warns "redacted page text becomes non-selectable", writes burn-in PDF, validates page count/size and that the secret text is gone when it was provided (optional verification).

### 5.3 Find a window / drop into a window (F4/F5)
```
Dock AX hover (DockHoverResolver) → bundleID/pid → WindowFinderModel.windows(for:)
   → existing WindowDiscovery (AX kAXWindowsAttribute incl. minimised) joined with CGWindowList entry (CGWindowID)
   → cards: WindowThumbnailProvider (SCK, needs Screen Recording) or icon+title fallback
   → type → filter titles/app names
   → click → WindowController.focus(element:pid:cgWindowID:)        [existing]
   → drag file in → FileDeliveryService: focus(window) then NSWorkspace.open(urls, withApplicationAt:)
       (fallback: pasteboard + CGEvent ⌘V if post-event access)
```
Constraint: window previews require Screen Recording; without it show names (and icon) — never fail.

### 5.4 Captures shelf (F6)
```
startup → resolve screenshot folder (CFPreferences "com.apple.screencapture" → location → else ~/Desktop) + ~/Downloads
FSEvents stream → CaptureClassifier (UTType image, filename "Screenshot…"/"Screen Shot…", AirDrop heuristics)
→ CaptureShelfController: move into Shelf store (journaled, undoable) → OCRService → SearchIndex.upsert
→ edge NSPanel per display: hover → reveal; search field → FTS5 query; drag out → NSDraggingSource file URL
```

### 5.5 Menu bar tray (F3)
```
MenuBarTrayController: extra NSStatusItem (own anchor) + hover tracking
≤ macOS 26 → MenuBarSeparatorEngine inflates the anchor's length (public) so items left of it park off-screen;
              collapse/expand animates length; "drag to edge" stores edge + offset and creates edge hit zone
macOS 27  → separator engine is a no-op (POC07); tray shows own menu with info providers
Info providers (opt-in permissions): ClockProvider (EventKit + TimeZone), BatteryProvider (IOPS + proc_pid_rusage proxy),
                                     AudioProvider (CoreAudio output switch), AXNearbyStatusProvider (Accessibility)
```

### 5.6 Trigger (F8)
```
MorphTriggerMonitor: existing/new listen-only CGEvent tap(.flagsChanged) → DoubleTapModifierDetector
→ on double-tap: PointerContextResolver (CGWindowList under pointer → app/window;
                  AX element at position → AXURL file/folder; Dock zone → DockHoverResolver;
                  menu bar zone; edge zone) → MorphTriggerRouter dispatches to the right surface
Remappable: settings store holds trigger spec (modifier key + maxGap).
```

### 5.7 Join windows (`#m-melt`, v1.1.0)
```
window drag near another window + dwell/slow-down → WindowJoinCoordinator (reuses Iume's magnetic adhesion)
→ glass frame joins group (WindowGroupModel) → move/resize together (pull away to unjoin)
→ outer-glass drag → proportional group resize via LayoutEngine/WorkspaceManager primitives
→ layout picker (Columns, Grid, One big window, Bento via BentoLayoutAdapter)
→ minimise one → group melts into Dock & restores joined
→ save as named "frame" (FramePresetStore JSON) → reopen from screen edge
```
Note: `IumeCore/Morph/WindowJoin/` extends `LayoutEngine` / `WorkspaceManager` read-only/additive hooks without altering locked scroll physics.

---

## 6. Wiring points into existing Iume (minimal edits)

| Existing file | Change (small, additive) | Risk |
| :--- | :--- | :--- |
| `Sources/Iume/main.swift` | instantiate `MorphCoordinator` (only when a new `morphEnabled` setting is on) | low |
| `Sources/IumeCore/UI/StatusBarController.swift` | add submenu "Morph" items (Quick edit, Find window, Shelf, Tray toggle) | low |
| `Sources/IumeCore/Settings/SettingsStore.swift` | new `@Published` keys + defaults (`morphEnabled`, `morphThemeLook`, `morphTrigger`, `morphScreenshotShelfEnabled`, `morphDestinationMemory`, `morphSeparatorEdge`, …) + include in `resetToDefaults()` | low (follow `FEATURE_MAP.md` §3 pattern) |
| `Sources/IumeCore/Shortcuts/ShortcutManager.swift` | new `ShortcutAction` cases? Only for fixed chords (e.g. "Open Morph menu"); double-tap modifier lives in `SettingsStore` trigger spec | low; keep existing registrations untouched |
| `Sources/IumeCore/UI/SettingsView.swift` | new "Morph" pane(s) — settings only | medium (file is large; edits isolated to new views) |
| `Sources/IumeCore/Workspace/WorkspaceManager.swift` | **no behavioural change**; only call `MorphCoordinator` hooks (e.g. active display, window registry accessors) — if any accessor needs exposure, add a read-only method | medium — keep additive, do not touch scroll/physics paths |
| `Sources/IumeCore/UI/Overlays.swift` | reuse `NonActivatingOverlayPanel`; do not edit existing panel code | low |
| `Sources/IumeCore/UI/WindowPreviewCapturer.swift` | leave as-is for Phase 2; Phase 3 replaces the capture call with `NativeWindowThumbnailProvider` (`WindowThumbnailProviding`, SCK) behind availability | medium (API obsoleted at target 15) |
| `Resources/Info.plist` | add `NSCalendarsFullAccessUsageDescription`; optional `NSDesktopFolderUsageDescription`, `NSDocumentsFolderUsageDescription`, `NSDownloadsFolderUsageDescription` | low |
| `Package.swift` | **no new dependency**; if new module folders are inside `IumeCore` target, nothing changes | none |
| `Tests/IumeCoreTests/` | add test suites for pure logic and engines (POC fixtures) | none |

**Files explicitly NOT to touch in Phase 2:** `Sources/IumeCore/Controller/ScrollController.swift` (locked physics), `Sources/IumeCore/LayoutEngine/*`, `Sources/IumeCore/Physics/*`, `crates/iume_engine/*` (unless a later phase needs Rust), `.scroll_lock.json` sections.

---

## 7. Concurrency and lifecycle model (Swift 6)

- **Actors:** `NativeOCREngine` (`OCRService`), `NativeSearchIndex` (`SearchIndexing`), `NativeVideoEditEngine` (`VideoEditing`), `NativePDFEditEngine` (`PDFEditing`), `PDFRedactionEngine`, `NativeImageEditEngine` (`ImageEditing`), `NativeBackgroundRemovalEngine` (`BackgroundRemoving`) are `actor`s (request queues, cancellation).
- **UI:** `FolderHoverModel`, `WindowFinderModel`, `MorphTrayModel` are `@MainActor ObservableObject` (Iume convention).
- **Engine calls from UI:** `Task { try await engine… }` with cancellation on panel close; progress via `AsyncStream` or `@Published`.
- **Timing:** hover dwell uses a single coalesced `Task.sleep` cancelled on pointer move; never a `Timer` per element.
- **Event taps:** one listen-only tap for flagsChanged added alongside Iume's scroll tap; callback hops to `@MainActor` via `Task { @MainActor in }` exactly like `ScrollController` does.
- **Memory:** OCR images are processed from URLs (Vision `VNImageRequestHandler(url:)`); no full-resolution images held after use; rasterise PDF pages at 2× and release; thumbnails capped (e.g. 480 px) and cached in `NSCache`.
- **Failure isolation:** every engine returns `Result`/throws typed errors; a failing engine must never crash or block Iume's window manager (calls hop to background actors).

---

## 8. Availability and compatibility strategy (macOS 14 baseline)

| Feature | Baseline (macOS 14) | macOS 15+ | macOS 26+ | Gate |
| :--- | :--- | :--- | :--- | :--- |
| Window previews | `CGWindowListCreateImage` (current) or SCK 14+ | SCK (`SCScreenshotManager` 14+) | SCK | `if #available(macOS 14.0, *)` for SCK; replace deprecated call before raising target |
| Liquid Glass looks | `NSVisualEffectView` materials + own highlight | same | `NSGlassEffectView` / `glassEffect` | `if #available(macOS 26.0, *)` |
| AVFoundation export | `exportAsynchronously` (deprecated 15) | `export(to:as:) async` | same | `if #available(macOS 15.0, *)` |
| Menu bar separator collapse | public length trick works | works | mac 26 works; **27 no reflow** | runtime OS check; no-op on ≥ 27 |
| Vision foreground mask | macOS 14+ API | ✅ | ✅ | `@available(macOS 14.0, *)` (deployment target is 14, so direct) |
| EventKit full access | macOS 14+ `requestFullAccessToEvents` | ✅ | ✅ | direct (target 14) |

Compile verification: every POC compiled with `-target arm64-apple-macos14.0` against the 27 SDK. Raising the deployment target to 15 later requires the preview migration (documented risk R8).

---

## 9. Security, privacy and permission posture

- **Offline invariant:** new code adds no `URLSession`/`NWConnection`; CI check greps `Sources/` for networking symbols (extend the existing offline claim test if any).
- **No uploads:** Vision, Core Image, AVFoundation, PDFKit, SQLite — all local; ScreenCaptureKit captures local windows only.
- **Least privilege:** Accessibility (existing), Screen Recording (opt-in, only for window pictures; request on user action via `CGPreflightScreenCaptureAccess`/`CGRequestScreenCaptureAccess`), Calendars (opt-in, for next meeting), Automation (opt-in, for Music now-playing), folder TCC for Desktop/Documents/Downloads when the user drops/points there.
- **No Full Disk Access** requested; no global file scan.
- **File safety:** staged → validated → atomic install; original never modified; journal before action; undo store retains products; hash verification on undo; redaction explicitly irreversible with a warning.
- **Input hygiene:** never build shell strings for external CLIs — pass argument arrays to `Process`; sanitise filenames for output sibling names; no `eval`/AppleScript string interpolation of user paths (if AppleScript is used, use `NSAppleScript` with quoted file descriptors carefully or ScriptingBridge).
- **Code signing/entitlements unchanged** (not sandboxed; hardened runtime flags as-is).

---

## 10. Testing strategy (Phase 2)

| Level | What | Where |
| :--- | :--- | :--- |
| Pure unit tests | `DoubleTapModifierDetector`, `TypeToJumpIndex`, `FolderNameAllocator`, `QuickActionCatalog`, `CaptureClassifier`, `MorphPanelLayout`, theme decoding, journal Codable, hashing, naming | `Tests/IumeCoreTests/Morph*Tests.swift` — Iume style |
| Engine tests (fixtures from POCs) | OCR fixture image → tokens; FTS5 round-trip; image crop/resize/convert; PDF burn-in → extraction check; video generate+trim+validate; Vision mask path/`noSubject`; journal+undo round-trip | same, with temp dirs only |
| Integration (permission-gated) | Real AX window enumeration/raise, Dock AX, CGEvent tap events, ScreenCaptureKit thumbnails, NSWorkspace file delivery — run manually inside the installed Iume app | `scripts/audit/…` or a live-test target |
| Regression gates | `swift test` (existing suites) + `bash scripts/audit/run-all-tests.sh` + `python3 tools/scroll_lock.py verify -v` must stay green; no locked-section edits | CI |

---

## 11. Phasing proposal for Phase 2 (incremental, each slice shippable)

1. **WP-SETUP** — snapshot working tree; Info.plist keys; `MorphPaths`; `SettingsStore` keys; `MorphCoordinator` scaffold with feature flag off.
2. **WP-HIST** — `OperationJournal`, `UndoCoordinator`, `UndoStore` (tested with POC09 scenarios).
3. **WP-F8** — trigger monitor + `PointerContextResolver` + router skeleton (double-tap works; dispatch logs only).
4. **WP-F1** — folder hover drop panel (the emblematic MorphGlass interaction) using `OperationJournal`.
5. **WP-OCR** — `OCRService` + `SearchIndex` (+ optional Tesseract provider).
6. **WP-F2a/b** — quick action catalog + image ops (crop/convert/face blur/background removal/collage) + OCR copy.
7. **WP-F2c/d** — video ops + PDF ops + burn-in redaction.
8. **WP-F4/F5** — window finder (Dock AX + SCK thumbnails + fallback) and file→window delivery.
9. **WP-F6** — screenshot/AirDrop watcher + shelf + OCR search.
10. **WP-F3** — menu-bar tray + separator engine (≤26) + info providers (opt-in permissions).
11. **WP-F7** — `MorphTheme` six looks (system glass on 26+; materials on 14–15).
12. **WP-F10** — `WindowJoin` (`#m-melt` v1.1.0, if included in Phase 2 per `D-05`): drag-to-join glass, Bento layout, proportional resize, group minimise/restore, saved edge "frames".
13. **WP-QA** — offline grep guard, accessibility labels/VoiceOver for new panels, docs, CHANGELOG, README, `scripts/package.sh` untouched except Info.plist already handled.

Each WP ends with: tests green, existing audit suite green, no scroll-lock changes, manual validation inside the installed app where permissions are needed.

---

## 12. Why not alternative architectures

| Alternative | Why not |
| :--- | :--- |
| Add these features to `WorkspaceManager` | 4,380-line class already owns the window manager; mixing file/OCR/video engines there would violate modularity and risk regressions |
| Separate helper XPC processes per engine | Extra complexity, no security need (no sandbox escape), IPC latency; the engines are in-process and cancellable |
| Embed a general file-manager framework (e.g. Path Finder-like) | No verified open-source candidate of adequate quality; own small models + native APIs measured fast enough (POC03) |
| Build on a third-party UI toolkit | Iume is AppKit/SwiftUI; native panels/menus are proven (POC03) and need no dependency |
| Use FFmpeg/ImageMagick/libvips as defaults | Licence/packaging burden and bridging for gains not needed by the feature list (see `TECHNOLOGY_COMPARISON.md`) |
| Use private MediaRemote/Nearbility/menu-bar entitlement now | Violates the "no private APIs" constraint for new code; kept as owner decisions D-01/D-03 |

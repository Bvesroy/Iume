# macOS API Feasibility — Phase 1

All availability, deprecation and API-surface statements below were read from the installed SDK headers (`xcrun --show-sdk-path` → `/Library/Developer/CommandLineTools/SDKs/MacOSX.sdk`, SDK 27, where `xcrun --show-sdk-version` reports `27.2`; also checked via compile targets 14.0 and 15.0). Runtime results come from the POCs in `experiments/phase1-poc/` run on macOS 27.0.1 (26A434), arm64. Tags: **[S]** SDK header, **[P]** POC output, **[V]** verified locally, **[W]** web/repo, **[A]** assumption.

**Constraint reminder:** new features use **public APIs only**; Iume already contains some private symbols (listed in §12) which are left untouched; no SIP changes, no private entitlements, no security workarounds.

---

## 1. Permission model landscape

| Permission (TCC service) | What it unlocks | Triggered by | Cost to the user |
| :--- | :--- | :--- | :--- |
| **Accessibility** (already required by Iume) | AX window enumeration/frames/titles/minimise state, AX raise/main, AX hit-test under pointer (`AXUIElementCopyElementAtPosition`), AX Dock inspection, CGEvent posting (with post-event access), CGEvent taps | `AXIsProcessTrusted()` / `AXIsProcessTrustedWithOptions` | Already granted (Iume's core permission) |
| **Screen Recording** (new, optional) | `kCGWindowName` (window titles), `CGWindowListCreateImage`, ScreenCaptureKit content (window thumbnails) | `CGRequestScreenCaptureAccess()`, first SCK call | One toggle; MorphGlass also asks for it, with a names-only fallback |
| **Calendars (full access)** (new, optional) | Next meeting via EventKit | `EKEventStore.requestFullAccessToEvents` (macOS 14+) | One prompt; needs `NSCalendarsFullAccessUsageDescription` in Info.plist |
| **Automation (Apple Events)** (existing key present) | Scripting Music / Spotify for "now playing" | `NSAppleScript` / OSA | One prompt per app |
| **Downloads / Desktop / Documents folder access** (TCC, non-sandboxed apps) | Listing those protected folders | First `FileManager` access from the app | System prompt, one per folder [A — expected on macOS 14+; not exercised in CLI harness] |
| Input Monitoring | CGEvent taps (listen) *if* Accessibility were not granted | — | Not needed: Iume is already Accessibility-trusted and auth'd tap uses it |

---

## 2. Window intelligence (mandated investigation)

### 2.1 Discovering windows

| API | Scope | Availability | TCC | Evidence |
| :--- | :--- | :--- | :--- | :--- |
| `CGWindowListCopyWindowInfo(_:_:)` (`CoreGraphics/CGWindow.h:170`) | All on-screen/all windows: owner name, owner PID, window number, bounds, layer, alpha, sharing type; `kCGWindowName` only with Screen Recording | Public, not deprecated | None for metadata | **[P]** 103 windows (final run), 49 layer-0, 12 owners, names 8/103 without Screen Recording |
| AX `kAXWindowsAttribute` on `AXUIElementCreateApplication(pid)` | Accessible windows per app: title, position, size, minimised, fullscreen, subrole | Public (`ApplicationServices`) | Accessibility | Already used by Iume (`WindowDiscovery.swift:153`); POC harness untrusted (`AXIsProcessTrusted=false`) |
| `NSWorkspace.shared.runningApplications` | Running apps, activation policy | Public (AppKit) | None | **[P]** 4 regular apps listed |
| `ScreenCaptureKit.SCShareableContent` (`SCShareableContent.h`, macOS 12.3+) | Displays/windows/applications for capture | Public; `SCScreenshotManager` macOS 14.0+ (`SCScreenshotManager.h:135`) | Screen Recording | **[S]**; POC skipped (no Screen Recording in harness) |
| Private `_AXUIElementGetWindow(AXUIElement, *CGWindowID)` | Map AX window → CGWindowID | Private, already used by Iume (`WindowController.swift:7`) | — | **[V]** |

**Window layers observed on macOS 27.0.1** (from POC01/POC07): desktop elements are negative layers (`-2147483626 … -2147483602`), normal windows `0`, menu bar window **24**, menu-bar status items **26**, assorted overlay layers `3, 8, 17, 20, 21, 23, 25, 101, 103, 999, 3000, 3003, 4000`, and “wallpaper/desktop” very high values `2147483628/30`. Do **not** hard-code the status-item layer as 25 on 27 — filter `20…30` or by owner/geometry. **[P]**

### 2.2 Associating a window with its application

- CGWindowList gives `kCGWindowOwnerPID` → `NSRunningApplication(processIdentifier:)` gives bundle id, name, icon. **[P]**
- AX `AXUIElementGetPid(axWindow, &pid)` is the inverse. **[S]**
- Iume's `WindowDiscovery` pairs AX windows with the CGWindow catalog by exact CGWindowID (via `_AXUIElementGetWindow`) or nearest-bounds fallback (`WindowDiscovery.swift:220-256`). **[V]** Reuse for the window finder.

### 2.3 Previews

- `CGWindowListCreateImage` is `SCREEN_CAPTURE_OBSOLETE(10.5, 14.0, 15.0)` — "Please use ScreenCaptureKit instead." (`CGWindow.h:223,274`). **Verified by compilation:** warning at target 14.0, **error** at target 15.0. **[S][V]**
- Replacement: `SCScreenshotManager.captureImage(contentFilter:configuration:)` (macOS 14.0+, `SCScreenshotManager.h:135-153`), building an `SCContentFilter(desktopIndependentWindow:)` from `SCShareableContent.windows`. Requires Screen Recording. `captureImage(in:)` is macOS 15.2+; `captureScreenshot` is macOS 26.0+. **[S]**
- Iume's current preview path (`WindowPreviewCapturer.swift:54`) works only while the deployment target stays 14. **[V]**
- Fallback without Screen Recording: app icon + window title (if AX title is available without Screen Recording — AX titles do **not** need Screen Recording; CGWindow `kCGWindowName` does). **[P]/[A]** — POC observed CGWindow names missing; AX titles were not measurable in the untrusted harness. Phase 2 must test AX title access without Screen Recording.

### 2.4 Activation

- `NSRunningApplication.activate(options:)` — public; in the untrusted CLI harness `activate(Finder)` returned `true` but `NSWorkspace.frontmostApplication` remained Brave Browser (Finder had no window; CLI process lacks cooperative-activation standing) **[P]**. Iume's in-app path combines `NSRunningApplication.activate()` with AX `kAXMainAttribute = true` + `AXUIElementPerformAction(kAXRaiseAction)` and private `_SLPSSetFrontProcessWithOptions` (`WindowController.swift:1438-1469`), which is the proven in-production route. Reuse it.
- `kAXRaiseAction` + `kAXMainAttribute` are public AX APIs (`AXActionConstants.h`, `AXAttributeConstants.h`). **[S]**

### 2.5 Dock icon → app windows (F4/F5)

- The Dock is the `com.apple.dock` process; its icons are AX elements under an `AXList` (accessible via Accessibility). AltTab/DockDoor demonstrate the technique (GPL — behaviour reference only) **[W]**.
- Public alternative without AX: `CGWindowListCopyWindowInfo` + hit-testing the pointer against the Dock's window bounds; map the icon's screen rect to an app by… the Dock's accessibility label is the reliable association → **Accessibility required**. **[A]** to be implemented in Phase 2.
- For "all windows including minimised": AX `kAXWindowsAttribute` on the app's AX element includes minimised windows (`kAXMinimizedAttribute` true) — Iume's `WindowDiscovery` already reads it **[V]**. CGWindowList `.optionAll` also lists minimised windows (they remain in the list). **[P]** (103 total vs 4 on-screen in the final run; 111/7 in an earlier run).

### 2.6 File → specific window

- No public API "drop a URL into window W". Public composition:
  1. `NSWorkspace.open([url], withApplicationAt: appURL, configuration:)` → the app opens the file (POC02: **479 ms**, URL received by helper app) **[P]**.
  2. `NSPasteboard.general.writeObjects([url as NSURL])` then synthesize ⌘V → paste into the focused window; needs `CGPreflightPostEventAccess` (Accessibility grants it for an app; the CLI harness reported `false`) **[P]**.
  3. Raise the desired window first with AX (`kAXMainAttribute`, `kAXRaiseAction`) so the open/paste lands there; app-specific behaviour (some apps open a new window regardless) **[A]**.
  4. Simulated drag with `CGEvent` mouse events to the window's CG bounds — same post-event permission; fragile across Spaces/fullscreen. **[A]**
- Drag **into our panel** is fully public: `registerForDraggedTypes([.fileURL])` + `NSDraggingDestination` (`draggingEntered`/`performDragOperation`) — POC03 verified the capture of the file URL from a mock `NSDraggingInfo` and rendered the panel. **[P]**

---

## 3. Menu bar control (mandated investigation): what is possible and what is not

### 3.1 Public API surface (own status item)

From `AppKit/NSStatusBar.h` and `AppKit/NSStatusItem.h` **[S]**:
- `NSStatusBar.system.statusItem(withLength:)`, `removeStatusItem(_:)`, `NSVariableStatusItemLength`, `thickness` (22.0 measured).
- `NSStatusItem.length` (can be changed at runtime — used by the separator trick), `behavior` (macOS 10.12+), `visible`/`isVisible` (**"visible in the status bar even if it is obscured by the application menu"** — own item only, persisted by `autosaveName`), `autosaveName`, `button` (`NSStatusBarButton` → any `NSView`: tracking areas for hover, hit-testing).
- Menus: `NSMenu` assigned to `menu`; or custom `NSPanel` anchored via `button.window` frame.
- POC07: item created, button window frame reported (55×33), `autosaveName` "Item-0" auto-assigned, item removed cleanly. **[P]**

### 3.2 Other apps' status items — what public APIs do and do not give

| Possibility | Public API? | Evidence |
| :--- | :--- | :--- |
| Discover other apps' status-item windows (owner, pid, bounds, layer, window number) | **Yes** — `CGWindowListCopyWindowInfo`, layer 26 on macOS 27 (filter 20…30) | POC07 listed `Vorssaint` items at x=0 w=2 and x=645 w=179 alongside the layer-24 menu bar window **[P]** |
| Read their titles/names | Only with **Screen Recording** (`kCGWindowName`) | POC01: 8/103 names without permission **[P]** |
| Click/press another app's status item | **Accessibility** (`AXUIElementCopyElementAtPosition` + `AXPress` on the status item's AX element, or `CGEvent` click at its bounds) | API surface verified **[S]**; technique used by menu-bar managers **[A]** |
| Read/observe their AX element (role `AXMenuBarItem`/`AXMenuExtra`) | **Accessibility** — used by Hidden Bar's macOS 27 engine to locate sections ("the sandbox blocks the Accessibility reads") | **[W]** |
| **Hide/reposition** another app's status item | **No public API.** Options: (a) **separator-length trick**: inflate your own `NSStatusItem.length` so the system reflows items left of it off-screen — works **macOS ≤ 26** (Hidden Bar `LegacyLengthEngine` comment "macOS <= 26 reflows around any length"); (b) on **macOS 27** the reflow no longer happens (POC07: length 3000 shifted nothing **[P]**); Hidden Bar now uses a **private service** (`HBNativeVisibility*`, private entitlement, `MenuBarClientCore.VisibilityRestrictionError`) which "macOS 27.4 Beta 1 refuses … when the process lacks the private entitlement" **[W]**; (c) **AX**-based attempts (moving elements) are not supported by AppKit — [A] unreliable. |
| Dock app icon hover (F4/F5) | **Accessibility** on `com.apple.dock` | AltTab/DockDoor practice **[W]** |

### 3.3 Documented macOS 27 restrictions (from Hidden Bar 1.13.4/1.15 notes, macOS 27.0.1/27.2.1)

> "macOS hides some of its own items whenever any app hides menu bar icons … Focus, Now Playing, Camera controls, Live Activities, User, Siri, Stage Manager."; "macOS 27 also ignores that request for third-party apps that run from outside the system Applications folder"; "Clicking the clock while the bar is collapsed expands the bar for a moment." — `docs/macos27-known-limits.md` **[W]**

**Conclusion (menu bar):** under the no-private-API constraint, Iume can (1) provide its own proper tray/anchor item with hover info and menus, (2) on **macOS 14–26** implement the public separator-length collapse ("apps wait under one arrow; drag the arrow to position"), (3) on **macOS 27** show the tray and such system info as it can, but cannot fully hide third-party items without a private entitlement. Owner decision **D-01**.

### 3.4 Contextual information providers (per icon)

| Info | Public API | Availability | Permission / key | Feasibility |
| :--- | :--- | :--- | :--- | :--- |
| Next meeting | EventKit `EKEventStore`, `requestFullAccessToEvents` (macOS 14+, `EKEventStore.h:84`), `predicateForEvents(withStart:end:calendars:)` | macOS 14+ | Calendars full access + `NSCalendarsFullAccessUsageDescription` | ✅ Public |
| Time in another city | Foundation `TimeZone(identifier:)`, `DateFormatter` | all | none | ✅ Public |
| Battery % / time remaining / charging | IOKit `IOPSCopyPowerSourcesInfo`, `IOPSCopyPowerSourcesList`, `IOPSGetPowerSourceDescription` (`IOKit/ps/IOPowerSources.h`, `IOPSKeys.h`) | all | none | ✅ Public |
| App using most energy | No public "energy" API. Proxy: `proc_pid_rusage(pid, RUSAGE_INFO_V4, …)` (`usr/include/libproc.h:111`) CPU-time deltas across `NSWorkspace.runningApplications` | all | none (CPU deltas are a weaker proxy) | ⚠️ Approximate |
| Now playing song | Private `MediaRemote` (`/System/Library/PrivateFrameworks/MediaRemote.framework` exists **[V]**, not in public SDK); or Apple Events to Music/Spotify (Automation) | private | Automation prompt (public route) | ⚠️ Restricted |
| Switch audio output (sound) | CoreAudio `AudioObjectSetPropertyData` on `kAudioHardwarePropertyDefaultOutputDevice` (`AudioHardware.h:610`) + `AudioObjectGetPropertyData` for device list | all | none | ✅ Public |
| AirPods per-bud battery | IOBluetooth public headers expose **no battery API** (only SDP attribute constant `kBluetoothSDPAttributeIdentifierHIDBatteryPower`); AirBattery uses a private "Nearbility Engine" | private | — | ⚠️ Restricted |

---

## 4. PDF redaction (mandated investigation)

- **PDFKit** (`PDFKit/*.h`): `PDFDocument` (load/save/merge/split/search/string), `PDFPage` (draw into `CGContext` via `draw(with:toContext:)`, `thumbnail(of:for:)`), annotations (`PDFAnnotation` incl. `kPDFMarkupTypeRedact` markup type). **No API removes text from the content stream.** **[S]**
- **Visual overlay is not redaction**: POC06 added a filled black `PDFAnnotation` over `SECRET-TOKEN-12345`; both `PDFDocument.string` and `pdftotext` still returned the secret. **[P]**
- **Vector redraw is not redaction either**: drawing the page into a new `CGPDFContext` and filling a black rect keeps the text operators; `pdftotext` still found it. **[P]**
- **Permanent (proven)**: render the redacted page to a 2× bitmap (`CGContext` → `drawPDFPage`), burn the black box into the bitmap, write the bitmap as the new page inside a `CGPDFContext`, and copy the untouched pages with `drawPDFPage` (they stay vector/selectable). Result: secret gone from `PDFDocument.string` **and** `pdftotext`; page 2 text still extractable; page count 2 and media box 612×792 preserved; size 16,525 → 55,237 bytes. **[P]**
- Alternative engines: **MuPDF** has real content-stream redaction (`pdf_apply_redactions`) but AGPL-3.0; **PDFium** (BSD-3) renders/extracts but has no redaction API; **qpdf** (Apache-2.0) transforms structure, does not redact. **[W]**
- Trade-off: burn-in loses selectable text on the redacted page only (accepted industry practice for irreversible redaction). Phase 2 should present this explicitly to the user and never silently flatten the whole document.

---

## 5. File safety (mandated investigation)

| Requirement | API | Verified result |
| :--- | :--- | :--- |
| Atomic write / no torn files | `Data.write(to:options:[.atomic])` (tmp + rename) | POC03: 1 MB in 0.7 ms, no `.tmp` residue; POC09: journal rewritten atomically decodes cleanly **[P]** |
| Cross-process coordination | `NSFileCoordinator` (`coordinate(writingItemAt:options:error:byAccessor:)` / reading) | POC03: coordinated write/read returned the expected content **[P]** |
| Persisted access to a location the user picked | `URL.bookmarkData(options: [.withSecurityScope])` + `URL(resolvingBookmarkData:options:relativeTo:bookmarkDataIsStale:)` | POC03/09: round-trip OK unsandboxed, 860–1,152 bytes, `stale=false` **[P]** |
| Replace only after validation | Write staged sibling → re-open + validate → `FileManager.replaceItemAt(_:withItemAt:backupItemName:options:)` | POC09: validated then swapped; backup created (`.usingNewMetadataOnly` **moved** the original to backup) **[P]** |
| Undo move/edit | Journal-first + reverse move; derived-file undo = move product to an undo store (never delete the original) | POC09: undo restored source with identical SHA-256, product parked in undo store **[P]** |
| Recovery after interruption | Atomic journal on disk; journal is written *before* the action; on launch, reconcile journal against filesystem | POC09 pattern; Phase 2 must implement the reconcile on launch **[A]** |
| Sandbox permissions | Iume is **not sandboxed** → no security-scoped-bookmark entitlement needed; TCC still gates Desktop/Documents/Downloads for the app | **[V]** entitlements file; TCC prompt behaviour **[A]** |
| Trash | `FileManager.trashItem(at:resultingItemURL:)` | Public API **[S]**; not POC'd |
| xattrs / metadata preservation | `URL.resourceValues` / `copyItem` preserves by default; `replaceItemAt` with `usingNewMetadataOnly` replaces metadata — choose deliberately | **[S]** |

---

## 6. OCR and indexing (mandated investigation)

- **Apple Vision `VNRecognizeTextRequest`** (`Vision/VNRecognizeTextRequest.h`): `recognitionLevel` `.accurate`/`.fast`, `recognitionLanguages`, `usesLanguageCorrection`, `automaticallyDetectsLanguage` (macOS 13+), revision 3 (macOS 13+) — `supportedRecognitionLanguagesAndReturnError` returned **33 languages** on this OS (`en-US, fr-FR, it-IT, de-DE, es-ES, pt-BR, zh-Hans, zh-Hant, yue-Hans, yue-Hant, ko-KR, ja-JP, …`) **[P]**.
- **POC04 numbers:** `.accurate` 6/6 expected tokens, confidence 1.00, **177 ms warm**; the **first-ever** `.accurate` request on the machine took **28.8 s** (one-time model warm-up; later processes 150–180 ms) **[P]**. `.fast` 24 ms. Runs on-device (no network call was made by the code).
- **Tesseract 5.5.6 CLI** (Homebrew, Apache-2.0): 6/6 tokens, 201 ms including process launch **[P]**. Languages: 100+ via traineddata; needs external data files.
- **Spotlight / NSMetadataQuery:** only returns items the Spotlight indexer has indexed. On this Mac the user's actual screenshot location (`/Users/bves/Developer/Projects/ScreenShot`, from `defaults read com.apple.screencapture` **[V]**) was **not** indexed — `mdls` “could not find” a real PNG and `mdfind` returned nothing **[V]**. `kMDItemIsScreenCapture` is not in the SDK headers searched **[S]**. → Own index.
- **Index store:** system SQLite **FTS5** verified (`CREATE VIRTUAL TABLE … USING fts5(x)`, `unicode61`); POC04 query 0.02–0.24 ms; persisted DB 24,576 bytes for 3 docs **[P]**. Punctuation tokenization note: `2026-0042` must be quoted as a phrase or indexed with a custom tokenizer.
- **File watching:** FSEvents (`FSEventStreamCreate` in `CoreServices/FSEvents.framework`) and/or `DispatchSource.makeFileSystemObjectSource` (vnode) — public, no TCC for the watch itself (reading the folder is TCC-gated for protected folders). Not POC'd (no watcher in POCs); `defaults read com.apple.screencapture` verified the configured path **[V]**.

---

## 7. Video processing (mandated investigation)

- **AVFoundation** (`AVFoundation/*.h`): `AVAssetExportSession` presets (22 compatible presets reported for the test asset **[P]**), `supportedFileTypes`, `timeRange`, `AVAssetExportPresetHEVCHighestQuality` → `hvc1`, `AVAssetExportPreset960x540` → `avc1`; `AVAssetReader`/`AVAssetWriter` for frame-accurate/trim-less pipelines; `AVAssetImageGenerator` for thumbnails; `AVPlayerItemVideoOutput` for preview.
- **Deprecations [S]:** `exportAsynchronouslyWithCompletionHandler:` deprecated macOS 15 (`API_DEPRECATED_WITH_REPLACEMENT("export(to:as:) async throws", macos(10.7, 15.0)…)`, `AVAssetExportSession.h:273-275`); `maxDuration`/`estimatedOutputFileLength`/`exportPresetsCompatibleWithAsset` deprecated macOS 13–15; `AVAssetExportSession` property APIs (`status`, `error`, `progress`, `cancelExport`, etc.) deprecated 27.0. These deprecations in `AVAssetExportSession.h` are wrapped in `#if defined(__swift__)` (Swift-specific deprecations, not Objective-C). New async `export(to:as:)` is the forward path.
- **POC05 results:** trim 0.5–2.0 s + preset export → 1.50 s / 134 KB / 3.4–5.5 ms; HEVC export → `hvc1`, 1.00 s, 145 KB, 91–94 ms; `/usr/bin/avconvert` → `hvc1`, 1.50 s, 229 KB, ≈2.0–2.1 s; `ffmpeg` → H.264 960×540, 93.8 KB, 317–382 ms. Outputs validated via `AVURLAsset` (`playable=true`, duration, natural size, codec fourCC, bitrate) and `ffprobe` **[P]**.
- **Codecs:** H.264/HEVC/ProRes (encode via VideoToolbox), HEIF/AV1 decode (OS/Apple silicon dependent) — exact matrix per OS to be recorded in Phase 2 **[A]**. FFmpeg CLI covers the long tail (AV1/VP9/VP8/MPEG-2/…).
- **Distribution:** FFmpeg default build is LGPL-2.1+ (GPL-2.0+ with `--enable-gpl`) — external CLI slot avoids obligations on Iume (`LICENSE_AUDIT.md`).

---

## 8. Background removal (mandated investigation)

- **Vision `VNGenerateForegroundInstanceMaskRequest`** — `API_AVAILABLE(macos(14.0), ios(17.0)…)`, revision 1 (`VNGenerateForegroundInstanceMaskRequest.h:19-30`) **[S]**; result `VNInstanceMaskObservation` with `instanceMask` (`CVPixelBuffer`), `allInstances` (`IndexSet`), `generateMaskedImage(ofInstances:fromRequestHandler:croppedToInstancesExtent:)`, `generateScaledMaskForImage(forInstances:fromRequestHandler:)` (`VNObservation.h:751-789`) **[S]**.
- **POC08/08b:** 15 of 18 system sample photos → 1–2 instances in 12–20 ms, masked PNG written; 3 photos without a salient subject (and a Big Sur thumbnail) → "no observation"; synthetic subject → 1 instance, 15 ms, correct cut-out; output verified by inspection (`results/poc08_masked_synthetic-apple.png`) **[P]**.
- **Vision `VNGeneratePersonSegmentationRequest`** (macOS 12+) — always produced a mask (2016×1512, 48 ms warm, 1.7 s cold) but person-only **[P]**.
- **Open-source models:** BiRefNet (MIT), U²-Net (Apache-2.0), DIS (Apache-2.0), BRIA RMBG-1.4 (licence "other") — all require CoreML conversion and shipping model weights (tens–hundreds of MB) **[A]**; none is a drop-in Swift package. rembg is Python.
- **Offline:** Vision requests ran without explicit network calls; whether the model is fully OS-resident needs an offline check in Phase 2 **[A]**.
- **Recommendation:** native Vision engine first; CoreML slot behind a protocol.

---

## 9. Floating panels, themes, animation

- `NSPanel(styleMask: [.borderless, .nonactivatingPanel])`, `level = .floating`, `collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]`, `isOpaque=false`, `hasShadow` — all public; POC03 built and rendered one; Iume already uses `NonActivatingOverlayPanel` (`Overlays.swift:197`). **[P][V]**
- `NSVisualEffectView` materials (`hudWindow`, `popover`, `sidebar`, `underWindowBackground`, …) — Iume wrapper at `Overlays.swift:1573`. **[V]**
- **Liquid Glass (macOS 26+)**: `NSGlassEffectView` (`API_AVAILABLE(macos(26.0))`), `NSGlassEffectContainerView` (26.0), `NSGlassEffectViewStyle{Regular, Clear}`, `tintColor`, `cornerRadius`, `contentView`; `effectIsInteractive` 27.0 (`NSGlassEffectView.h`) **[S]**. SwiftUI `glassEffect(_:in:)`, `GlassEffectContainer`, `.buttonStyle(.glass)` `@available(macOS 26.0, *)` (`SwiftUICore.swiftinterface:3082-3085, 11708, 1757`) **[S]**.
- Animations: `NSAnimationContext`, Core Animation (`CABasicAnimation`/`CASpringAnimation`), SwiftUI springs, `CADisplayLink` (macOS 14+; Iume uses it for scroll frames).
- **Six looks mapping (proposal):** Liquid glass → `NSGlassEffectView(.regular)`/`glassEffect` on 26+, `NSVisualEffectView(.hudWindow)` + custom edge highlight on 14–15; Clear → `.clear` glass / `.underWindowBackground`; Glass → `.regular` glass / `.popover` material; Smoke → dark `.hudWindow`; Paper → opaque warm background; Solid → opaque theme colour. All parameters live in a `MorphTheme` value type.
- Fallback "edge refraction" without system glass: a Core Image/Metal displacement shader is possible (public) but out of scope for v1 **[A]**.

---

## 10. Screenshot & AirDrop collection

- Screenshot location: `UserDefaults(suiteName:)`/`defaults read com.apple.screencapture` → `location` (this Mac: `/Users/bves/Developer/Projects/ScreenShot` **[V]**); defaults to `~/Desktop` when unset.
- Watching: FSEvents stream on the screenshot folder + `~/Downloads` (public); filter new regular files with image UTTypes; classify screenshot names (`Screenshot …`, `Screen Shot …`) and AirDrop arrivals (Downloads + `com.apple.quarantine` xattr presence + creation date) **[A — heuristic to validate in Phase 2]**.
- Moving a capture "to the edge": `FileManager.moveItem` to an app-managed store (Application Support) — must be undoable and journaled; requires read/write TCC access to the source folder (prompt for Desktop/Downloads) **[A]**.
- Dragging out: `NSDraggingSource` on the shelf item (`beginDraggingSession(with:event:source:)`), pasteboard item `NSURL` (or `NSFilePromiseProvider` to defer copy) **[S]**.
- OCR search across old captures: Vision + FTS5 index (POC04) keyed by file path + content hash **[P]**.

---

## 11. Trigger, hover and pointer context

- **Double-tap ⌥:** CGEvent tap (`CGEvent.tapCreate`, `.listenOnly`, mask `flagsChanged`) — created in POC10 even with `CGPreflightListenEventAccess=false` **[P]**; Iume already creates a CGEvent tap for scroll interception (`ScrollController.swift:2154`) with Accessibility trust. Alternative `NSEvent.addGlobalMonitorForEvents(matching: [.flagsChanged])` (global monitors for key events need Accessibility; modifier-only events are delivered when trusted **[A]**). Detector logic is pure: two `.maskAlternate` down transitions within ≤0.35 s with no other modifiers between (POC10 verified the state machine). "Types nothing" is satisfied because `.flagsChanged` is only observed, never consumed.
- **Hover:** `NSEvent.addGlobalMonitorForEvents(matching: [.mouseMoved])` — already used by Iume (`InteractionManager.swift:52`); `NSEvent.mouseLocation` is permission-free **[P]**; `NSScreen.screens` gives display frames.
- **Pointer context (file URL under pointer):** `AXUIElementCopyElementAtPosition(AXUIElementCreateSystemWide(), x, y, &element)` then walk parents for `kAXURLAttribute` (Finder items expose `AXURL`), or `CGWindowList` hit-test to identify the window/app. Needs Accessibility; not executed in the untrusted harness **[S][A]**. MorphGlass also says it needs "What's under your pointer".
- **Edge hover:** pure geometry + mouseMoved monitor (no new permission).

---

## 12. Private APIs already in Iume (context — not added by Phase 1)

| Symbol | Use | File |
| :--- | :--- | :--- |
| `_AXUIElementGetWindow` | AX window → CGWindowID | `Sources/IumeCore/Controller/WindowController.swift:7` |
| `GetProcessForPID` | PSN for front-process calls | `WindowController.swift:10` |
| `CGSDisableUpdate`/`CGSReenableUpdate`, `SLS*` fallbacks | atomic screen updates | `WindowController.swift:677-683` |
| `_SLPSSetFrontProcessWithOptions`, `SLPSPostEventRecordTo` | focus handoff | `WindowController.swift:692-698` |
| CGS connection / active space / display spaces | Spaces tracking | `Sources/IumeCore/Space/SpaceManager.swift:22-50` |

Phase 1 recommends **no new private APIs** for MorphGlass features. If the owner later wants full macOS 27 menu-bar hiding, that needs a private entitlement/API and is decision **D-01**.

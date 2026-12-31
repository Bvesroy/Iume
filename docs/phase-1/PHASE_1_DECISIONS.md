# Phase 1 Decisions Log

Decision records for Phase 1 (research & feasibility). Each records what was decided for the Phase 2 implementation plan, the evidence behind it, what was rejected, and the consequences. **Only open decisions requiring the owner's answer are marked OPEN.**

Status values: **ACCEPTED** (closed by evidence), **APPROVED** (owner-approved for Phase 2), **OPEN** (needs the owner), **DEFERRED** (Phase 3+).

---

## Closed decisions (evidence-backed)

| ID | Decision | Evidence | Rejected alternatives | Consequences / revisit if |
| :--- | :--- | :--- | :--- | :--- |
| P1-01 | **Native-first stack, zero new SPM dependencies in Phase 2** — Core Image/ImageIO, AVFoundation, PDFKit+CoreGraphics, Vision, AX/CGWindowList, NSStatusItem, NSVisualEffectView/NSGlassEffectView (26+), system SQLite FTS5, FSEvents, NSUndoManager + JSON journal, CGEvent tap | POCs 01–10 all passed at `arm64-apple-macos14.0`; measured costs far under budgets; `github_candidates.tsv` shows no candidate beating native under the constraints | libvips, ImageMagick, OpenCV, MetalPetal, MuPDF, PDFium default, GRDB/SQLite.swift default | revisit if a required format/codec or matting quality is not met |
| P1-02 | **Search index = system SQLite FTS5**, own thin C-API wrapper | POC04: FTS5 available, 0.02–0.24 ms queries, 24 KB DB, no dependency | GRDB.swift 7 / SQLite.swift 0.18 (MIT but need `swift-tools-version:6.1` + CI Xcode change), Spotlight/NSMetadataQuery (user's screenshot folder not indexed — **[V]**) | revisit if FTS5 features are insufficient or an ORM is wanted |
| P1-03 | **OCR = Apple Vision `VNRecognizeTextRequest` (.accurate)** with `.fast` first-pass option; Tesseract only as optional external CLI provider | POC04: 6/6 tokens @ 177 ms warm vs Tesseract 201 ms; 33 languages; on-device | Tesseract embedded (needs traineddata + C++ bridging), OCRmyPDF (Python), SwiftOCR (stale) | revisit for languages outside Vision's 33 or measured accuracy gaps |
| P1-04 | **Background removal = Vision `VNGenerateForegroundInstanceMaskRequest`** behind `BackgroundRemoving`; `noSubject` is a first-class outcome | POC08/08b: 12–20 ms, 15/18 sample photos + synthetic OK; nothing without salient subject | CoreML matting model now (BiRefNet MIT / U²-Net Apache-2.0 / RMBG-1.4 "other" non-commercial), rembg (Python) | revisit if quality is insufficient on real portraits → CoreML slot (BiRefNet preferred; licence MIT; **not** RMBG-1.4, which is gated non-commercial only) |
| P1-05 | **Video = AVFoundation** (`AVAssetExportSession` presets; `AVAssetReader/Writer` for custom; validation by reopening the asset); `/usr/bin/avconvert` optional fallback; FFmpeg optional external CLI only | POC05: 3.4–5.5 ms preset trim, 91–94 ms HEVC, all validated; `AVAssetExportSession.exportAsynchronously` deprecated macOS 15 → use `export(to:as:)` when gated | FFmpeg embedded (LGPL relink obligations) or GPL build; HandBrake (GPL app); GPAC | revisit for codecs AVFoundation cannot read/encode (AV1 encode, VP9, etc.) |
| P1-06 | **PDF = PDFKit for read/edit** + **own burn-in redaction engine** (rasterise redacted page, copy other pages vector) | POC06: overlay and vector-redraw both keep text extractable; burn-in removes it from PDFKit **and** pdftotext; page 2 stays vector; 16.5→55 KB | MuPDF redaction (AGPL), PDFium (BSD, no redaction API), qpdf (Apache, no redaction), rasterise whole document (loses all text) | revisit if selectable text on redacted pages is required → MuPDF (licence decision) or text-reinsertion OCR layer |
| P1-07 | **Window intelligence = reuse Iume's existing `WindowDiscovery` / `WindowController` / `WindowObserver`**; add ScreenCaptureKit `NativeWindowThumbnailProvider` (`WindowThumbnailProviding`, macOS 14+) with names-only fallback | POC01: CGWindowList works unprivileged (49–57 windows across 12–14 owners); names need Screen Recording; `CGWindowListCreateImage` obsoleted at target 15 **[S][V]**; Iume already AX-driven | AltTab/DockDoor code (GPL-3.0), AeroSpace/yabai (must not replace WM), SCShareableContent as primary enumerator | revisit when deployment target is raised to 15 (preview migration is mandatory then) |
| P1-08 | **File safety = journal-first + staged/validated + atomic install + recoverable undo store**; originals never written; security-scoped bookmarks for remembered folders | POC09: hash-intact undo, atomic journal, bookmark round-trip, validated `replaceItemAt` | direct in-place edits; no journal; trash-only undo | revisit if users want in-place editing (would need backups) |
| P1-09 | **Trigger = listen-only CGEvent tap `.flagsChanged` + pure `DoubleTapModifierDetector`** (existing Iume tap/monitor infrastructure) | POC10: tap created, monitor active, detector verified; Iume already uses a CGEvent tap and needs Accessibility | third-party hotkey libraries (KeyboardShortcuts) — unnecessary | revisit if modifier double-tap cannot coexist with Iume's scroll tap at runtime (test inside the app) |
| P1-10 | **Screenshot/AirDrop capture = FSEvents on the runtime `com.apple.screencapture` location + `~/Downloads`**, own OCR/FTS5 index; never Spotlight | **[V]** custom screenshot location on this Mac; mdls/mdfind failed there; POC04 OCR+FTS5 | NSMetadataQuery (`kMDItemIsScreenCapture`), Desktop-only assumption | revisit if FSEvents latency or TCC prompts prove problematic |
| P1-11 | **Panels/looks = the six looks as a `MorphTheme` value type**; `NSVisualEffectView` on 14–15, system glass (`NSGlassEffectView`/`glassEffect`) on 26+; no third-party UI dependency | **[S]** availability annotations; Iume already has panel and material wrappers; POC03 panel render | third-party glass libs (small/unmaintained), custom Metal shader in v1 | revisit if edge-refraction look on 14–15 is demanded (CoreImage/Metal shader) |
| P1-12 | **New code lives in `IumeCore/Morph/*`; existing files touched only at wiring points**; no edits to scroll-lock sections; no new dependencies; offline only | `ARCHITECTURE_RECOMMENDATION.md` §2/§6; repository inspection | integrating into `WorkspaceManager`, helper XPC processes | — |
| P1-13 | **Menu bar hiding of other apps: implement the public separator-length technique for macOS 14–26; on 27 the tray degrades (own item + info providers)** — no private API in Phase 2 | POC07 (no reflow on 27.0.1); Hidden Bar `LegacyLengthEngine`/`NativeVisibilityBridge`/`macos27-known-limits.md` **[W]** | private entitlement now (OPEN D-01) | resolve with D-01 |
| P1-14 | **Licence policy: embed only permissive (MIT/Apache-2.0/BSD-3); LGPL only as dynamic/external; no GPL/AGPL linking; external CLIs (FFmpeg/Tesseract) are user-installed tools** | `LICENSE_AUDIT.md` (all licences verified via API/file) | GPL code from AltTab/DockDoor/Ice; AGPL MuPDF/AirBattery; BRIA RMBG-1.4 default | revisit per feature need with legal review |
| P1-15 | **Phase 2 must start with a snapshot commit of the existing working tree** (40 files, +3,731/−2,008 uncommitted) | `git diff --stat` **[V]**; branch `main` ahead of origin by 1 | starting work on top of a dirty tree | — |
| P1-16 | **Deployment target stays macOS 14.0** in Phase 2; macOS 15+/26+ APIs behind `#available` | `Package.swift` `.macOS(.v14)`; POC compile target 14.0; `CGWindowListCreateImage` obsoleted at 15 **[S][V]** | raising to 15/26 now (forces preview migration + drops macOS 14 users) | owner may approve a target change later |

---

## Owner-approved decisions (D-01 to D-05)

### D-01 — Menu bar management — **APPROVED WITH PLATFORM LIMITATIONS**
- Retain supported functionality on macOS versions where the researched public separator-length approach works.
- On macOS 26/27, do **not** attempt to hide or reposition other applications' status items using private APIs or unsupported tricks.
- Implement Iume's own menu bar/tray experience and contextual information.
- Preserve the best available UX without pretending unsupported functionality works.

### D-02 — Screen Recording permission — **APPROVED**
- Request permission only when the user invokes a feature that requires it.
- Explain why access is required before presenting the system permission flow.
- Do not request Screen Recording permission unnecessarily at application startup.
- Handle denial and revocation gracefully and provide alternative functionality (e.g., names + app icons) where possible.
- Never bypass macOS permission controls.

### D-03 — Music and Now Playing — **APPROVED WITH OPT-IN**
- Optional integration with the Music application through supported AppleScript mechanisms is acceptable.
- Make the functionality explicitly configurable.
- Request Automation permission only when the user activates the corresponding feature.
- Do not use private `MediaRemote` frameworks and do not claim to provide system-wide Now Playing access.

### D-04 — Permanent PDF redaction — **APPROVED**
- Use the tested 2× bitmap burn-in approach for pages containing permanent redactions.
- Preserve untouched PDF pages as vector content whenever possible.
- Remove the original underlying content from redacted pages and verify that removed content cannot be recovered through text extraction or ordinary PDF inspection.
- Preserve the original source file.
- Clearly disclose that redacted pages become rasterized, with corresponding effects on text selection, searchability, and image quality.
- Validate the exported PDF before marking the operation successful.

### D-05 — Phase 2 implementation order — **APPROVED**
1. Preserve and stabilize the existing repository.
2. Establish the Morph shared architecture and support services.
3. Integrate the contextual trigger, permissions, and safe-operation infrastructure.
4. Implement MorphGlass v1.1.0 **Join Windows** early using Iume's existing window/layout engines.
5. Integrate and regression-test the complete Phase 2 foundation.

---

## Deferred (Phase 3+ candidates)

| ID | Item | Why deferred |
| :--- | :--- | :--- |
| P1-DEF-01 | CoreML matting model slot (BiRefNet MIT) | only if Vision foreground mask quality is insufficient |
| P1-DEF-02 | FFmpeg CLI slot (`ExternalVideoEngine`) | only if codec coverage is needed; user-installed tool |
| P1-DEF-03 | Tesseract CLI slot | only for languages beyond Vision's 33 |
| P1-DEF-04 | GRDB.swift / SQLite.swift | only if the FTS5 wrapper grows into an ORM need |
| P1-DEF-05 | Custom Metal/CoreImage glass edge shader for macOS 14–15 | polish; system materials + highlight sufficient for v1 |
| P1-DEF-06 | Text-preserving PDF redaction (MuPDF or OCR re-layer) | depends on D-04 |
| P1-DEF-07 | macOS 27 native menu-bar visibility (private entitlement) | depends on D-01 |

---

## Phase 2 prerequisites checklist (exact)

- [x] Owner answers **D-01 … D-05** (recorded above as APPROVED / APPROVED WITH PLATFORM LIMITATIONS / APPROVED WITH OPT-IN on 2026-12-31).
- [x] Recoverable snapshot of the current working tree (`git_status.txt`, `working_tree.patch`, `untracked_files.tar.gz`) captured without altering `git` history or discarding user edits.
- [x] Approve `ARCHITECTURE_RECOMMENDATION.md` (module layout `Sources/IumeCore/Morph/*`, wiring points in §6).
- [ ] Approve `Info.plist` additions: `NSCalendarsFullAccessUsageDescription` (+ folder-access strings if Mac default descriptions are not used), and update existing `NSAppleEventsUsageDescription` if Music Automation is enabled.
- [x] Confirm no new SPM dependencies and no deployment-target change in Phase 2.
- [x] Confirm the locked scroll-physics protocol (`.agentrules`) remains untouched (no edits to locked sections).
- [x] Confirm the permission flow: Accessibility (existing) + opt-in Screen Recording (`CGPreflightScreenCaptureAccess` → `CGRequestScreenCaptureAccess` on user action only).
- [ ] Confirm the offline/CI guard (grep for `URLSession`/networking in new code).
- [ ] Re-run the four permission-limited POC paths **inside the installed Iume app** first (AX window enumeration/raise, AX hit-test, Dock AX hover, ScreenCaptureKit thumbnails, CGEvent post/⌘V delivery) — these were not executable from the CLI harness.
- [ ] Re-verify Vision OCR and foreground mask with network disabled (offline check).
- [ ] Record the full-Xcode Phase 2 baseline: `swift test` (blocked: no full Xcode / `SwiftUIMacros` on host) + `bash scripts/audit/run-all-tests.sh` + `python3 tools/scroll_lock.py verify -v`.

# Iume — Real-Mac Interactive Acceptance Tests

This document defines the mandatory pre-flight verification and interactive manual acceptance-test checklist for validating a CI-built `Iume.app` bundle on physical macOS hardware (macOS 14.0+).

---

## 1. Explicit Disclaimer — Cloud CI vs. Real-Desktop Proof

> **IMPORTANT — READ BEFORE SIGN-OFF:**
>
> Cloud CI checks — including `swift test` (`IumeCoreTests`), `cargo test` (`crates/iume_engine`), `python3 tools/scroll_lock.py verify -v`, and `./scripts/audit/run-all-tests.sh` (413 deterministic checks across Layout, Physics, Window/AX stubs, and Rust parity) — **validate compilation, pure geometry/physics math, and mocked/stubbed logic only**.
>
> **Cloud CI results MUST NOT be represented as proof of real-desktop macOS interaction.** Headless CI runners do not validate live WindowServer (`CGWindowListCopyWindowInfo` / SkyLight) behavior, real third-party `AXUIElement` mutations, TCC (`Accessibility` and `Screen Recording`) trust prompts, AppKit `NSPanel` focus/z-order, physical multi-display topology, trackpad/mouse hardware input, or visual rendering. Final release acceptance requires executing this checklist against the packaged `Iume.app` on a physical Mac.

---

## 2. Pre-Flight Setup on the Test Mac

Complete every pre-flight step before running any acceptance test. Do **not** mix `debug` and `release` artifacts in the same folder.

### 2.1 Download and Verify SHA-256 Checksum
1. Download the target CI artifact (`iume-debug-<short_sha>` or `iume-release-<short_sha>`) into an isolated directory:
   ```bash
   gh run download <run-id> -n iume-<config>-<short_sha> -D ./artifacts/iume-<config>-<short_sha>
   cd ./artifacts/iume-<config>-<short_sha>
   ```
2. Verify the SHA-256 manifest before extracting:
   ```bash
   shasum -a 256 -c SHA256SUMS.txt
   ```
   Confirm `Iume.app.zip: OK` (or `Iume-debug.app.zip: OK` for debug) and `build-metadata.json: OK` appear. **Stop if any file reports `FAILED`.**

### 2.2 Check `build-metadata.json` Commit SHA & Provenance
Inspect `build-metadata.json` and record its values in the **Acceptance-Test Run Record** (§4):
```bash
cat build-metadata.json
```
Verify:
- `commit_sha` and `branch` match the exact commit/PR under test.
- `configuration` (`debug` or `release`) matches the intended test target.
- `macos_version`, `xcode_version`, `swift_version`, and `sdk_version` are compatible with the test Mac (`LSMinimumSystemVersion` is `14.0`).
- `signing_mode` and `notarized` (`false` for CI artifacts) match expectations.

### 2.3 Unzip `Iume.app` and Install to `/Applications`
1. Extract the bundle using `ditto` so bundle symlinks and permissions are preserved (for debug builds, use `Iume-debug.app.zip`):
   ```bash
   ditto -x -k Iume.app.zip ./extracted-app/
   test -d ./extracted-app/Iume.app
   ```
2. Move/copy `Iume.app` into `/Applications/Iume.app` only after extraction succeeds (required by `PermissionManager.isInstalledInApplications` and to avoid macOS `AppTranslocation`):
   ```bash
   pkill -9 -x Iume 2>/dev/null || true
   rm -rf /Applications/Iume.app
   ditto ./extracted-app/Iume.app /Applications/Iume.app
   ```
3. Because CI builds have `notarized: false`, clear quarantine attributes if Gatekeeper blocks launch (or re-sign locally with a persistent `Iume Local Signer` / `Developer ID Application` certificate per `scripts/package.sh` if testing repeated builds without resetting TCC):
   ```bash
   xattr -cr /Applications/Iume.app
   codesign --verify --deep --strict --verbose=2 /Applications/Iume.app
   ```

### 2.4 Grant Accessibility & Screen Recording Permissions
1. Launch `/Applications/Iume.app`.
2. **Accessibility (`NSAccessibilityUsageDescription`)**:
   - When prompted (`"Iume" would like to control this computer using accessibility features`), open **System Settings → Privacy & Security → Accessibility**, toggle **Iume** **ON**, and authenticate.
   - If Iume was previously granted permission on an older build with a different `cdhash` and still fails `AXIsProcessTrusted()`, remove it with **−** (or use **Mac Setup & Conflict Checker** / `tccutil reset Accessibility com.iume.Iume`) and re-enable it.
3. **Screen Recording (`NSScreenCaptureUsageDescription`)**:
   - Open **System Settings → Privacy & Security → Screen & System Audio Recording** (or respond when `WindowPreviewCapturer` triggers the system prompt via Panoramic Strip Overview `⌃⌥O`) and toggle **Iume** **ON**.
   - Note whether `Iume` requires a quick relaunch or updates live when Screen Recording is granted.

---

## 3. Interactive Manual Acceptance-Test Checklist

Mark each item **Pass**, **Fail**, or **N/A** during live execution on the test Mac.

> **Codebase Alignment Note:** Capabilities marked *(Not implemented in current Iume codebase)* or *(Differs from current Iume design)* reflect an audit of `Sources/IumeCore` and `docs/FEATURE_MAP.md` at the time this checklist was written. If the artifact under test is expected to implement them (e.g., on a feature branch), mark **Fail** when absent; otherwise verify non-regression / safe fallback and record **N/A** with details in Notes.

| # | Capability | Test Procedure | Expected Behaviour | Status | Notes |
| :---: | :--- | :--- | :--- | :--- | :--- |
| 1 | **Window discovery** | Open 4–5 apps of mixed types (e.g., Safari, Finder, Ghostty/Terminal, Calculator, and a small dialog/Save sheet). Run **Kickstart & Arrange Windows** (`⌥⇧Space`) or **Re-align Strip** (`⌥⌘R`), then open and close a new window. | Standard resizable windows (`kCGWindowLayer == 0`) are discovered and tiled onto the horizontal strip; Calculator/fixed-size dialogs/sheets auto-float; Finder desktop and overlays (`layer != 0`) are ignored; new/closed windows update the strip live via `AXObserver`. | `[ ] Pass`<br>`[ ] Fail`<br>`[ ] N/A` | |
| 2 | **Window previews** | Trigger **Panoramic Strip Overview & Preview** (`⌃⌥O` or `⌥O`, or via the menu bar / Minimap center click). Hover, navigate with `←`/`→`, and select a column with `Return`. Also drag a window edge with `⌃⌥`-drag to observe footprint preview. | Strip Overview displays live thumbnails (`WindowPreviewCapturer`), app icons, titles, and stacked counts for each column; selecting a column dismisses the overlay and smoothly scrolls/focuses that window; live footprint preview (`BoxPreviewHUDController` / `BoxTilingEngine`) renders cleanly without lag. | `[ ] Pass`<br>`[ ] Fail`<br>`[ ] N/A` | |
| 3 | **Dock integration** | Test with the macOS Dock pinned at Bottom, Left, and Right, and with Dock Auto-Hide toggled ON/OFF. Click an already-managed app icon in the Dock (and use `⌘Tab`). Also verify Iume itself (`LSUIElement = true`) stays out of the Dock while HUDs avoid the Dock area. | Columns resize/reflow to `NSScreen.visibleFrame` without overlapping a visible Dock; floating HUDs (`MinimapHUDController`) sit flush with or comfortably above the Dock; clicking an off-screen managed app in the Dock smoothly pans the strip to focus it. | `[ ] Pass`<br>`[ ] Fail`<br>`[ ] N/A` | |
| 4 | **File-to-window drop** | Drag a file from Finder over a tiled app window (e.g., an image onto Preview/Browser, or a text file onto an editor) and release. Also test dragging a file over Iume's floating HUD. *(Not implemented as an Iume dropzone feature in `Sources/`; verify Iume does not intercept or break native app drops.)* | Native file-to-window drop succeeds on the target app without Iume hijacking focus, erroneously triggering window-grouping preview, or crashing; dragging over the HUD does not corrupt strip state. *(Record `N/A` if testing baseline Iume without custom file-drop support, or `Fail` if a file-drop feature was expected.)* | `[ ] Pass`<br>`[ ] Fail`<br>`[ ] N/A` | |
| 5 | **Global double-tap Option** | From another foreground app (e.g., TextEdit or Terminal), rapidly double-tap the `⌥` (Option) key; repeat with `⌥`-based text typing (e.g., `⌥+3`, `⌥+E`) and legacy `⌥` shortcuts if enabled. *(Not implemented in `Sources/` — `ShortcutManager` uses Carbon `RegisterEventHotKey` chords, not double-tap `⌥`.)* | If double-tap `⌥` is implemented on the build under test, the bound action/panel toggles reliably without swallowing normal `⌥` diacritics/chords. In standard Iume builds without double-tap `⌥`, double-tapping `⌥` produces no unintended hotkey trigger or stuck modifier state. | `[ ] Pass`<br>`[ ] Fail`<br>`[ ] N/A` | |
| 6 | **Accessibility permissions** | Test fresh launch without Accessibility permission, grant it in **System Settings → Privacy & Security → Accessibility**, then later revoke it while Iume is running, and finally re-grant it (and test **Mac Setup & Conflict Checker**). | Single-shot prompt appears at most once per session; `PermissionManager` detects grant via `com.apple.accessibility.api` watchdog and activates tiling without requiring restart or showing a prompt loop; revoking permission pauses window mutations cleanly without crashing. | `[ ] Pass`<br>`[ ] Fail`<br>`[ ] N/A` | |
| 7 | **Screen capture** | Revoke Screen Recording in **System Settings**, open **Panoramic Strip Overview** (`⌃⌥O`), observe behavior; then grant Screen Recording and re-open **Panoramic Strip Overview**. Also use Iume normally (tile, scroll, resize) for several minutes. | Without Screen Recording, `WindowPreviewCapturer` falls back gracefully to app icon + title (no crash); with Screen Recording granted, live window thumbnails (`CGWindowListCreateImage`) render crisply; routine window tiling/scrolling never triggers unexpected Screen Recording prompts. | `[ ] Pass`<br>`[ ] Fail`<br>`[ ] N/A` | |
| 8 | **Screenshot collection** | Capture system screenshots (`⌘⇧3`, `⌘⇧4`, `⌘⇧5`) while Iume is active, and open **Panoramic Strip Overview** repeatedly across 5+ windows and 2+ Spaces. *(Dedicated user screenshot collection/manager is not implemented in `Sources/`; `WindowPreviewCapturer` captures ephemeral in-memory previews only.)* | Native macOS screenshot UI/overlays are ignored (`cgWindowLayer != 0`) and not tiled onto the strip; Overview thumbnail capture refreshes accurately across Spaces without stale images, runaway memory growth, or unexpected files written to disk. | `[ ] Pass`<br>`[ ] Fail`<br>`[ ] N/A` | |
| 9 | **Menu bar interactions** | Click the Iume menu bar icon (`rectangle.split.3x1`). Exercise: **Kickstart**, **Stop & Restore**, **Layout Mode** submenu, **Strip Controls**, **Tabs** submenu, **HUD Instrument**, **Keyboard Shortcuts Cheatsheet** (`⌃⌥/`), **Mac Setup & Conflict Checker**, **Dump Window Diagnostics**, **Settings** (`⌘,`), and **Quit Iume**. | Every menu item opens its target action/window or updates checkmarks immediately (`StatusBarController.rebuildMenu()`); Managed Windows count reflects live state; **Settings** and **Mac Setup** windows open cleanly and float above the strip; **Quit Iume** exits cleanly. | `[ ] Pass`<br>`[ ] Fail`<br>`[ ] N/A` | |
| 10 | **Multi-display behaviour** | Connect 2+ displays (e.g., built-in Retina + external monitor). Tile windows on each display, press **Send to Next Display** (`⌃⌥N`), move mouse/focus across screens, and physically unplug/replug or toggle clamshell mode. | Each display maintains an independent horizontal strip (`DisplayManager`); `⌃⌥N` moves the focused window cleanly with proportional width migration; `MinimapHUDController` moves to/tracks the active screen; hot-unplug/replug reflows windows onto remaining displays without crashes or off-screen loss. | `[ ] Pass`<br>`[ ] Fail`<br>`[ ] N/A` | |
| 11 | **Floating panel focus and positioning** | Trigger **Minimap HUD**, **Slide Launch Control**, **Strip Overview** (`⌃⌥O`), **Cheatsheet** (`⌃⌥/`), and **Snap Radial Menu** (`⌃⌥B`) while typing in an editor or terminal. Switch HUD styles and test in full-screen / multiple Spaces. | Non-activating `NSPanel` overlays float above tiled windows (`canJoinAllSpaces`, `.floating`) without stealing keyboard focus from the active editor (except modal interactive panels when intended); panels stay centered/edge-aligned within `visibleFrame` and dismiss/auto-hide without flicker. | `[ ] Pass`<br>`[ ] Fail`<br>`[ ] N/A` | |
| 12 | **Folder hover and nested drag navigation** | In Finder, drag a file and hover over a folder (and nested subfolder) across tiled windows to trigger macOS spring-loading; also hover/drag window orbs inside the **Minimap HUD** (`MinimapHorizonEllipseView` / `MinimapHUDController`) and drag a tab out of a tab bar (`Overlays.swift`). *(Folder-hover nested drag navigation is not an Iume feature in `Sources/`.)* | Finder spring-loaded folder hover and nested drag work unobstructed over tiled Finder windows without Iume's scroll/mouse tap interfering; inside Iume, HUD orb hover/drag-to-reorder shows insertion markers and reorders columns smoothly, and tab tear-off detaches cleanly. | `[ ] Pass`<br>`[ ] Fail`<br>`[ ] N/A` | |
| 13 | **Six visual themes** | Open **Settings → Appearance** and the Menu Bar **HUD Instrument** submenu, and switch macOS between Light and Dark appearance. *(Note: current `MinimapHUDStyle` ships **10** HUD instrument styles plus tab-group color presets rather than "6 visual themes".)* | Switching HUD styles (`reconfigureStyle`) and macOS Light/Dark mode updates glass chrome, contrast, panel dimensions, and focus borders immediately without artifacts, clipping, or stale geometry, and persists across app restart. *(Verify all 6 themes if testing a 6-theme build, or all shipped HUD styles + appearance modes.)* | `[ ] Pass`<br>`[ ] Fail`<br>`[ ] N/A` | |
| 14 | **Join Windows** | Open 2+ windows of the same app (e.g., Finder or Terminal). Test **Group Same-App Windows** (`⌃⌥T`), **Group All Same-App Windows** (`⌃⌥⌘T`), **Drag Window to Group** (drop onto existing column with grouping preview), **Toggle Tab vs. Stack** (`⌃⌥⇧T`), **Detach Active Tab** (`⌃⌥⌘D`), and **Ungroup All Tabs** (`⌃⌥⇧U`). | Compatible windows join into a unified Chrome-style tab strip or vertical stack; clicking/cycling tabs switches windows instantaneously without losing state; drag-to-group shows `GroupingPreviewOverlayController` before drop; detach and ungroup restore independent columns cleanly. | `[ ] Pass`<br>`[ ] Fail`<br>`[ ] N/A` | |
| 15 | **Undo and file recovery** | Test window-frame recovery via **Stop & Restore Windows** (`⌥⇧S`), force-quit & relaunch to check `LayoutPersistenceManager` / `SettingsMemoryManager` state recovery, and test if per-window **Frame Undo** (`⌃⌥⌫`) or **File Recovery** exists. *(Note: `docs/FEATURE_MAP.md` §2 P1 lists Frame Undo as a roadmap gap, and no file-recovery subsystem exists in `Sources/`.)* | **Stop & Restore** returns all managed windows to their pre-tiling frames; relaunch restores persisted strip columns, widths, stacks, and settings atomically without data loss. *(Record `N/A` or `Fail` for Frame Undo / File Recovery per build expectations, and note exact behavior observed.)* | `[ ] Pass`<br>`[ ] Fail`<br>`[ ] N/A` | |

---

## 4. Acceptance-Test Run Record Template

Copy and complete one record per manual test run on physical hardware. Attach screenshots, screen recordings, or diagnostic dumps (`StatusBar → Dump Window Diagnostics...`) for any failed check.

```markdown
### Acceptance-Test Run Record

- **Date (UTC / Local):** YYYY-MM-DD HH:MM
- **Tester:** <Name / Handle>
- **Mac Model & Chip:** <e.g., MacBook Pro 14" (M3 Pro, 36 GB)>
- **macOS Version:** <e.g., macOS 15.x (Build XXXXX)>
- **Display Setup:** <e.g., Built-in Liquid Retina XDR + Dell U2723QE 4K @ 60Hz>
- **Artifact Name:** <e.g., iume-release-50ad606 / Iume.app.zip>
- **Commit SHA (from `build-metadata.json`):** <40-char SHA>
- **Build Configuration & Signing Mode:** <e.g., release / adhoc / developer-id, notarized: false>
- **SHA-256 Verification (`shasum -a 256 -c SHA256SUMS.txt`):** <PASS / FAIL>
- **Overall Verdict:** <PASS / PASS WITH N/A GAPS / FAIL>

#### Failures / Notes
- **Check #<N> (<Capability>):** <Observed behavior, reproduction steps, TCC/Console log excerpts, and whether a regression or expected unimplemented gap.>
- **Environment Notes:** <Conflicting tools disabled/enabled (Stage Manager, Magnet, Rectangle, macOS Edge Tiling, 3/4-finger swipe settings from Mac Setup Inspector).>
```

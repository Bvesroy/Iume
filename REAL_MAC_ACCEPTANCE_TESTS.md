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
1. Extract the bundle using `ditto` and move/copy `Iume.app` into `/Applications/Iume.app` only after extraction succeeds (required by `PermissionManager.isInstalledInApplications` and to avoid macOS `AppTranslocation`; for debug builds, use `Iume-debug.app.zip`):
   ```bash
   set -euo pipefail
   ditto -x -k Iume.app.zip ./extracted-app/ && \
     test -d ./extracted-app/Iume.app && \
     (pkill -9 -x Iume 2>/dev/null || true) && \
     rm -rf /Applications/Iume.app && \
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

Mark each item **Pass**, **Fail**, or **N/A** during live execution on the test Mac. Leave all status boxes and notes blank until the owner executes the tests on physical hardware.

> **Codebase Alignment Note:** Capabilities marked *(Not implemented in current baseline)* or *(Differs from current baseline design)* reflect an audit of `Sources/IumeCore` and `docs/FEATURE_MAP.md`. For baseline sign-off, verify non-regression / safe fallback and record **N/A** with details; if testing a build where the feature is expected, mark **Fail** when absent.

| ID & Capability | Purpose & Prerequisites | Step-by-Step Execution | Expected Result & Pass/Fail Criteria | Evidence & Failure Reporting | Status |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **RMA-01**<br>Window discovery | **Purpose:** Verify standard app windows are discovered and tiled while dialogs/overlays float.<br>**Prerequisites:** Accessibility ON; 4–5 apps open (Safari, Finder, Terminal/Ghostty, Calculator, Save sheet). | 1. Press `⌥⇧Space` (**Kickstart**) or `⌥⌘R` (**Re-align Strip**).<br>2. Open a new window and close an existing one. | **Expected:** Standard windows (`layer == 0`) tile horizontally; Calculator/sheets float; strip updates live.<br>**Pass:** All standard windows tiled, zero crashes.<br>**Fail:** Missing standard window, tiled overlay, or crash. | **Evidence:** Screenshot of tiled strip + `Dump Window Diagnostics`.<br>**On Failure:** Record app name, window layer, and diagnostics excerpt. | `[ ] Pass`<br>`[ ] Fail`<br>`[ ] N/A`<br>Notes: |
| **RMA-02**<br>Window previews | **Purpose:** Verify Panoramic Strip Overview thumbnails and live footprint preview.<br>**Prerequisites:** Accessibility + Screen Recording ON; 3+ tiled windows. | 1. Press `⌃⌥O` (**Strip Overview**).<br>2. Navigate with `←`/`→` and press `Return`.<br>3. `⌃⌥`-drag a window edge. | **Expected:** Overview shows live thumbnails, app icons, titles; `Return` focuses column; `⌃⌥`-drag shows footprint.<br>**Pass:** Thumbnails render and selection focuses.<br>**Fail:** Blank thumbnails (with Screen Recording ON), lag, or wrong focus. | **Evidence:** Screenshot of Overview + footprint.<br>**On Failure:** Note Screen Recording state and affected app. | `[ ] Pass`<br>`[ ] Fail`<br>`[ ] N/A`<br>Notes: |
| **RMA-03**<br>Dock integration | **Purpose:** Verify strip/HUDs respect Dock geometry and Dock clicks focus off-screen apps.<br>**Prerequisites:** Accessibility ON; 3+ apps tiled across strip. | 1. Test Dock at Bottom, Left, Right, and Auto-Hide ON/OFF.<br>2. Click an off-screen tiled app in the Dock. | **Expected:** Columns fit `visibleFrame` without Dock overlap; Iume stays out of Dock (`LSUIElement`); strip pans to clicked app.<br>**Pass:** No overlap and smooth focus pan.<br>**Fail:** Window/HUD clipped behind Dock or no pan. | **Evidence:** Screenshot with Dock Left/Bottom.<br>**On Failure:** Record Dock position and display resolution. | `[ ] Pass`<br>`[ ] Fail`<br>`[ ] N/A`<br>Notes: |
| **RMA-04**<br>File-to-window drop | **Purpose:** Verify native Finder file drops onto tiled windows are unobstructed. *(Not a custom Iume dropzone in baseline.)*<br>**Prerequisites:** Accessibility ON; Finder + Preview/TextEdit open. | 1. Drag a file from Finder over a tiled window and drop it.<br>2. Drag a file over Iume's Minimap HUD. | **Expected:** Target app receives file normally; Iume does not hijack focus or trigger grouping.<br>**Pass:** Native drop succeeds (or `N/A` for custom dropzone).<br>**Fail:** Drop blocked, focus stolen, or crash. | **Evidence:** Screen recording or screenshot of opened file.<br>**On Failure:** Note source/target app and strip state. | `[ ] Pass`<br>`[ ] Fail`<br>`[ ] N/A`<br>Notes: |
| **RMA-05**<br>Global double-tap Option | **Purpose:** Verify double-tap `⌥` does not break `⌥` typing or hotkeys. *(Not implemented in baseline `ShortcutManager`.)*<br>**Prerequisites:** Accessibility ON; TextEdit/Terminal focused. | 1. Rapidly double-tap `⌥` in TextEdit.<br>2. Type `⌥+3` / `⌥+E` and test `⌥`-based shortcuts. | **Expected:** Baseline: no unintended trigger or stuck modifier; `⌥` diacritics work.<br>**Pass:** Normal `⌥` input preserved (`N/A` if double-tap not in build).<br>**Fail:** Stuck `⌥` state or broken character input. | **Evidence:** TextEdit output + Console log.<br>**On Failure:** Record keyboard layout and stuck modifier behavior. | `[ ] Pass`<br>`[ ] Fail`<br>`[ ] N/A`<br>Notes: |
| **RMA-06**<br>Accessibility permissions | **Purpose:** Verify one-shot prompt, live grant detection, and revocation handling.<br>**Prerequisites:** Fresh install or reset TCC (`tccutil reset Accessibility com.iume.Iume`). | 1. Launch `/Applications/Iume.app` without AX.<br>2. Grant AX in System Settings.<br>3. Revoke AX while running, then re-grant. | **Expected:** At most 1 prompt; grant activates tiling without restart; revocation pauses mutations cleanly.<br>**Pass:** No prompt loop, no crash on revoke.<br>**Fail:** Repeated prompt loop or crash. | **Evidence:** Screenshot of Mac Setup Checker + System Settings.<br>**On Failure:** Attach `log show` / Console excerpt. | `[ ] Pass`<br>`[ ] Fail`<br>`[ ] N/A`<br>Notes: |
| **RMA-07**<br>Screen capture | **Purpose:** Verify graceful fallback when Screen Recording is denied and live previews when granted.<br>**Prerequisites:** Accessibility ON; Screen Recording initially OFF. | 1. Open Strip Overview (`⌃⌥O`) with Screen Recording OFF.<br>2. Grant Screen Recording and re-open `⌃⌥O`.<br>3. Tile/scroll for 2 minutes. | **Expected:** Fallback to icon+title when OFF; live thumbnails when ON; no unexpected prompts during tiling.<br>**Pass:** Clean fallback + live capture when ON.<br>**Fail:** Crash when OFF or blank when ON. | **Evidence:** Before/after screenshots of `⌃⌥O`.<br>**On Failure:** Record macOS version and TCC state. | `[ ] Pass`<br>`[ ] Fail`<br>`[ ] N/A`<br>Notes: |
| **RMA-08**<br>Screenshot collection | **Purpose:** Verify macOS screenshot UI is ignored by tiler and Overview capture doesn't leak. *(No separate user screenshot manager in baseline.)*<br>**Prerequisites:** Accessibility + Screen Recording ON; 5+ windows, 2+ Spaces. | 1. Take `⌘⇧3`, `⌘⇧4`, `⌘⇧5` screenshots while Iume runs.<br>2. Open/close `⌃⌥O` 5 times across Spaces. | **Expected:** Screenshot overlays ignored (`layer != 0`); thumbnails refresh cleanly without memory spike.<br>**Pass:** No tiled screenshot UI, stable memory.<br>**Fail:** Overlay tiled or stale/leaking thumbnails. | **Evidence:** Activity Monitor memory screenshot.<br>**On Failure:** Record Space count and memory delta. | `[ ] Pass`<br>`[ ] Fail`<br>`[ ] N/A`<br>Notes: |
| **RMA-09**<br>Menu bar interactions | **Purpose:** Verify all StatusBar menu actions and live count.<br>**Prerequisites:** Accessibility ON; Iume running. | 1. Click menu bar icon (`rectangle.split.3x1`).<br>2. Test Kickstart, Stop & Restore, Layout Mode, Tabs, HUD Instrument, Cheatsheet (`⌃⌥/`), Mac Setup, Diagnostics, Settings (`⌘,`), Quit. | **Expected:** Every item triggers its action/window; checkmarks and Managed Windows count stay accurate; Quit exits cleanly.<br>**Pass:** All menu items responsive.<br>**Fail:** Dead menu item, wrong count, or hang. | **Evidence:** Screenshot of open menu + Settings window.<br>**On Failure:** Note which menu item failed. | `[ ] Pass`<br>`[ ] Fail`<br>`[ ] N/A`<br>Notes: |
| **RMA-10**<br>Multi-display behaviour | **Purpose:** Verify independent per-display strips, window migration, and hot-unplug.<br>**Prerequisites:** Accessibility ON; 2+ displays connected. | 1. Tile windows on both displays.<br>2. Press `⌃⌥N` (**Send to Next Display**).<br>3. Unplug/replug external display. | **Expected:** Independent strips per screen; `⌃⌥N` migrates window with proportional width; hot-unplug reflows without loss.<br>**Pass:** Clean migration and reflow.<br>**Fail:** Off-screen lost window or crash on unplug. | **Evidence:** Screenshots of both displays + diagnostics.<br>**On Failure:** Record display arrangement and scaling. | `[ ] Pass`<br>`[ ] Fail`<br>`[ ] N/A`<br>Notes: |
| **RMA-11**<br>Floating panel focus & positioning | **Purpose:** Verify non-activating overlays float without stealing typing focus.<br>**Prerequisites:** Accessibility ON; editor/terminal focused. | 1. Open Minimap HUD, Launch Control, `⌃⌥O`, `⌃⌥/`, and `⌃⌥B` while typing.<br>2. Switch Spaces. | **Expected:** Non-activating `NSPanel`s float within `visibleFrame` (`canJoinAllSpaces`), do not steal focus, and dismiss cleanly.<br>**Pass:** Zero unintended focus theft or clipping.<br>**Fail:** Typing interrupted or panel clipped off-screen. | **Evidence:** Screenshot of panels over editor.<br>**On Failure:** Note which panel stole focus or clipped. | `[ ] Pass`<br>`[ ] Fail`<br>`[ ] N/A`<br>Notes: |
| **RMA-12**<br>Folder hover & nested drag | **Purpose:** Verify Finder spring-loaded folder hover and HUD orb/tab drag.<br>**Prerequisites:** Accessibility ON; Finder with nested folders + Minimap HUD visible. | 1. Drag a Finder file over a folder until it springs open.<br>2. Drag a Minimap HUD orb to reorder columns.<br>3. Tear off a tab from a tab bar. | **Expected:** Finder spring-loading works unobstructed; HUD orb drag reorders columns; tab tear-off detaches cleanly.<br>**Pass:** Native Finder drag + HUD/tab drags work.<br>**Fail:** Finder drag interrupted or HUD reorder corrupts strip. | **Evidence:** Short screen recording.<br>**On Failure:** Note whether failure was in Finder or HUD. | `[ ] Pass`<br>`[ ] Fail`<br>`[ ] N/A`<br>Notes: |
| **RMA-13**<br>Six visual themes | **Purpose:** Verify HUD visual styles and macOS Light/Dark appearance updates. *(Baseline ships 10 `MinimapHUDStyle` styles rather than 6 themes.)*<br>**Prerequisites:** Accessibility ON; Settings → Appearance open. | 1. Cycle through shipped HUD Instrument styles.<br>2. Toggle macOS Light / Dark mode.<br>3. Relaunch Iume. | **Expected:** Glass chrome, contrast, and focus borders update live without clipping and persist across relaunch.<br>**Pass:** Clean rendering and persistence.<br>**Fail:** Visual clipping, unreadable contrast, or reset on relaunch. | **Evidence:** Screenshots in Light and Dark mode.<br>**On Failure:** Note style name and macOS appearance. | `[ ] Pass`<br>`[ ] Fail`<br>`[ ] N/A`<br>Notes: |
| **RMA-14**<br>Join Windows | **Purpose:** Verify same-app grouping, drag-to-group preview, tab/stack toggle, detach, and ungroup.<br>**Prerequisites:** Accessibility ON; 2+ Finder or Terminal windows open. | 1. Open Menu Bar → **Tabs → Group Same-App Windows** (or press `⌃⌥⌘T` to group all same-app windows; note `⌃⌥T` toggles float).<br>2. Drag a window onto another column.<br>3. Toggle Tab vs Stack (`⌃⌥⇧T`), detach (`⌃⌥⌘D`), and ungroup (`⌃⌥⇧U`). | **Expected:** `GroupingPreviewOverlayController` appears on drag; tabs/stacks switch cleanly; detach/ungroup restore independent columns.<br>**Pass:** All transitions preserve windows and state.<br>**Fail:** Lost window, missing preview, or broken tab switch. | **Evidence:** Screenshots of tabbed + stacked column.<br>**On Failure:** Record app name and transition step. | `[ ] Pass`<br>`[ ] Fail`<br>`[ ] N/A`<br>Notes: |
| **RMA-15**<br>Undo and file recovery | **Purpose:** Verify Stop & Restore, layout/settings persistence across relaunch, and any Frame Undo / File Recovery. *(Per-window Frame Undo & File Recovery are not in baseline.)*<br>**Prerequisites:** Accessibility ON; 3+ tiled windows. | 1. Run **Stop & Restore** (`⌥⇧S`).<br>2. Re-tile, force-quit Iume, and relaunch.<br>3. Check if `⌃⌥⌫` Frame Undo exists. | **Expected:** `⌥⇧S` restores pre-tiling frames; relaunch restores columns/widths/settings atomically.<br>**Pass:** Restore + relaunch persistence succeed (`N/A` for unimplemented Frame Undo/File Recovery).<br>**Fail:** Windows not restored or layout lost on relaunch. | **Evidence:** Pre/post relaunch diagnostics dump.<br>**On Failure:** Attach `~/Library/Application Support/Iume/` state summary. | `[ ] Pass`<br>`[ ] Fail`<br>`[ ] N/A`<br>Notes: |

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

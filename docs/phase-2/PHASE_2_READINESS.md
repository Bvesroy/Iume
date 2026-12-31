# Phase 2 (MorphGlass) — Readiness & Strict Gate Status

**Status:** **HOLD / NO-GO** for Phase 2 MorphGlass production feature implementation pending PR `#3` merge to `main` and owner real-Mac desktop acceptance sign-off.

This document records the release-gate posture, downloadable artifact verification instructions for the owner's Mac (which does not have full Xcode installed), known signing/headless-CI caveats, and the strict Go/No-Go rule before any Phase 2 production work begins under `Sources/IumeCore/Morph/*`.

---

## 1. Gate Status Checklist

| Gate | Status | Evidence / Reference |
| :--- | :--- | :--- |
| **Baseline validation passes** | **PASS** | GitHub Actions run `53022397594` — 321 Swift tests (`swift test` / `IumeCoreTests`) + 36 Rust tests (`cargo test --release --manifest-path crates/iume_engine/Cargo.toml`) + unified audit suites (`./scripts/audit/run-all-tests.sh`) + scroll-lock physics invariants (`python3 tools/scroll_lock.py verify -v`) |
| **Infrastructure reviewed & integrated** | **PASS** | PR `#3` (CI toolchain/Xcode selection, Rust & Swift build/test pipelines, deterministic audit gates, packaging scripts, and acceptance documentation) |
| **Branch protection active on `main`** | **PASS** | Required status check on `main`: **`Build & Test on macOS`** (`.github/workflows/ci.yml`) |
| **Packaging & downloadable `Iume.app.zip` produced** | **PASS** | CI release artifact **`iume-release-50ad606`** containing `Iume.app.zip`, `build-metadata.json`, `test-report.txt`, and `SHA256SUMS.txt` (SHA-256 verified) |
| **Real-Mac desktop acceptance** | **PENDING OWNER EXECUTION** | Owner execution of [`../../REAL_MAC_ACCEPTANCE_TESTS.md`](../../REAL_MAC_ACCEPTANCE_TESTS.md) against `iume-release-50ad606` on physical macOS hardware (macOS 14.0+) |

---

## 2. Owner Instructions — Real-Mac Verification (No Full Xcode Required)

The owner's Mac does **not** need full Xcode installed to run and verify the CI-built `Iume.app` binary. Use the pre-built release artifact from CI run `53022397594` (`iume-release-50ad606`) and follow the steps below in Terminal.

### 2.1 Download `iume-release-50ad606`
Download the artifact into a clean, isolated directory using GitHub CLI (`gh`), or download `iume-release-50ad606.zip` from GitHub Actions run `53022397594` in a browser and unzip it into the same directory:

```bash
mkdir -p ./artifacts/iume-release-50ad606
gh run download 53022397594 -n iume-release-50ad606 -D ./artifacts/iume-release-50ad606
cd ./artifacts/iume-release-50ad606
```

### 2.2 Verify `SHA256SUMS.txt` and Provenance
Verify the manifest before extracting `Iume.app`:

```bash
shasum -a 256 -c SHA256SUMS.txt
```

Confirm `Iume.app.zip: OK`, `build-metadata.json: OK`, and `test-report.txt: OK` (if listed in `SHA256SUMS.txt`). **Stop immediately if any entry reports `FAILED`.**

Inspect `build-metadata.json` to confirm commit provenance (`commit_sha`, `config: "release"`, `signing_mode: "ad-hoc-ci"`, `notarized: false`):

```bash
cat build-metadata.json
```

### 2.3 Extract `Iume.app` and Install to `/Applications`
Use `ditto` to preserve macOS bundle structure, symlinks, and executable permissions, and install directly into `/Applications/Iume.app` (required to avoid macOS `AppTranslocation` and satisfy `PermissionManager.isInstalledInApplications`):

```bash
ditto -x -k Iume.app.zip ./extracted-app/
pkill -9 -x Iume 2>/dev/null || true
rm -rf /Applications/Iume.app
ditto ./extracted-app/Iume.app /Applications/Iume.app
```

### 2.4 Clear Quarantine & Verify Signature
Because CI artifacts are ad-hoc signed and unnotarized (`notarized: false`), clear the Gatekeeper quarantine extended attribute and verify the bundle signature before launching:

```bash
xattr -cr /Applications/Iume.app
codesign --verify --deep --strict --verbose=2 /Applications/Iume.app
```

### 2.5 Grant Accessibility & Screen Recording Permissions
1. Launch `/Applications/Iume.app` (via Finder or `open /Applications/Iume.app`).
2. **Accessibility (`NSAccessibilityUsageDescription`):**
   - When macOS prompts (`"Iume" would like to control this computer using accessibility features`), open **System Settings -> Privacy & Security -> Accessibility**, enable **Iume**, and authenticate.
   - If an older build of Iume already appears in Accessibility and window tiling does not activate, remove the stale entry with **−** (or run `tccutil reset Accessibility com.iume.Iume`) and re-enable **Iume**.
3. **Screen Recording (`NSScreenCaptureUsageDescription`):**
   - Open **System Settings -> Privacy & Security -> Screen & System Audio Recording** (or trigger Panoramic Strip Overview via `⌃⌥O` to surface the prompt), toggle **Iume** **ON**, and relaunch Iume if prompted by macOS.

### 2.6 Execute Real-Mac Acceptance Checklist
Run all 15 interactive checks and record the **Acceptance-Test Run Record** using [`../../REAL_MAC_ACCEPTANCE_TESTS.md`](../../REAL_MAC_ACCEPTANCE_TESTS.md):

- Verify window discovery, live previews, Dock integration, multi-display topology, non-activating `NSPanel` HUDs, tab grouping/stacking, and permission revocation/recovery.
- Note that `REAL_MAC_ACCEPTANCE_TESTS.md` documents baseline-versus-MorphGlass codebase alignment for items not yet implemented in `Sources/`.
- Attach any screenshots, console output, or `StatusBar -> Dump Window Diagnostics...` dumps if any check fails.

---

## 3. Outstanding Risks & Caveats

1. **`ad-hoc-ci` Signing & TCC Permission Re-Prompting:**
   - CI builds without a Developer ID certificate are signed with `signing_mode: "ad-hoc-ci"` (`codesign --sign -`). Each rebuild produces a new `cdhash`, which causes macOS TCC to treat the new build as an untrusted/different binary and re-prompt for **Accessibility** and **Screen Recording** across rebuilds.
   - **Mitigation:** For local iterative testing across rebuilds (or distribution), sign `/Applications/Iume.app` with a persistent **`Developer ID Application`** certificate or a local self-signed **`Iume Local Signer`** code-signing certificate (see `scripts/package.sh`).
2. **`notarized: false` (Gatekeeper):**
   - CI release artifacts are not notarized with Apple (`notarized: false`). End users downloading directly from a browser will hit Gatekeeper unless quarantined attributes are cleared (`xattr -cr /Applications/Iume.app`) or builds are signed with `Developer ID Application` and notarized in a future release workflow.
3. **Headless CI Blind Spots:**
   - Cloud CI runners (`macos-15`, run `53022397594`) compile, run unit/parity tests, and execute a 2-second `dyld` launch smoke check, but **cannot verify** live WindowServer (`CGWindowListCopyWindowInfo` / SkyLight) interactions, real third-party `AXUIElement` mutations, TCC permission transitions, `ScreenCaptureKit` / `CGWindowListCreateImage` capture, `NSPanel` focus/z-order, physical multi-display topology, or hardware trackpad/keyboard input.

---

## 4. Strict Go / No-Go Rule for Phase 2

> **GO / NO-GO GATE:**
>
> **Do NOT begin Phase 2 (MorphGlass) production feature implementation** (including any production code under `Sources/IumeCore/Morph/*` or modifications to `Sources/` / `crates/iume_engine/` for MorphGlass capabilities) until **both** of the following conditions are met:
>
> 1. **PR `#3` is merged into `main`** with required check `Build & Test on macOS` passing and branch protection verified.
> 2. **The owner has completed real-Mac smoke and interactive acceptance verification** against `iume-release-50ad606` per [`../../REAL_MAC_ACCEPTANCE_TESTS.md`](../../REAL_MAC_ACCEPTANCE_TESTS.md) and signed off on the Acceptance-Test Run Record with no blocking baseline regressions.

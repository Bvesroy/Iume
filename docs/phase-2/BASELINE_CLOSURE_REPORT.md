# Phase 2 Baseline Closure Report

**Status:** Remote Full-Xcode Verification & Automated Package Verification **PASSED** (Real-Mac Desktop Acceptance **PENDING** owner execution)  
**Integration Branch:** `ci/phase2-integration` (PR #3)  
**Verified CI Run:** `53022397594` (PR merge commit `50ad606103bb1720b7c19e8ded261a19b91e8428`)  

---

## 1. Executive Summary

Phase 2 baseline validation and CI pipeline integration are complete across the remote macOS full-Xcode pipeline. Starting from Agent 1's baseline branch `ci/phase2-baseline-validation` and Agent 2's hardened CI and remote packaging pipeline, `ci/phase2-integration` (PR #3) unified both tracks, fixed Swift 6 concurrency isolation in `SettingsMemoryTests.swift`, and resolved all remaining `IumeCoreTests` failures so that every automated build, test, invariant, audit, and packaging gate passed on CI run `53022397594`.

Physical desktop behavior on a real Mac—WindowServer integration, Accessibility (`AXUIElement`) window control, TCC permission prompts, multi-display topology, and hardware input—remains unverified by headless CI and requires manual owner sign-off via [`REAL_MAC_ACCEPTANCE_TESTS.md`](../../REAL_MAC_ACCEPTANCE_TESTS.md).

---

## 2. Branch & Commit Lineage

### 2.1 Agent 1 Baseline Track (`ci/phase2-baseline-validation`, PR #1)
- **Head Commit:** `80e2f3572c5b368328515a3384b5dbba00386d70`
- **CI Runs Observed:** `53017104329` and `53018853171`
- **Outcome:**
  - Swift Debug & Release builds: **PASS**
  - `swift test`: **FAIL** — failed on `SettingsMemoryTests` due to Swift 6 concurrency isolation issues.

### 2.2 Integration Track (`ci/phase2-integration`, PR #3)
- Rebased/cherry-picked Agent 2's CI hardening and remote packaging commit `3b15e91` onto `80e2f35` (`80e2f3572c5b368328515a3384b5dbba00386d70`).
- **Commit `de54653`:** Fixed Swift 6 isolation in `Tests/IumeCoreTests/SettingsMemoryTests.swift` using `await MainActor.run` inside `setUp() async throws` and `tearDown() async throws`, and updated CI/packaging to include bundle smoke testing and `Iume.app.zip`.
- **Commit `7a8218e`:** Resolved remaining `IumeCoreTests` failures across `LayoutEngineTests`, `LoopLayoutTests`, `WindowTabGroupingTests`, `WorkspaceAndStateTests`, and `SlidingPhysicsTests` to align with current `LayoutEngine` / `ScrollController` contracts.
- **Commit `12ecdb5`:** Used explicit `CGFloat` literal `-980.0` in `Tests/IumeCoreTests/WindowTabGroupingTests.swift`, completing resolution of all 9 remaining `IumeCoreTests` failures.

---

## 3. Verification Boundaries

To avoid conflating headless CI checks with live macOS desktop validation, Phase 2 closure separates verification into three distinct layers:

| Layer | Scope & Evidence | Current Status |
| :--- | :--- | :--- |
| **1. Remote Full-Xcode Verification** | Full Xcode 26.3 / Swift 6.2.4 compilation (Debug & Release), Rust `iume_engine` build & tests, SwiftPM `swift test`, scroll-lock physics invariants, and deterministic audit suite on `macos-15`. | **PASSED** (`53022397594`) |
| **2. Automated Package Verification** | `.app` bundle assembly (`scripts/package-ci.sh`), `otool -L` dylib linkage check, `codesign --verify --deep --strict`, `plutil -lint`, Mach-O check, headless launch smoke test (no `dyld` errors), SHA-256 manifest, provenance metadata, and GitHub artifact upload. | **PASSED** (`53022397594`) |
| **3. Real-Mac Desktop Acceptance** | Live WindowServer (`CGWindowListCopyWindowInfo` / SkyLight), real third-party `AXUIElement` mutations, TCC (`Accessibility` & `Screen Recording`) prompts, `NSPanel` focus/z-order, physical multi-display topology, and trackpad/mouse input on physical hardware. | **PENDING** (`REAL_MAC_ACCEPTANCE_TESTS.md`) |

---

## 4. Verified CI Environment & Gate Results (Run `53022397594`)

- **Trigger / Merge Commit:** `50ad606103bb1720b7c19e8ded261a19b91e8428` (PR #3)
- **Runner OS:** `macos-15` (`15.8.3`)
- **Toolchain:** `Xcode 26.3 Build version 17C529`
- **Swift Compiler:** `Apple Swift version 6.2.4`
- **macOS SDK:** `26.2`

| Gate | Command / Target | Result | Recorded Details |
| :--- | :--- | :--- | :--- |
| **Rust Engine Build & Tests** | `./scripts/build-rust.sh` & `cargo test --release --manifest-path crates/iume_engine/Cargo.toml` | **PASS** | Rust build & 36 unit tests passed |
| **Swift Package Builds** | `swift build --disable-sandbox -c debug` & `-c release` | **PASS** | Debug and Release builds passed |
| **SwiftPM Test Suite** | `swift test --disable-sandbox` (`IumeCoreTests`) | **PASS** | 321 tests in 26 suites passed |
| **Scroll-Lock Invariants** | `python3 tools/scroll_lock.py verify -v` | **PASS** | Physics invariants verified |
| **Unified Audit Suite** | `./scripts/audit/run-all-tests.sh` | **PASS** | Layout: 95, Physics: 362, Window/AX: 44, Rust: 36 |
| **CI Packaging & Upload** | `scripts/package-ci.sh` + `actions/upload-artifact@v4` | **PASS** | Debug & Release bundles verified and uploaded |

---

## 5. Automated Package Verification & Artifacts

CI run `53022397594` packaged and uploaded both configurations with `signing_mode: ad-hoc-ci` and `notarized: false`:

- **Debug Artifact (`iume-debug-50ad606`):**
  - `Iume-debug.app.zip`
  - `build-metadata.json`
  - `test-report.txt`
  - `SHA256SUMS.txt`
- **Release Artifact (`iume-release-50ad606`):**
  - `Iume.app.zip`
  - `build-metadata.json`
  - `test-report.txt`
  - `SHA256SUMS.txt`

Automated verification performed by `scripts/package-ci.sh` confirmed:
- No dangling `.build` or `crates/iume_engine/target` dynamic library paths via `otool -L`.
- Strict deep ad-hoc code signature (`codesign --verify --deep --strict`) with `Resources/Iume.entitlements`.
- Valid `Info.plist` (`plutil -lint`), Mach-O executable (`file`), and clean headless launch smoke execution without `dyld` failures.

---

## 6. Next Step — Real-Mac Desktop Acceptance (Owner Action Required)

Remote CI cannot observe live macOS WindowServer behavior or interactive desktop UX. Before declaring Phase 2 production/desktop sign-off complete, the repository owner must:

1. Download `iume-release-50ad606` (or `iume-debug-50ad606`) from GitHub Actions run `53022397594`.
2. Verify `SHA256SUMS.txt` and `build-metadata.json` (`commit_sha`: `50ad606103bb1720b7c19e8ded261a19b91e8428`, `signing_mode`: `ad-hoc-ci`, `notarized`: `false`).
3. Install `Iume.app` to `/Applications/Iume.app`, clear quarantine attributes (`xattr -cr /Applications/Iume.app`), and grant **Accessibility** and **Screen Recording** permissions.
4. Execute and record the interactive checklist in [`REAL_MAC_ACCEPTANCE_TESTS.md`](../../REAL_MAC_ACCEPTANCE_TESTS.md) on a physical Mac (macOS 14.0+).

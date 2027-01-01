# Iume — PR #3 Final Independent Review

**PR:** [#3 (`ci/phase2-integration` → `main`)](https://github.com/Bvesroy/Iume/pull/3)  
**Reviewed Head:** `47701219e99a9f9ef4309728e3bb7e72fa83e95b`  
**Merge Action Taken:** None (PR remains `OPEN` for owner)

---

## 1. Scope & Subsystems Inspected

- **Production Swift (`Sources/`):** `PermissionManager.swift` (+16/-16) and `MinimapHUDView.swift` (+1/-0). Both are minimal Swift 6 strict-concurrency / `@MainActor` fixes from Agent 1 (`ef410aa`). No MorphGlass feature code was added; protected `LayoutEngine`, `BoxTilingEngine`, `MagneticWindowEngine`, `SpringState`, `ScrollController`, and `crates/iume_engine/` are untouched.
- **Tests (`Tests/IumeCoreTests/`):** 6 test files modified (`SettingsMemoryTests.swift`, `LayoutEngineTests.swift`, `LoopLayoutTests.swift`, `WindowTabGroupingTests.swift`, `WorkspaceAndStateTests.swift`, `SlidingPhysicsTests.swift`). Verified that **zero tests were deleted, skipped, or weakened**:
  - `SettingsMemoryTests` uses `await MainActor.run` in `setUp() async throws` / `tearDown() async throws`.
  - `LayoutEngineTests` (2 sites), `LoopLayoutTests`, and `WindowTabGroupingTests` align sliver-parking expectations with `offScreenPeekSliverWidth` (`0.0` default vs `12.0` explicit).
  - `WorkspaceAndStateTests` and `SlidingPhysicsTests` initialize `maxOffset` and save/restore `SettingsStore.shared` state cleanly via `defer`.
- **CI & Packaging (`.github/workflows/ci.yml`, `scripts/package-ci.sh`, `Resources/Info.plist`):** Fail-closed Xcode 16+ selection, `SwiftUIMacros` plugin check, Rust build + 36 tests, Swift Debug & Release builds, `swift test` (321 tests), `scroll_lock.py`, 413-check audit suite, `otool -L` verification, `codesign --verify --deep --strict`, `plutil -lint`, bounded launch smoke test, and distinguishable Debug/Release artifacts.
- **Security & Permissions:** `scripts/package-ci.sh` never logs signing identities or credentials and explicitly sets `notarized: false`. `Resources/Info.plist` adds `NSScreenCaptureUsageDescription` and `LSApplicationCategoryType` while preserving all existing keys.

---

## 2. Findings Classification

| Severity | Finding | Status |
| :---: | :--- | :--- |
| **BLOCKER** | None | — |
| **HIGH** | None | — |
| **MEDIUM** | `APP_PACKAGING_GUIDE.md` Step 2 & `REAL_MAC_ACCEPTANCE_TESTS.md` §2.3 shell snippets were newline-separated without `set -euo pipefail` / `&&`, and `APP_PACKAGING_GUIDE.md` removed `~/Iume.app.backup` before verifying the new backup. *(Capy findings `01MB6W0BTFBTAVRM0ZS6GCWPJ0`, `01MB71Y12QDXMQ1G96MCBREBGE`)* | **Resolved in Part 1.7** (atomic temp backup + `&&`-chained guards) |
| **MEDIUM** | `REAL_MAC_ACCEPTANCE_TESTS.md` `RMA-14` listed `⌃⌥T` for grouping, whereas `ShortcutBinding.swift:205` binds `⌃⌥T` to `.toggleFloatWindow` and `.tabSameAppWindows` has no default chord. *(Capy finding `01MB71Y12QDXMQ1G96MCBREBGE`)* | **Resolved in Part 1.7** (updated `RMA-14` to use **Tabs → Group Same-App Windows** or `⌃⌥⌘T`) |
| **MEDIUM** | `docs/phase-2/PHASE2_AUTHORIZATION_READINESS.md` referenced run `53022397594` with `iume-release-50ad606` (GitHub's synthetic `refs/pull/3/merge` SHA) without noting that PR runs use the merge commit SHA rather than the branch head `12ecdb5`. *(Capy finding `01MB71Y12QDXMQ1G96MCBREBGG`)* | **Resolved in Part 1.7** (clarified `refs/pull/3/merge` SHA provenance in `ARTIFACT_PROVENANCE_REPORT.md` and `PHASE2_AUTHORIZATION_READINESS.md`) |
| **LOW** | CI builds use `ad-hoc-ci` signing (`notarized: false`), so macOS TCC resets Accessibility trust across CI rebuilds unless locally re-signed with `Iume Local Signer` or `Developer ID Application`. | **Accepted / Documented** in `APP_PACKAGING_GUIDE.md` |
| **INFORMATIONAL** | `scripts/package.sh` (local persistent-signer script) remains unchanged for local Xcode-less or persistent-cert workflows alongside `scripts/package-ci.sh`. | **Informational** |

---

## 3. Verdict

**RECOMMEND APPROVAL & MERGE BY OWNER** (after Part 1.7 documentation-fix commit passes CI). Zero regressions, zero weakened tests, and full compatibility with existing Iume architecture.

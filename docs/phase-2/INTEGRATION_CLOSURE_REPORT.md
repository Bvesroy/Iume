# Iume Phase 2 — Integration Closure Report (Part 1.6)

**Date:** 2027-01-01  
**Branch:** `ci/phase2-integration` (PR [#3](https://github.com/Bvesroy/Iume/pull/3))  
**Base (`origin/main`):** `1f5e897ea6ad0b378cb09523b4445c1ac10663b9` (Merge PR #1)

---

## 1. Missing Part 1.5 Reports Audit

The following expected Part 1.5 report files were **not present** in the repository or `ci/phase2-integration` worktree at the start of Part 1.6:

- `PR3_INTEGRATION_AUDIT.md` — **Not found** (no findings invented; audit reconstructed directly from `git diff origin/main..HEAD`, PR #3 reviews, and GitHub Actions logs).
- `CI_FAILURE_ROOT_CAUSE.md` — **Not found** (root cause reconstructed directly from `gh run view 53015437374` and `53018853171` logs in `docs/phase-2/CI_RECOVERY_REPORT.md`).
- `PHASE2_AUTHORIZATION_READINESS.md` — **Not found** prior to Part 1.6; created in `docs/phase-2/PHASE2_AUTHORIZATION_READINESS.md`.
- `docs/phase-2/EXISTING_VS_NEW_ARCHITECTURE.md` — **Present** in `/Users/bves/Developer/Projects/projects/Iume/docs/phase-2/EXISTING_VS_NEW_ARCHITECTURE.md` (untracked in main working tree) and reviewed in `docs/phase-2/ARCHITECTURE_READINESS_REVIEW.md`.

---

## 2. Resolved Findings (PR #3 Integration & Validation)

| # | Finding | Affected File(s) & Subsystem | Classification | Resolution & Commit SHA | Reversibility |
| :---: | :--- | :--- | :--- | :--- | :--- |
| 1 | `PermissionManager` Swift 6 strict-concurrency / actor-isolation errors | `Sources/IumeCore/Permissions/PermissionManager.swift` (Permissions) | Genuine defect | Resolved on `ci/phase2-baseline-validation` (`ef410aa`) and carried into `ci/phase2-integration` (`80e2f35`) | Single-commit revert |
| 2 | `MinimapHUDView` Swift 6 `@MainActor` isolation error | `Sources/IumeCore/UI/MinimapHUDView.swift` (UI / HUD) | Genuine defect | Resolved on `ci/phase2-baseline-validation` (`ef410aa`) and carried into `ci/phase2-integration` (`80e2f35`) | Single-commit revert |
| 3 | `SettingsMemoryTests` async `setUp`/`tearDown` MainActor isolation error in `swift test` | `Tests/IumeCoreTests/SettingsMemoryTests.swift` (Persistence Tests) | Genuine defect | Updated `setUp() async throws` / `tearDown() async throws` with `await MainActor.run` (`de54653`) | Single-commit revert |
| 4 | `LayoutEngineTests`, `LoopLayoutTests`, `WindowTabGroupingTests` sliver-parking & `CGFloat` literal mismatches | `Tests/IumeCoreTests/{LayoutEngineTests,LoopLayoutTests,WindowTabGroupingTests}.swift` (Layout Tests) | Genuine test-contract mismatch | Aligned sliver-parking tests with `offScreenPeekSliverWidth: 12.0` vs default `0.0` (`7a8218e`, `12ecdb5`) | Single-commit revert |
| 5 | `WorkspaceAndStateTests` & `SlidingPhysicsTests` missing `maxOffset` / `SettingsStore.shared` isolation | `Tests/IumeCoreTests/{WorkspaceAndStateTests,SlidingPhysicsTests}.swift` (Scroll/State Tests) | Genuine test-isolation defect | Added `setOffset(..., maxOffset: ...)` and saved/restored `SettingsStore.shared` flags (`7a8218e`) | Single-commit revert |
| 6 | Release archive naming (`Iume.app.zip`) and headless CI bundle smoke test missing | `scripts/package-ci.sh`, `.github/workflows/ci.yml` (CI / Packaging) | Genuine infra gap | Added `Iume.app.zip` / `Iume-debug.app.zip` naming and bounded `dyld` launch smoke test (`de54653`) | Single-commit revert |
| 7 | Missing `NSScreenCaptureUsageDescription` & `LSApplicationCategoryType` | `Resources/Info.plist` (App Bundle) | Genuine packaging gap | Added both keys (`3b15e91` / `bbbef4f`) | Single-commit revert |
| 8 | Capy review finding: installation docs referenced `Iume-release-macOS.zip` and deleted `/Applications/Iume.app` before verifying extraction | `APP_PACKAGING_GUIDE.md`, `BUILD_ARTIFACTS_GUIDE.md`, `CI_PIPELINE_ARCHITECTURE.md`, `REAL_MAC_ACCEPTANCE_TESTS.md` | Documentation defect | Aligned all archive names to `Iume.app.zip` / `Iume-debug.app.zip` and guarded extraction (`0707457`); added Rollback Procedure to `APP_PACKAGING_GUIDE.md` | Single-commit revert |

---

## 3. Unresolved Findings & Owners

| # | Item | Status | Owner | Blocking Phase 2? |
| :---: | :--- | :--- | :--- | :--- |
| 1 | PR #3 (`ci/phase2-integration`) is still `OPEN` (`MERGEABLE` / `CLEAN`) | Open | **Owner** (review & merge PR #3) | **Yes** (Gate Condition 1) |
| 2 | `origin/main` (`1f5e897`) has failed CI run `53015437374` | Blocked on PR #3 merge | **Owner** + GitHub Actions | **Yes** (Gate Condition 2) |
| 3 | Real-Mac acceptance suite (`REAL_MAC_ACCEPTANCE_TESTS.md`) not yet executed on physical hardware | Not started | **Owner** | **Yes** (Gate Conditions 3–6) |
| 4 | CI builds use `ad-hoc-ci` signing (`notarized: false`), which changes `cdhash` per build and causes macOS TCC to re-prompt for Accessibility across rebuilds | Known caveat | **Owner** (local `Iume Local Signer` or `Developer ID Application` cert for persistent TCC) | No (documented in `APP_PACKAGING_GUIDE.md`) |

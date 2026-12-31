# Phase 2 CI Recovery Report (Part 1.6 Workstream B)

**Branch:** `ci/phase2-integration` (PR #3)  
**Verified Green CI Runs:** `53022397594` (`12ecdb5`), `53025121333` (`e76d1ca`), `53031446768` (`0707457`)  
**Status:** **RECOVERED & PASSING** (Zero tests disabled or weakened)

---

## 1. Executive Summary

Following the baseline validation work on `ci/phase2-baseline-validation` and the initial merge onto `main`, GitHub Actions CI experienced failures across `origin/main` and early validation runs due to an aborted/empty runner job on `main`, Swift 6 concurrency isolation errors in application and test code, and test expectation mismatches against updated `LayoutEngine` / `ScrollController` contracts. All failures were systematically diagnosed and resolved on `ci/phase2-integration` (PR #3), culminating in three consecutive fully green full-Xcode macOS CI runs (`53022397594`, `53025121333`, and `53031446768`) without disabling or weakening a single test.

---

## 2. Failure Analysis on `main`

- **Run ID:** `53015437374`
- **Ref / Commit:** `origin/main` at `1f5e897ea6ad0b378cb09523b4445c1ac10663b9` (Merge PR #1 `8340120`)
- **Workflow / Job:** Workflow `CI`, job `Build & Test on macOS` (`164155336687`)
- **Observed Outcome:** Run conclusion `failure` with job conclusion `cancelled` / `failure` and `steps: []` (no steps executed before termination).
- **Source Gap:** In addition to the cancelled/empty job execution, commit `8340120` lacked Agent 1's subsequent Swift 6 concurrency fixes (`ef410aa`, `80e2f35`) as well as the `SettingsMemoryTests` and `IumeCoreTests` fixes later implemented on `ci/phase2-integration`.

---

## 3. Baseline Validation Progression (`ci/phase2-baseline-validation`)

| CI Run ID | Outcome | Root Cause & Failing Files |
| :--- | :--- | :--- |
| **`53015294940`** | **FAIL** | Swift 6 concurrency compilation errors in `PermissionManager.swift` and `MinimapHUDView.swift` (later addressed in `ef410aa`). |
| **`53018853171`** | **FAIL** | Swift 6 concurrency isolation failure in `Tests/IumeCoreTests/SettingsMemoryTests.swift` (despite Debug/Release application build fixes in `ef410aa` and `80e2f35`). |

---

## 4. Integration Recovery Progression (`ci/phase2-integration`, PR #3)

Starting from the hardened CI pipeline (`bbbef4f`) rebased onto `80e2f35`, PR #3 resolved every remaining isolation, contract, and test failure across three recovery iterations:

| CI Run ID | Commit | Outcome | Progression Details |
| :--- | :--- | :--- | :--- |
| **`53020080491`** | `de54653` | **FAIL** | Fixed Swift 6 actor isolation in `SettingsMemoryTests.swift` via `await MainActor.run` inside `setUp() async throws` and `tearDown() async throws`—`SettingsMemoryTests` **passed**; 9 `IumeCoreTests` failed against current `LayoutEngine` / `ScrollController` / `SettingsStore` contracts. |
| **`53021286283`** | `7a8218e` | **FAIL** | Aligned `LayoutEngineTests.swift`, `LoopLayoutTests.swift`, `SlidingPhysicsTests.swift`, `WindowTabGroupingTests.swift`, and `WorkspaceAndStateTests.swift` with current contracts—**320/321** Swift tests passed; 1 failure remained at `WindowTabGroupingTests.swift:509` due to `CGFloat` literal `-980.0` vs `-980`. |
| **`53022397594`** | `12ecdb5` | **ALL PASSED** | Fixed `WindowTabGroupingTests.swift:509` to use explicit `CGFloat` literal `-980.0`; full pipeline green. |
| **`53025121333`** | `e76d1ca` | **ALL PASSED** | Added Phase 2 closure, source audit, CI validation design, and readiness reports; full pipeline green. |
| **`53031446768`** | `0707457` | **ALL PASSED** | Aligned archive filenames (`Iume.app.zip`) and guarded `/Applications` replacement; full pipeline green. |

---

## 5. Verified Passing Baseline (`53022397594`, `53025121333`, `53031446768`)

All three consecutive green CI runs verified the exact environment and gate counts below:

- **Runner OS:** `macos-15` (`15.8.3`)
- **Xcode:** `Xcode 26.3 Build version 17C529`
- **Swift:** `6.2.4`
- **macOS SDK:** `26.2`
- **Verified Gates:**
  - **Rust Engine (`crates/iume_engine`):** Build + **36** Rust tests passed
  - **SwiftPM (`IumeCoreTests`):** **321** Swift tests passed
  - **Scroll-Lock Invariants (`tools/scroll_lock.py`):** Passed
  - **Unified Audit Suite (`./scripts/audit/run-all-tests.sh`):** **413** audit checks passed
  - **Packaging (`scripts/package-ci.sh`):** Debug and Release `.app` packaging, verification, and artifact uploads passed

---

## 6. Test Integrity Confirmation

Inspection of the full test diff from baseline `8340120` to `0707457` (`Tests/`) confirms **zero tests were disabled, skipped, deleted, or weakened**:

- `Tests/IumeCoreTests/SettingsMemoryTests.swift` (`de54653`): Wrapped `IsolatedSettingsFixture` setup/teardown in `await MainActor.run` to satisfy Swift 6 actor isolation while executing the exact same memory/retention assertions.
- `Tests/IumeCoreTests/LayoutEngineTests.swift`, `LoopLayoutTests.swift`, `SlidingPhysicsTests.swift`, and `WorkspaceAndStateTests.swift` (`7a8218e`): Restored explicit test preconditions (such as `offScreenPeekSliverWidth: 12.0` for sliver-parking tests, explicit `SettingsStore` flags with `defer` restoration, and `scrollController.setOffset(...)` initialization) rather than relaxing assertions.
- `Tests/IumeCoreTests/WindowTabGroupingTests.swift` (`7a8218e`, `12ecdb5`): Updated expected geometry to `-980.0` (`CGFloat` literal) at line 509 to match the current parking geometry contract (`viewportOffset: 1000`, `visibleFrame.minX: 20`, resulting in `minX == -980.0`).

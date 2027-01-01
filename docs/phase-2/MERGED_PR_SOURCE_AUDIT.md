# Merged PR Source Audit (`ci/phase2-integration` / PR #3)

**Integration Branch:** `ci/phase2-integration` (`HEAD`: `12ecdb58c81aa4cd76b18de3e678698557bea2a3`)  
**Pull Request:** PR `#3` (`ci/phase2-integration` -> `main`, verified on CI run `53022397594`)  
**Base Topology:** Remote `main` (`1f5e897ea6ad0b378cb09523b4445c1ac10663b9`) merged PR `#1` (`83401203f77372adf384c19e60a4f585878cbe34`) onto `58c4cf0b0a5ab9d865cb18c0a3b7b9b66d14dcd7`; PR `#3` introduces 6 commits (`ef410aa`..`12ecdb5`) touching 16 files on top of the `8340120` baseline.

---

## 1. Provenance from Agent 1 (`ci/phase2-baseline-validation` -> `80e2f3572c5b368328515a3384b5dbba00386d70`, PR #1)

Agent 1's baseline validation track established full-Xcode CI validation and fixed Swift 6 strict-concurrency build errors before handing off at `80e2f3572c5b368328515a3384b5dbba00386d70`:

| Commit SHA | Scope & Provenance | Files & Specific Changes |
| :--- | :--- | :--- |
| `83401203f77372adf384c19e60a4f585878cbe34` | Baseline snapshot & PR `#1` head (merged into remote `main` via `1f5e897ea6ad0b378cb09523b4445c1ac10663b9`) | Added [`.github/workflows/phase2-baseline-validation.yml`](../../.github/workflows/phase2-baseline-validation.yml) (`Full Xcode Baseline Validation` workflow on `macos-15` selecting Xcode 16+, building Rust & Swift Debug/Release, running `swift test`, `tools/scroll_lock.py verify -v`, and `scripts/audit/run-all-tests.sh`), alongside the Phase 1/baseline repository snapshot (and removing the previously tracked `scripts/audit/.build/window_sampler` binary). |
| `ef410aa1d77b41a78e60753c999f3d103f721cf6` | Swift 6 strict-concurrency & actor-isolation fixes | **`Sources/IumeCore/Permissions/PermissionManager.swift`** (`repairStaleTCCEntry()`): replaced `Task.detached { [weak self] in ... await MainActor.run { ... } }` with `Task { @MainActor [weak self] in await Task.detached(priority: .userInitiated) { ... }.value ... }` so `self` (`resetPromptHistory()`, `hasPromptedThisSession`, `requestPermissionExplicitly()`) is accessed strictly on `@MainActor`.<br>**`Sources/IumeCore/UI/MinimapHUDView.swift`** (`hudColumnActionBar(state:hoveredIndex:controller:)`): added `@MainActor` annotation for Swift 6 actor-isolation compliance. |
| `80e2f3572c5b368328515a3384b5dbba00386d70` | Interim `SettingsMemoryTests` Swift 6 fix (branch handoff commit) | **`Tests/IumeCoreTests/SettingsMemoryTests.swift`**: changed `setUp()` and `tearDown()` from `async throws` to synchronous overrides in the `@MainActor`-isolated `XCTestCase` subclass. *(Superseded in PR `#3` by commit `de54653`; `origin/ci/phase2-baseline-validation` later explored `960cee3` and `e9d4f4a` separately, which were not pulled into `ci/phase2-integration`.)* |

---

## 2. Provenance from Agent 2 (`ci/cloud-xcode-infra` -> `3b15e91`, PR #2)

Agent 2's cloud Xcode CI, packaging, and documentation commit `3b15e9147256a29cb59e62d65a4da394f9bed46e` (PR `#2`) was replayed cleanly onto `80e2f35` as **`bbbef4f514e0a79c5651a0ff2e0e7f2badbc9066`** (`git diff 3b15e91..bbbef4f` is empty / patch-equivalent):

| File | Provenance & Purpose |
| :--- | :--- |
| [`.github/workflows/ci.yml`](../../.github/workflows/ci.yml) | Hardened full-Xcode CI pipeline (`Build & Test on macOS` on `macos-15`): Xcode selection, Rust universal (`aarch64`/`x86_64`) build & `cargo test`, Swift Debug/Release builds & `swift test`, scroll-lock verification, unified audit suite, `scripts/package-ci.sh` execution, and GitHub artifact uploads. |
| [`scripts/package-ci.sh`](../../scripts/package-ci.sh) | Remote CI `.app` packaging script: builds/assembles `Iume.app`, embeds Rust/dynamic libraries, verifies linkage via `otool -L` and code signature via `codesign --verify --deep --strict`, generates `build-metadata.json` and `SHA256SUMS.txt`, and creates release/debug zip archives. |
| [`Resources/Info.plist`](../../Resources/Info.plist) | Added `NSScreenCaptureUsageDescription` (`"Iume uses Screen Recording to capture live window previews and thumbnails."`) and `LSApplicationCategoryType` (`public.app-category.utilities`). |
| [`CLOUD_DEVELOPMENT_GUIDE.md`](../../CLOUD_DEVELOPMENT_GUIDE.md) | Root infrastructure guide for cloud-only macOS CI development without local full Xcode. |
| [`CI_PIPELINE_ARCHITECTURE.md`](../../CI_PIPELINE_ARCHITECTURE.md) | Root infrastructure guide documenting CI stages, toolchain selection, and verification gates. |
| [`APP_PACKAGING_GUIDE.md`](../../APP_PACKAGING_GUIDE.md) | Root infrastructure guide covering `.app` assembly, signing modes, and distribution bundles. |
| [`BUILD_ARTIFACTS_GUIDE.md`](../../BUILD_ARTIFACTS_GUIDE.md) | Root infrastructure guide covering downloadable artifacts, `SHA256SUMS.txt`, and `build-metadata.json`. |
| [`REAL_MAC_ACCEPTANCE_TESTS.md`](../../REAL_MAC_ACCEPTANCE_TESTS.md) | Root manual acceptance checklist for verifying WindowServer, AX, TCC, and hardware behavior on a real Mac. |

---

## 3. Integration & Verification Fixes (`ci/phase2-integration` -> `de54653`, `7a8218e`, `12ecdb5`, PR #3)

Three integration commits resolved remaining Swift 6 isolation errors, aligned unit tests with current engine contracts, and added release zip naming + bundle smoke verification:

### 3.1 `de546532f830e2f612c1a622eee341879be7d7ef` — Isolation Fix, `Iume.app.zip` Naming & Smoke Test
- **`Tests/IumeCoreTests/SettingsMemoryTests.swift`**: Restored `override func setUp() async throws` and `override func tearDown() async throws` and wrapped `IsolatedSettingsFixture()` setup and `fixture?.cleanup()` teardown inside `await MainActor.run { ... }` for Swift 6 strict concurrency.
- **`scripts/package-ci.sh` & `.github/workflows/ci.yml`**:
  - Standardized release archive naming to `Iume.app.zip` (and `Iume-debug.app.zip` for debug) across `scripts/package-ci.sh`, required-file assertions, and `actions/upload-artifact@v4`.
  - Added bundle structure & bounded launch smoke verification in `scripts/package-ci.sh`: `plutil -lint "$CONTENTS_DIR/Info.plist"`, `file "$MACOS_DIR/Iume" | grep -q "Mach-O"`, background execution bounded by `sleep 2` + `kill` if alive, and failure on any `dyld` error in the smoke log.

### 3.2 `7a8218e1fda12b51586569b2db3eee42d96717c6` — Test Contract Alignment
- **`Tests/IumeCoreTests/LayoutEngineTests.swift`** (`testOffScreenEdgeParking`, `testSlidingWindowDoesNotDisappearMidwayAndReachesRightEnd`): Instantiated explicit `LayoutEngine(..., offScreenPeekSliverWidth: 12.0)` instances instead of relying on the default `0.0` peek sliver width.
- **`Tests/IumeCoreTests/LoopLayoutTests.swift`** (`seamHasExactlyOneGap`): Updated parked next-cycle right-edge expectation from `988` to continuous strip `1150` matching default `offScreenPeekSliverWidth = 0`.
- **`Tests/IumeCoreTests/WindowTabGroupingTests.swift`** (`testColumnScreenFrames`): Updated offscreen parked `minX` expectation to reflect default `offScreenPeekSliverWidth = 0.0` (`20 - 1000`, removing reliance on `engine.offScreenPeekSliverWidth` sliver offset).
- **`Tests/IumeCoreTests/WorkspaceAndStateTests.swift`**:
  - Initialized `scrollController.setOffset(0, maxOffset: 1200)` in `testHorizontalIntentDetection` and `testOptionModifierMode`, and `wsManager.scrollController.setOffset(412.0, maxOffset: 2000)` in `FreeformScrollingAndSettleStabilityTests`.
  - Isolated `SettingsStore.shared` (`freezeOnRelease`, `snapToColumn`, `freeformScroll`) with `defer` restoration in `testMomentumDecoupling`, `testVelocityContinuityAcrossSettle`, `testDirectManipulationZeroInputLag`, and `testInertialMomentumCoastingDecay`.
- **`Tests/IumeCoreTests/SlidingPhysicsTests.swift`** (`wheelInterruptsCoast`, `liftEventFlush`): Saved and restored `SettingsStore.shared.freezeOnRelease` and `SettingsStore.shared.inertialScrolling` alongside `trackpadNaturalScroll` via `defer`.

### 3.3 `12ecdb58c81aa4cd76b18de3e678698557bea2a3` — `CGFloat` Literal Fix
- **`Tests/IumeCoreTests/WindowTabGroupingTests.swift`** (`testColumnScreenFrames`): Replaced `20 - 1000` with explicit `CGFloat` literal `-980.0` so the `#expect(scrolled[col1.id]?.frame.minX == -980.0)` assertion type-checks cleanly.

---

## 4. Hygiene & History Integrity Check

| Check | Verification Method | Result |
| :--- | :--- | :--- |
| **No tracked build outputs, temp files, or secrets** | `git ls-files \| grep -E '(\.build/\|DerivedData/\|\.env\|\.p12\|\.mobileprovision\|\.DS_Store\|\.tmp)'` | **PASS** — zero matching files tracked in `HEAD` (`12ecdb5`); previously tracked `scripts/audit/.build/window_sampler` was removed in `8340120`. |
| **No credentials or private keys in diff** | Secret regex scan across `git diff 6b1ed60..HEAD` (excluding binary PNGs) | **PASS** — zero matches for tokens, AWS keys, private keys, or hardcoded passwords. |
| **Scope & working tree cleanliness** | `gh pr view 3 --json files` & `git status --short` | **PASS** — PR `#3` touches strictly the 16 expected CI, packaging, doc, concurrency-fix, and test-fix files (`ef410aa`..`12ecdb5`); working tree has no modified tracked files (only untracked `docs/phase-2/` closure reports). |
| **`main` history not rewritten** | `git merge-base --is-ancestor` & `gh api repos/Bvesroy/Iume/commits/1f5e897...` | **PASS** — `origin/main` (`58c4cf0`) -> local `main` (`6b1ed60`) -> `ci/phase2-integration` (`12ecdb5`) is strictly fast-forward/linear ancestry, and remote `main` (`1f5e897`) is a standard two-parent merge of `58c4cf0` and PR `#1` (`8340120`). |

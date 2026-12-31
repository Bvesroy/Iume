# Phase 2 Hardened CI Validation & GitHub Merge Protection Design

This document specifies the hardened, fail-closed GitHub Actions continuous integration pipeline and GitHub branch protection policy for **Iume** (`.macOS(.v14)` deployment floor, `swift-tools-version: 6.0`, hybrid Swift + Rust `crates/iume_engine`), bridging local Command Line Tools (CLT) development with full-Xcode macOS builds, deterministic verification gates, and signed `.app` artifact packaging.

---

## 1. Workflow Definition & Execution Model

**Workflow file:** [`.github/workflows/ci.yml`](../../.github/workflows/ci.yml)  
**Job:** `build-and-test` (`name: Build & Test on macOS`)  
**Runner:** `macos-15` (`timeout-minutes: 45`)

### Triggers & Permissions

| Setting | Configuration | Purpose |
| :--- | :--- | :--- |
| **`push`** | `branches: [ main ]` | Post-merge validation and artifact retention on `main` |
| **`pull_request`** | `branches: [ main ]` | Pre-merge gating for all PRs targeting `main` |
| **`workflow_dispatch`** | Enabled | Manual validation runs on demand |
| **`permissions`** | `contents: read` | Least-privilege repository token scope |
| **`concurrency`** | `group: ${{ github.workflow }}-${{ github.ref }}`<br>`cancel-in-progress: ${{ github.ref != 'refs/heads/main' }}` | Cancels superseded PR runs while preserving unbroken `main` verification |

### Shared Module Cache Environment

Both Swift and Clang invocations share an explicit module cache path configured at job scope:

- `SWIFT_MODULE_CACHE=/tmp/swift-module-cache`
- `CLANG_MODULE_CACHE_PATH=/tmp/swift-module-cache`

---

## 2. Fail-Closed Toolchain Selection, Macro Verification & Provenance

### Xcode 16+ Deterministic Selection

Full SwiftPM builds of `Iume` and `IumeCoreTests` depend on SwiftUI compiler macros (`SwiftUIMacros`) that ship inside full `Xcode.app` bundles and are absent from standalone macOS Command Line Tools. The `Select Xcode 16+ & Record Build Provenance` step enforces a fail-closed lookup:

1. Scans `/Applications/Xcode*.app` for valid `Contents/Developer` directories.
2. Parses `xcodebuild -version` and selects the highest version with major version `>= 16` via `sort -V`.
3. **Fails closed (`exit 1`)** if no Xcode 16+ installation is found (never falling back to `/Library/Developer/CommandLineTools`).
4. Activates the bundle with `sudo xcode-select -s "$DEV_DIR"` and exports `DEVELOPER_DIR`, `XCODE_VERSION`, `MACOSX_SDK_VERSION`, `COMMIT_SHA`, and `SHORT_SHA` into `$GITHUB_ENV`.

**Observed CI Runner Toolchain Baseline:**

- **Xcode:** `Xcode 26.3 Build version 17C529`
- **Swift:** `6.2.4`
- **macOS SDK:** `26.2`
- **Target Deployment Floor:** macOS `14.0` (`platforms: [.macOS(.v14)]` in [`Package.swift`](../../Package.swift), `MACOSX_DEPLOYMENT_TARGET=14.0` in [`scripts/build-rust.sh`](../../scripts/build-rust.sh))

### `SwiftUIMacros` Compiler Plugin Verification

Before any Swift build begins, `Verify SwiftUIMacros Plugin in Selected Xcode Toolchain` validates that:

1. `DEVELOPER_DIR` matches `*/Xcode*.app/Contents/Developer` and exists on disk.
2. At least one `*SwiftUIMacros*` plugin binary/bundle is present under `$DEVELOPER_DIR/Toolchains/*/usr/lib/swift/host/plugins`, `$DEVELOPER_DIR/Platforms/MacOSX.platform/Developer/usr/lib/swift/host/plugins`, or `$DEVELOPER_DIR/Platforms/MacOSX.platform/Developer/SDKs/*/usr/lib/swift/host/plugins` (with a bounded fallback scan under `Toolchains` and `Platforms/MacOSX.platform`).
3. Exits `1` immediately if the plugin is missing, surfacing macro toolchain issues before compilation.

### Provenance Recording

Toolchain setup logs exact execution provenance to CI output:

- Selected `Xcode*.app` path and `DEVELOPER_DIR`
- Full `COMMIT_SHA` (`git rev-parse HEAD`) and 7-character `SHORT_SHA`
- `sw_vers`, `uname -m`, `xcodebuild -version`, `xcode-select -p`, `swift --version`
- `xcrun --sdk macosx --show-sdk-version` and `xcrun --sdk macosx --show-sdk-path`

Additionally, `dtolnay/rust-toolchain@stable` installs `aarch64-apple-darwin` and `x86_64-apple-darwin` targets, and [`scripts/package-ci.sh`](../../scripts/package-ci.sh) writes machine-readable provenance into `build-metadata.json` (`commit_sha`, `branch`, `config`, `macos_version`, `xcode_version`, `swift_version`, `sdk_version`, `signing_mode`, `notarized`, `built_at_utc`).

---

## 3. Caching Strategy (`actions/cache@v4`)

CI uses two scoped `actions/cache@v4` caches keyed on toolchain/SDK versions and lockfiles/manifests so Xcode or SDK upgrades invalidate stale artifacts automatically:

| Cache | Cached Paths | Primary Key | Restore Key Prefix |
| :--- | :--- | :--- | :--- |
| **Cargo & Rust Target** | `~/.cargo/registry/index`<br>`~/.cargo/registry/cache`<br>`~/.cargo/git/db`<br>`crates/iume_engine/target` | `${{ runner.os }}-cargo-${{ env.XCODE_VERSION }}-${{ hashFiles('crates/iume_engine/Cargo.lock', 'crates/iume_engine/Cargo.toml', 'Package.swift') }}` | `${{ runner.os }}-cargo-${{ env.XCODE_VERSION }}-` |
| **SwiftPM & Clang Module Cache** | `.build`<br>`/tmp/swift-module-cache` | `${{ runner.os }}-swiftpm-${{ env.XCODE_VERSION }}-${{ env.MACOSX_SDK_VERSION }}-${{ hashFiles('Package.swift', 'Package.resolved', 'crates/iume_engine/Cargo.lock') }}` | `${{ runner.os }}-swiftpm-${{ env.XCODE_VERSION }}-${{ env.MACOSX_SDK_VERSION }}-` |

After cache restoration, `./scripts/build-rust.sh` and `swift build` still run in full so compiled outputs always match the checked-out commit.

---

## 4. Mandatory Fail-Closed Validation Gates

All workflow steps execute under `set -euo pipefail` with zero `continue-on-error` overrides. Every gate below must exit `0` for `Build & Test on macOS` to pass:

| Gate | Command / Script | Scope & Pass Criteria |
| :--- | :--- | :--- |
| **1. Rust Engine Build** | `./scripts/build-rust.sh` | Exports `MACOSX_DEPLOYMENT_TARGET=14.0`, builds `crates/iume_engine/Cargo.toml` in `--release`, and verifies `crates/iume_engine/target/release/libiume_engine.a` exists. |
| **2. Rust Engine Tests** | `cargo test --release --manifest-path crates/iume_engine/Cargo.toml` | Executes all **36** Rust unit tests (`ffi.rs`: 3, `layout.rs`: 13, `magnetic.rs`: 5, `spring.rs`: 12, `types.rs`: 3). |
| **3. Swift Debug Build** | `swift build --disable-sandbox -c debug -Xswiftc -module-cache-path -Xswiftc "$SWIFT_MODULE_CACHE" -Xcc -fmodules-cache-path="$SWIFT_MODULE_CACHE"` | Compiles all Swift targets (`CIumeEngine`, `IumeCore`, `Iume`, `IumeLiveTest`) in Debug configuration against `libiume_engine.a` and `SwiftUIMacros`. |
| **4. Swift Release Build** | `swift build --disable-sandbox -c release -Xswiftc -module-cache-path -Xswiftc "$SWIFT_MODULE_CACHE" -Xcc -fmodules-cache-path="$SWIFT_MODULE_CACHE"` | Compiles all Swift targets in Release configuration (`-O`). |
| **5. SwiftPM Test Suite** | `swift test --disable-sandbox -Xswiftc -module-cache-path -Xswiftc "$SWIFT_MODULE_CACHE" -Xcc -fmodules-cache-path="$SWIFT_MODULE_CACHE" 2>&1 \| tee -a dist/test-report.txt` | Executes the full `IumeCoreTests` suite (**321 tests**) and records output into `dist/test-report.txt`. |
| **6. Scroll Lock Verification** | `python3 tools/scroll_lock.py verify -v 2>&1 \| tee -a dist/test-report.txt` | Verifies SHA-256 checksums in `.scroll_lock.json` across all locked scrolling physics sections (`ScrollController.swift`, `CoreModels.swift`, `SettingsStore.swift`, `SettingsMemoryManager.swift`, `WorkspaceManager.swift`, `LaunchHUDController.swift`, `StatusBarController.swift`). |
| **7. Unified Audit Suite** | `./scripts/audit/run-all-tests.sh 2>&1 \| tee -a dist/test-report.txt` | Runs all **413** deterministic audit checks across 4 suites: Layout (`77`), Physics/Resampling (`261`), Window/AX (`39`), and Rust Engine (`36`). |
| **8. CI Packaging & Bundle Verification** | `./scripts/package-ci.sh --config debug --skip-build --output-dir dist/debug --test-report dist/test-report.txt`<br>`./scripts/package-ci.sh --config release --skip-build --output-dir dist/release --test-report dist/test-report.txt` | Assembles, signs, verifies, smoke-tests, checksums, and packages both Debug and Release `.app` bundles (details below). |

### Packaging Verification Inside `scripts/package-ci.sh`

For both `debug` and `release`, [`scripts/package-ci.sh`](../../scripts/package-ci.sh) enforces:

1. **Dynamic Linkage Verification (`otool -L`)**: Inspects `.build/<config>/Iume` and fails if any non-self dynamic library entry references `.build` or `crates/iume_engine/target` (guaranteeing static linkage of `libiume_engine.a`).
2. **Bundle Assembly & Signing**: Populates `Iume.app/Contents/{MacOS/Iume,Info.plist,PkgInfo,Resources/AppIcon.icns}`, runs `xattr -cr`, and signs with `--force --options runtime --entitlements Resources/Iume.entitlements` using `Developer ID Application` when available (`signing_mode: "developer-id"`) or CI ad-hoc runtime signing (`--sign -`, `signing_mode: "ad-hoc-ci"`, `notarized: false`).
3. **Code Signature Integrity**: Runs `codesign --verify --deep --strict "$APP_DIR"`.
4. **Bundle Metadata & Binary Checks**: Runs `plutil -lint "$CONTENTS_DIR/Info.plist"` and checks `file "$MACOS_DIR/Iume"` contains `Mach-O`.
5. **Bounded Launch Smoke Test**: Launches `"$MACOS_DIR/Iume"` in the background, waits up to `2s` (terminating cleanly if still alive, or allowing headless exit when no `WindowServer` is attached), and fails if any `^dyld(\[.*\])?:` dynamic linker error is emitted.
6. **Artifact Completeness & Upload**: Emits `Iume-debug.app.zip` (debug) / `Iume.app.zip` (release), `build-metadata.json`, `test-report.txt`, and `SHA256SUMS.txt` under `dist/<cfg>/`, verified by the workflow before uploading `iume-debug-<short_sha>` and `iume-release-<short_sha>` (`actions/upload-artifact@v4`, `retention-days: 14`, `if-no-files-found: error`).

---

## 5. GitHub Branch Protection Policy on `main`

To prevent unvalidated code, direct pushes, or history rewrites from bypassing the CI pipeline, GitHub Branch Protection on `main` enforces:

```json
{
  "required_status_checks": {
    "strict": true,
    "contexts": [
      "Build & Test on macOS"
    ]
  },
  "enforce_admins": true,
  "allow_force_pushes": false,
  "allow_deletions": false
}
```

- **`required_status_checks.strict = true`**: Pull requests must be up-to-date with `main` before merging so stale green checks cannot land incompatible changes.
- **`contexts = ["Build & Test on macOS"]`**: Requires the full-Xcode `Build & Test on macOS` job in `.github/workflows/ci.yml` to succeed.
- **`enforce_admins = true`**: Applies the status-check requirement uniformly to repository administrators as well as contributors.
- **`allow_force_pushes = false`** and **`allow_deletions = false`**: Protects commit provenance and prevents deletion or non-fast-forward rewriting of `main`.

---

## 6. Cross-References to Root Cloud-Dev & Release Guides

This Phase 2 CI validation design integrates with and reinforces the five root guides authored for cloud-assisted development, packaging, and real-hardware sign-off:

| Guide | Relationship to CI Validation Design |
| :--- | :--- |
| [`CLOUD_DEVELOPMENT_GUIDE.md`](../../CLOUD_DEVELOPMENT_GUIDE.md) | Defines the split between local CLT-only checks (Rust build/tests, `scroll_lock.py`, `run-all-tests.sh`) and remote `macos-15` full-Xcode SwiftPM + `SwiftUIMacros` compilation, plus the feature-branch PR workflow. |
| [`CI_PIPELINE_ARCHITECTURE.md`](../../CI_PIPELINE_ARCHITECTURE.md) | Details the stage-by-stage remote GitHub Actions architecture, fail-closed Xcode selection, `SwiftUIMacros` check, Cargo/SwiftPM caching rationale, and artifact packaging flow. |
| [`APP_PACKAGING_GUIDE.md`](../../APP_PACKAGING_GUIDE.md) | Documents `Iume.app` bundle anatomy, `Info.plist` & TCC privacy strings, `Resources/Iume.entitlements`, static `libiume_engine.a` linkage verification (`otool -L`), signing policies (`Iume Local Signer` vs. `ad-hoc-ci`), and non-notarized security rules. |
| [`BUILD_ARTIFACTS_GUIDE.md`](../../BUILD_ARTIFACTS_GUIDE.md) | Specifies how Debug (`iume-debug-<short_sha>`) and Release (`iume-release-<short_sha>`) CI artifacts are isolated, downloaded via GitHub UI or `gh run download`, and verified via `SHA256SUMS.txt`, `build-metadata.json`, and `test-report.txt`. |
| [`REAL_MAC_ACCEPTANCE_TESTS.md`](../../REAL_MAC_ACCEPTANCE_TESTS.md) | Establishes the mandatory boundary between headless Cloud CI checks and real-desktop macOS proof, defining pre-flight checksum/bundle verification and the interactive physical-Mac acceptance checklist. |

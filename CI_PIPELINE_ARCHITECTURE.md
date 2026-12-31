# Iume Remote GitHub Actions CI Pipeline Architecture

## Overview

This document defines the remote GitHub Actions CI architecture for **Iume**, a macOS 14+ (`Package.swift`: `swift-tools-version: 6.0`, `.macOS(.v14)`) Swift/AppKit/SwiftUI application backed by a native Rust static library (`crates/iume_engine`).

Because Iume's SwiftUI views use `@State` and other macros backed by the **`SwiftUIMacros`** compiler plugin—which ships only with full Xcode and is absent from standalone Command Line Tools (CLT)—full verification of `Iume`, `IumeCore`, `IumeLiveTest`, and `IumeCoreTests` cannot rely on CLT-only `swiftc` compilation harnesses alone. Remote CI runs on full-Xcode `macos-15` runners in a strict **fail-closed** pipeline where every build, macro-enabled test target, integrity check, and audit suite must pass before merge.

---

## 1. Triggers & PR Merge Gates

### Workflow Triggers

The primary CI workflow (`.github/workflows/ci.yml`) runs automatically on:

- **`pull_request`** targeting `main` (opened, synchronized, reopened, or marked ready for review)
- **`push`** to `main` (post-merge verification and artifact retention on the default branch)

Concurrency is configured per workflow and ref (`cancel-in-progress: true` for PR branches, never cancelling `main` pushes) so superseded PR commits do not waste macOS runner minutes while `main` retains an unbroken build/test record.

### Required Branch Protection & Merge Gates

Branch protection rules on `main` enforce the following non-bypassable gates:

1. **Required Status Check**: The full-Xcode CI job (`Build & Test on macOS`) is a mandatory status check on every PR targeting `main`.
2. **Up-to-Date Branch Requirement**: PRs must pass against the latest target state before merging.
3. **Hard Blocking Conditions**: Merging is blocked if any of the following fail or are skipped:
   - Rust `iume_engine` static library build (`./scripts/build-rust.sh`) or `cargo test --release`
   - Swift **Debug** build (`swift build --disable-sandbox -c debug ...`)
   - Swift **Release** build (`swift build --disable-sandbox -c release ...`)
   - Full SwiftPM test target (`swift test --disable-sandbox`)
   - Scroll Lock physics integrity verification (`python3 tools/scroll_lock.py verify -v`)
   - Unified audit suite (`./scripts/audit/run-all-tests.sh` — all 413 checks)
   - CI artifact packaging (`scripts/package-ci.sh` for Debug and Release)

No `continue-on-error: true`, conditional bypass labels, or `swiftc`-only fallbacks are permitted on mandatory gates.

---

## 2. Runner & Toolchain Selection

### Runner Image

- **Runner**: `macos-15` (Apple Silicon GitHub-hosted runner, macOS 15 Sequoia).
- **Deployment Target Alignment**: While the host runs macOS 15, both Swift (`Package.swift`: `.macOS(.v14)`) and Rust (`scripts/build-rust.sh` and `crates/iume_engine/.cargo/config.toml`: `MACOSX_DEPLOYMENT_TARGET=14.0`) enforce a macOS 14.0 deployment floor so macOS 15-only symbols are not linked into binaries targeting Sonoma.

### Xcode 16+ Selection & Environment Pinning

The toolchain setup step selects the newest installed **Xcode 16+** bundle (Swift 6 toolchain) deterministically, never falling back to `/Library/Developer/CommandLineTools`:

1. Locate `/Applications/Xcode_16*.app` sorted by version (`sort -V | tail -n 1`), failing immediately if no Xcode 16+ installation is found.
2. Switch active developer tools via `sudo xcode-select -s "$XCODE_APP"` and export `DEVELOPER_DIR="$XCODE_APP/Contents/Developer"` to `$GITHUB_ENV` for all subsequent steps.
3. Configure Rust via `dtolnay/rust-toolchain@stable` with `aarch64-apple-darwin` (and `x86_64-apple-darwin` if universal cross-checks are enabled).

### Provenance Recording

At the start of the job (and exported into build/test metadata), CI records and prints the exact execution environment:

- **Exact Commit SHA**: `$GITHUB_SHA` (and PR head SHA via `github.event.pull_request.head.sha` when applicable)
- **macOS Version**: `sw_vers` (`ProductVersion`, `BuildVersion`) and runner architecture (`uname -m`)
- **Xcode Version**: `xcodebuild -version` and active `xcode-select -p`
- **Swift Version**: `swift --version`
- **macOS SDK Version & Path**: `xcrun --sdk macosx --show-sdk-version` and `xcrun --sdk macosx --show-sdk-path`
- **Rust Toolchain Version**: `rustc --version` and `cargo --version`

### `SwiftUIMacros` Plugin Verification

Before running SwiftPM builds, CI explicitly verifies that the active Xcode toolchain provides the `SwiftUIMacros` compiler plugin required by `@State` and related SwiftUI macros in `IumeCore`:

- Confirm `DEVELOPER_DIR` points inside `Xcode*.app/Contents/Developer` (not `CommandLineTools`).
- Verify the presence of `SwiftUIMacros` in the active toolchain's compiler plugin search paths (e.g., `$DEVELOPER_DIR/Toolchains/XcodeDefault.xctoolchain/usr/lib/swift/host/plugins` and SDK `usr/lib/swift/host/plugins`).
- Fail closed with a clear diagnostic if `SwiftUIMacros` is missing so macro resolution errors are caught at toolchain setup rather than mid-build.

---

## 3. Build & Test Stages (Fail-Closed)

All stages execute with `set -euo pipefail`. Silent skips, `|| true` error suppression on required checks, and `swiftc`-only compilation shortcuts in place of SwiftPM full-target builds are prohibited.

### Stage Ordering

```text
Checkout & Provenance
  └─▶ Xcode 16+ Selection & SwiftUIMacros Verification
        └─▶ Rust Setup & Cargo Cache Restore
              └─▶ Stage 1: Rust iume_engine Build (./scripts/build-rust.sh) + cargo test --release
                    └─▶ SwiftPM / Clang Module Cache Restore
                          ├─▶ Stage 2a: Swift Debug Build (swift build -c debug)
                          ├─▶ Stage 2b: Swift Release Build (swift build -c release)
                          ├─▶ Stage 3:  SwiftPM Test Suite (swift test --disable-sandbox + report capture)
                          ├─▶ Stage 4:  Scroll Lock Verification (python3 tools/scroll_lock.py verify -v)
                          ├─▶ Stage 5:  Unified Audit Suite (./scripts/audit/run-all-tests.sh — 413 checks)
                          └─▶ Stage 6:  CI Packaging (scripts/package-ci.sh for Debug & Release)
```

### Stage Details

#### Stage 1: Rust `iume_engine` Build & Release Unit Tests

- **Command (Build)**:
  ```bash
  chmod +x ./scripts/build-rust.sh
  ./scripts/build-rust.sh
  ```
  `scripts/build-rust.sh` enforces `MACOSX_DEPLOYMENT_TARGET=14.0`, compiles `crates/iume_engine/Cargo.toml` in `--release` (`staticlib` + `rlib`, `opt-level = 3`, `lto = "fat"`, `codegen-units = 1`, `panic = "abort"`), and verifies `crates/iume_engine/target/release/libiume_engine.a` exists for `Package.swift`'s `IumeCore` linker flags (`-L <packageRoot>/crates/iume_engine/target/release -liume_engine`).
- **Command (Test)**:
  ```bash
  cargo test --release --manifest-path crates/iume_engine/Cargo.toml
  ```
- **Gate**: Both the static library build and `cargo test --release` must exit `0`.

#### Stage 2: Swift Debug & Swift Release Builds

Both configurations are compiled through SwiftPM (`Package.swift`) with `--disable-sandbox` and an explicit module cache path so every target (`CIumeEngine`, `IumeCore`, `Iume`, `IumeLiveTest`) links against `libiume_engine.a` and resolves `SwiftUIMacros`.

- **Debug Build**:
  ```bash
  swift build --disable-sandbox -c debug \
    -Xswiftc -module-cache-path -Xswiftc "$SWIFT_MODULE_CACHE" \
    -Xcc -fmodules-cache-path="$SWIFT_MODULE_CACHE"
  ```
- **Release Build**:
  ```bash
  swift build --disable-sandbox -c release \
    -Xswiftc -module-cache-path -Xswiftc "$SWIFT_MODULE_CACHE" \
    -Xcc -fmodules-cache-path="$SWIFT_MODULE_CACHE"
  ```
- **Fail-Closed Rule**: Neither build may be substituted with standalone `swiftc` invocations on isolated files; `swift build` must compile the entire dependency graph including SwiftUI views and macros.

#### Stage 3: Full SwiftPM Test Suite (`IumeCoreTests`)

- **Command**:
  ```bash
  mkdir -p test-reports
  swift test --disable-sandbox \
    -Xswiftc -module-cache-path -Xswiftc "$SWIFT_MODULE_CACHE" \
    -Xcc -fmodules-cache-path="$SWIFT_MODULE_CACHE" \
    --xunit-output test-reports/swift-test-xunit.xml \
    2>&1 | tee test-reports/swift-test.log
  ```
- **Test Report Capture**:
  - Captures both the raw `swift test` console transcript (`test-reports/swift-test.log`) and structured XUnit XML (`test-reports/swift-test-xunit.xml`, using `set -o pipefail` so `tee` never masks a non-zero `swift test` exit code).
  - Uploads `test-reports/` with `if: always()` as a workflow artifact (`actions/upload-artifact@v4`) so failures remain inspectable.
- **Gate**: Any test failure, crash, or build error in `IumeCoreTests` fails the job.

#### Stage 4: Scroll Lock Physics Invariant Verification

- **Command**:
  ```bash
  python3 tools/scroll_lock.py verify -v
  ```
- **Purpose**: Verifies SHA-256 checksums in `.scroll_lock.json` for all locked physics sections across the 7 tracked Swift files (`ScrollController.swift`, `CoreModels.swift`, `SettingsStore.swift`, `SettingsMemoryManager.swift`, `WorkspaceManager.swift`, `LaunchHUDController.swift`, `StatusBarController.swift`).
- **Fail-Closed Guard**: `.scroll_lock.token` is git-ignored and must never exist in CI; if any locked section is modified, missing, or has malformed markers, `verify -v` prints the offending file/section ID and exits `1`.

#### Stage 5: Unified Audit Test Gate (413 Checks)

- **Command**:
  ```bash
  chmod +x ./scripts/audit/run-all-tests.sh
  ./scripts/audit/run-all-tests.sh
  ```
- **Covered Suites**:
  1. **Layout Suite** (`scripts/audit/run-layout-tests.sh`): **77 checks** exercising geometry and scroll-bounds authority.
  2. **Physics / Resampling Suite** (`scripts/audit/run-physics-tests.sh`): **261 checks** exercising `SpringState.swift` and `ScrollController.swift` motion invariants and stress tests.
  3. **Window Application & AX Reliability Suite** (`scripts/audit/run-window-tests.sh`): **39 checks** exercising `WindowController.swift` and window-writer reliability.
  4. **Rust Engine Parity Suite** (`cargo test --release --manifest-path crates/iume_engine/Cargo.toml`): **36 checks** verifying deterministic layout, viewport, spring, and magnetic math.
- **Total**: **413 checks** (`77 + 261 + 39 + 36 = 413`). `run-all-tests.sh` exits `0` only if all 4 suites pass; any failure sets `FAILED=1` and exits `1`.

---

## 4. Caching Strategy

CI caches build artifacts carefully to shorten feedback loops without risking stale Rust archives, stale Clang/Swift module caches across Xcode upgrades, or cross-branch pollution.

### Cache Keys & Scopes

1. **Cargo & Rust Target Cache**
   - **Paths**:
     - `~/.cargo/registry/index`
     - `~/.cargo/registry/cache`
     - `~/.cargo/git/db`
     - `crates/iume_engine/target`
   - **Key**:
     ```text
     ${{ runner.os }}-cargo-${{ env.XCODE_VERSION }}-${{ hashFiles('crates/iume_engine/Cargo.lock', 'crates/iume_engine/Cargo.toml', 'crates/iume_engine/.cargo/config.toml') }}
     ```
   - **Restore Keys**:
     ```text
     ${{ runner.os }}-cargo-${{ env.XCODE_VERSION }}-
     ```
   - **Safety Rationale**: Including `Cargo.lock` and `XCODE_VERSION` ensures linker/SDK changes invalidate cached `libiume_engine.a` artifacts, preventing macOS SDK deployment target mismatches. `scripts/build-rust.sh` always runs after cache restore to guarantee `libiume_engine.a` reflects the exact checked-out Rust sources.

2. **SwiftPM & Clang Module Cache**
   - **Paths**:
     - `.build` (or `.build-ci` if isolated)
     - `/tmp/swift-module-cache` (the `CLANG_MODULE_CACHE_PATH` / `-module-cache-path` / `-fmodules-cache-path` directory)
   - **Key**:
     ```text
     ${{ runner.os }}-swift-${{ env.XCODE_VERSION }}-${{ env.MACOSX_SDK_VERSION }}-${{ hashFiles('Package.swift', 'Package.resolved', 'crates/iume_engine/Cargo.lock') }}
     ```
   - **Restore Keys**:
     ```text
     ${{ runner.os }}-swift-${{ env.XCODE_VERSION }}-${{ env.MACOSX_SDK_VERSION }}-
     ```
   - **Safety Rationale**:
     - Keying on **`Package.swift`** (and `Package.resolved` if added), **`Cargo.lock`**, and **`XCODE_VERSION`** (plus SDK version) prevents incompatible `.pcm` Clang modules or stale SwiftPM build databases from surviving an Xcode 16.x runner image update.
     - Note: `Package.swift` embeds `packageRoot` via `#filePath` for `-L .../crates/iume_engine/target/release`; because GitHub-hosted `macos-15` checkouts use a consistent `$GITHUB_WORKSPACE` path, cached `.build` artifacts remain path-consistent within the same runner layout, and `Package.swift` changes cleanly bust the cache.
     - On cache corruption or toolchain mismatch, the cache key prefix isolates older Xcode versions cleanly without needing manual cache purges.

---

## 5. Artifact Generation Stage (`scripts/package-ci.sh`)

Unlike local developer packaging (`scripts/package.sh`), which requires a persistent local Keychain identity (`Developer ID Application` or `Iume Local Signer`) and installs into `/Applications/Iume.app`, remote CI uses **`scripts/package-ci.sh`** to assemble verified `.app` bundles and archive artifacts for **both Debug and Release** configurations without mutating `/Applications`.

### Packaging Invocation

After all build, test, and audit gates pass, CI invokes `scripts/package-ci.sh` with `--skip-build` (reusing the exact `.build/debug/Iume` and `.build/release/Iume` binaries validated in Stage 2) and `--test-report` to bundle the captured test log:

1. **Debug Artifact Packaging**:
   ```bash
   ./scripts/package-ci.sh --config debug --skip-build --test-report test-reports/swift-test.log
   ```
2. **Release Artifact Packaging**:
   ```bash
   ./scripts/package-ci.sh --config release --skip-build --test-report test-reports/swift-test.log
   ```

### Verification & Outputs

For each configuration (`debug` and `release`), `scripts/package-ci.sh` performs the following deterministic steps:

- **Binary & Linkage Check**: Verifies `.build/<config>/Iume` exists and is executable, then inspects `otool -L` to fail if any dynamic library reference points into `.build` or `crates/iume_engine/target` (confirming `iume_engine` was statically linked from `libiume_engine.a`).
- **Bundle Construction**: Assembles `.build/bundle-<config>/Iume.app` containing `Contents/MacOS/Iume`, `Contents/Info.plist`, `Contents/Resources/AppIcon.icns` (when present), and `Contents/PkgInfo` (`APPL????`).
- **Code Signing & Verification**: Clears extended attributes (`xattr -cr`), signs with a `Developer ID Application` identity if available (`signing_mode: "developer-id"`) or falls back to CI ad-hoc runtime signing (`signing_mode: "ad-hoc-ci"`, `codesign --force --options runtime --entitlements Resources/Iume.entitlements --sign -`), and validates with `codesign --verify --deep --strict`.
- **Archive, Metadata & Checksums (`dist/<config>/`)**:
  - `Iume.app.zip` (release) / `Iume-debug.app.zip` (debug)
  - `build-metadata.json` (recording `commit_sha`, `branch`, `config`, `macos_version`, `xcode_version`, `swift_version`, `sdk_version`, `signing_mode`, `notarized`, and `built_at_utc`)
  - Copied test report (`test-report.txt` when `--test-report` is supplied)
  - `SHA256SUMS.txt` covering the zip archive, `build-metadata.json`, and any included test report
- **Workflow Upload**: CI uploads `dist/debug/`, `dist/release/`, and `test-reports/` via `actions/upload-artifact@v4` with `if-no-files-found: error` so missing artifacts fail the job.

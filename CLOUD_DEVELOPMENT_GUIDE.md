# Iume Cloud-Assisted Development Guide

This guide defines how **Iume** (macOS `14.0+`, Swift `6.0`, Rust `crates/iume_engine`) is developed, compiled, tested, packaged, and verified across a local Command Line Tools (CLT) workstation and GitHub Actions macOS runners.

---

## 1. Objective & Development Model

Iume's workflow separates lightweight local editing and deterministic engine verification from full Xcode compilation and bundle packaging. This keeps local machines free of a full Xcode installation while preserving full Swift 6 + SwiftUI macro compilation and reproducible `.app` artifacts in CI.

| Stage | Environment | Responsibilities & Tooling |
| :--- | :--- | :--- |
| **A. Local Development** | Developer Mac (macOS CLT only, **no full Xcode**) | Code editing (VS Code, AI coding agents), Git branching/commits, Rust development (`cargo`), Python verification tools (`python3`), and standalone `swiftc` audit harnesses via macOS Command Line Tools. |
| **B. Remote Compilation** | GitHub Actions (`macos-15` runner with full Xcode 16 / Swift 6) | Full `Package.swift` builds (`Iume`, `IumeCore`, `IumeLiveTest`) including SwiftUI macro plugins, Debug and Release builds, `swift test` (`IumeCoreTests`), Rust static library build (`./scripts/build-rust.sh`), scroll-lock verification, and the unified audit suite. |
| **C. Artifact Generation** | GitHub Actions CI | Packages the compiled release binary, `Resources/Info.plist`, entitlements, and assets into a distributable `Iume.app` bundle via `scripts/package-ci.sh` and uploads it as a workflow artifact. |
| **D. Real-Machine Verification** | Developer Mac | Downloads the CI-built `Iume.app` artifact (`gh run download`), validates Accessibility (TCC) permissions, and tests live window tiling, multi-display behavior, and 120Hz scrolling physics on physical hardware. |

### Architecture Context (`Package.swift`)
- **Deployment Target**: `.macOS(.v14)` (`MACOSX_DEPLOYMENT_TARGET=14.0` in `scripts/build-rust.sh`).
- **Targets**:
  - `CIumeEngine` (`Sources/CIumeEngine`) — C header bridge for the Rust engine.
  - `IumeCore` (`Sources/IumeCore`) — Links `crates/iume_engine/target/release/libiume_engine.a`.
  - `Iume` (`Sources/Iume`) — Main macOS executable target (depends on `IumeCore`, uses SwiftUI).
  - `IumeLiveTest` (`Sources/IumeLiveTest`) — Live integration test executable.
  - `IumeCoreTests` (`Tests/IumeCoreTests`) — SwiftPM unit test target.

---

## 2. What You CAN and CANNOT Run Locally (Without Full Xcode)

### What You CAN Run Locally (CLT + Rust + Python)

1. **Rust Strip Engine Build & Parity Tests**:
   ```bash
   ./scripts/build-rust.sh
   cargo test --release --manifest-path crates/iume_engine/Cargo.toml
   ```
   Builds `crates/iume_engine/target/release/libiume_engine.a` targeting `MACOSX_DEPLOYMENT_TARGET=14.0` and runs all 36 Rust engine unit tests.

2. **Scroll-Lock Integrity Verification**:
   ```bash
   python3 tools/scroll_lock.py status
   python3 tools/scroll_lock.py verify -v
   ```
   Verifies SHA-256 hashes in `.scroll_lock.json` across all 11 locked scrolling physics sections.

3. **Unified Audit Test Gate (413 Deterministic Checks)**:
   ```bash
   ./scripts/audit/run-all-tests.sh
   ```
   Runs all four Xcode-free verification suites:
   - `./scripts/audit/run-layout-tests.sh` — 77 checks compiling `CoreModels.swift`, `ManagedWindow.swift`, `BoxTilingEngine.swift`, and `LayoutEngine.swift` directly with `swiftc -swift-version 6`.
   - `./scripts/audit/run-physics-tests.sh` — 261 checks compiling `SpringState.swift` and `ScrollController.swift` against `scripts/audit/harness/Stubs.swift`.
   - `./scripts/audit/run-window-tests.sh` — 39 checks compiling `CoreModels.swift`, `Diagnostics.swift`, `Signposts.swift`, and `WindowController.swift`.
   - `cargo test --release --manifest-path crates/iume_engine/Cargo.toml` — 36 Rust engine parity tests.

4. **Git, Docs, & Tooling Work**:
   - Creating branches, committing (guarded by the `.git/hooks/pre-commit` scroll-lock check), opening PRs with `gh`, and editing Swift, Rust, Python, or Markdown files.

### What You CANNOT Run Locally (Requires Full Xcode)

1. **Full SwiftPM App & Test Builds Involving SwiftUI Macros**:
   - `swift build` for the full `Iume` executable target (`./scripts/build.sh`, `./scripts/build-release.sh`, and the build step of `./scripts/package.sh`).
   - `swift test` for `IumeCoreTests` when SwiftUI macro compiler plugins (such as `SwiftUIMacros`, shipped inside `Xcode.app` rather than standalone Command Line Tools) are required by SwiftUI views or targets.
2. **Unsigned / Ad-Hoc Local App Packaging for TCC Testing**:
   - Even when built, ad-hoc signing (`codesign --sign -`) changes the Mach-O `cdhash` on every build, causing macOS TCC to repeatedly prompt for Accessibility permissions. Local testing of the `.app` should use a downloaded CI bundle or a build signed with a persistent `"Iume Local Signer"` / `Developer ID Application` identity (see `scripts/package.sh` and `INSTRUCTIONS.md`).

---

## 3. Day-to-Day Feature Branch & PR Workflow

Never commit directly to `main`. Every change flows through a feature branch and the CI gate:

1. **Sync `main` and create a feature branch**:
   ```bash
   git checkout main
   git pull origin main
   git checkout -b feat/your-feature-name
   ```

2. **Implement changes locally**:
   - Edit code in `Sources/`, `crates/iume_engine/`, `Tests/`, or `scripts/`.
   - Keep `scripts/build-rust.sh` and `Package.swift` linker expectations aligned if Rust FFI symbols change.

3. **Run all local verification checks before committing**:
   ```bash
   ./scripts/build-rust.sh
   python3 tools/scroll_lock.py verify -v
   ./scripts/audit/run-all-tests.sh
   ```

4. **Commit and push**:
   ```bash
   git add <files>
   git commit -m "feat: concise description of change"
   git push -u origin feat/your-feature-name
   ```
   *(If a commit touches a locked scrolling section without authorization, the pre-commit hook will block it.)*

5. **Open a Pull Request to `main` and monitor CI**:
   ```bash
   gh pr create --base main --head feat/your-feature-name --fill
   gh run watch
   ```
   The `.github/workflows/ci.yml` pipeline runs on `macos-15` with Xcode 16 (Swift 6), builds `crates/iume_engine`, compiles the Swift package, verifies scroll-lock invariants, runs `./scripts/audit/run-all-tests.sh`, and packages `Iume.app` via `scripts/package-ci.sh`.

6. **Download the CI-built artifact for real-machine verification**:
   ```bash
   gh run list --branch feat/your-feature-name --limit 5
   gh run download <run-id> --dir ./dist/ci-run-<run-id>
   ```
   Inspect and launch the downloaded `Iume.app` on your physical Mac to verify Accessibility permissions, window movement, multi-monitor behavior, and scrolling before merging the PR.

---

## 4. Phase 2+ Implementation Policy

All Phase 2+ contributors and AI coding agents must strictly follow these rules:

1. **Do Not Reduce Feature Scope**:
   - Never stub out, simplify, or drop SwiftUI/AppKit functionality or planned features merely because full `Iume` SwiftUI compilation cannot run on a CLT-only local machine. Implement the complete feature and validate full compilation through the GitHub Actions CI runner.
2. **Do Not Bypass CI**:
   - Do not merge PRs with failing checks, weaken or skip tests in `scripts/audit/` or `Tests/IumeCoreTests`, disable `tools/scroll_lock.py verify -v`, or push unverified changes straight to `main`.
3. **Preserve Protected Layout, Physics, and Rust Components**:
   - **Scroll Lock Policy (`SCROLL_LOCK_POLICY.md`, `.agentrules`)**: The 11 `PERFECT_SCROLLING_PHYSICS_ENGINE` sections across `ScrollController.swift`, `CoreModels.swift`, `SettingsStore.swift`, `SettingsMemoryManager.swift`, `WorkspaceManager.swift`, `LaunchHUDController.swift`, and `StatusBarController.swift` are cryptographically locked in `.scroll_lock.json`. Never edit them without explicit user authorization and the password unlock workflow (`python3 tools/scroll_lock.py unlock` / `relock`).
   - **Layout Engine Authority**: Preserve the deterministic scroll-bounds and geometry contract in `Sources/IumeCore/LayoutEngine/LayoutEngine.swift` and `BoxTilingEngine.swift` verified by `scripts/audit/run-layout-tests.sh`.
   - **Rust Engine (`crates/iume_engine`)**: Preserve deterministic strip geometry, magnetic seam adherence, and C ABI compatibility (`Sources/CIumeEngine`) verified by `cargo test --release --manifest-path crates/iume_engine/Cargo.toml`.
4. **Do Not Introduce Unsupported macOS APIs**:
   - Iume targets **macOS 14.0+** (`platforms: [.macOS(.v14)]` in `Package.swift`, `MACOSX_DEPLOYMENT_TARGET=14.0` in `scripts/build-rust.sh`).
   - Do not call macOS 15+ or macOS 26+ SDK-only APIs unconditionally. Any newer-OS enhancement must be wrapped in explicit `if #available(macOS <version>, *)` checks with a working macOS 14 fallback.

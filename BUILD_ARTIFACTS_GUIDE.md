# Iume Build Artifacts Guide

This guide documents how Iume CI build artifacts are structured, distinguished between **Debug** and **Release**, downloaded from GitHub Actions, and verified before testing on a real Mac.

---

## 1. Artifact Distinguishability (Debug vs. Release)

CI builds produce strictly separate artifacts for `debug` and `release` Swift configurations (`swift build -c debug` vs. `swift build -c release`). **Debug and Release artifacts are never mixed** in the same bundle, archive, or checksum file.

| Attribute | Debug Artifact | Release Artifact |
| :--- | :--- | :--- |
| **CI Artifact Name** | `iume-debug-<short_sha>` | `iume-release-<short_sha>` |
| **App Archive Filename** | `Iume-debug.app.zip` | `Iume.app.zip` |
| **Swift Build Configuration** | `debug` | `release` |
| **Optimization & Symbols** | Unoptimized, full debug symbols | Optimized (`-O`), release binary |
| **Embedded App Bundle** | `Iume.app` (Debug binary) | `Iume.app` (Release binary) |

> **Important:** Both archives extract to `Iume.app`. Always extract Debug and Release archives into separate directories (or inspect `build-metadata.json` inside the downloaded artifact folder) so you do not overwrite or confuse the two builds.

### Build Context (`Package.swift` & `scripts/package.sh`)

- **Target platform & toolchain:** `Package.swift` targets `.macOS(.v14)` with `swift-tools-version: 6.0`.
- **Linked Rust engine:** `IumeCore` links the static Rust library (`libiume_engine` from `crates/iume_engine/target/release`) built by `scripts/build-rust.sh` before Swift compilation.
- **Bundle layout:** `scripts/package.sh` assembles `Iume.app` with:
  - `Contents/MacOS/Iume`
  - `Contents/Info.plist`
  - `Contents/Resources/AppIcon.icns` (when present)

---

## 2. Contents of Every Uploaded CI Artifact Bundle

Each CI artifact (`iume-debug-<short_sha>` or `iume-release-<short_sha>`) contains four top-level files:

```text
iume-<config>-<short_sha>/
├── Iume.app.zip            # (or Iume-debug.app.zip for debug)
├── build-metadata.json
├── test-report.txt
└── SHA256SUMS.txt
```

### File Breakdown

1. **`Iume.app.zip` (Release) / `Iume-debug.app.zip` (Debug)**
   - Compressed macOS application bundle (`Iume.app`) packaged with `zip -r -y` to preserve bundle symlinks and permissions.
2. **`build-metadata.json`**
   - Machine-readable provenance and environment manifest for the build. Recorded fields:
     - `commit_sha` — Full Git source commit SHA
     - `branch` — Source branch name
     - `configuration` — Build configuration (`debug` or `release`)
     - `macos_version` — Runner macOS version (`sw_vers`)
     - `xcode_version` — Selected Xcode version (`xcodebuild -version`)
     - `swift_version` — Swift compiler version (`swift --version`)
     - `sdk_version` — macOS SDK version used for compilation (`xcrun --show-sdk-version`)
     - `signing_mode` — Code-signing mode applied to `Iume.app` (e.g., `adhoc`, `unsigned`, or `developer-id` / `local-signer` as configured)
     - `notarized` — Explicitly `false` for CI builds (not Apple-notarized)
     - `timestamp_utc` — Build completion timestamp in UTC (ISO 8601)
3. **`test-report.txt`**
   - Combined test execution summary covering `swift test` (`IumeCoreTests`) and the repository audit test suite (`scripts/audit/run-all-tests.sh`).
4. **`SHA256SUMS.txt`**
   - SHA-256 checksum manifest covering the packaged archive (`Iume.app.zip` or `Iume-debug.app.zip`), `build-metadata.json`, and `test-report.txt`.

---

## 3. Downloading Artifacts

### Option A: GitHub Actions Web UI

1. Open the repository on GitHub and navigate to **Actions**.
2. Select the workflow run corresponding to the commit or pull request you want to test.
3. Scroll to the **Artifacts** section at the bottom of the workflow summary page.
4. Click either:
   - `iume-debug-<short_sha>` for the Debug build, or
   - `iume-release-<short_sha>` for the Release build.
5. Unzip the outer GitHub artifact container into an isolated directory (for example, `~/Downloads/iume-release-<short_sha>/`).

### Option B: GitHub CLI (`gh`)

List recent workflow runs to find the `<run-id>`:

```bash
gh run list --limit 10
```

Download the exact Debug or Release artifact into a dedicated directory:

```bash
# Download Debug artifact
gh run download <run-id> -n iume-debug-<short_sha> -D ./artifacts/iume-debug-<short_sha>

# Download Release artifact
gh run download <run-id> -n iume-release-<short_sha> -D ./artifacts/iume-release-<short_sha>
```

If you omit `-D`, `gh run download` places the artifact files directly in the current working directory. Using `-D` prevents mixing Debug and Release files.

---

## 4. Pre-Test Verification on a Real Mac

Before extracting `Iume.app.zip` (or `Iume-debug.app.zip`) or launching `Iume.app` on a test Mac, verify file integrity and inspect the build provenance.

### Step 1: Verify SHA-256 Checksums

Change into the downloaded artifact directory and verify `SHA256SUMS.txt`:

```bash
cd ./artifacts/iume-<config>-<short_sha>
shasum -a 256 -c SHA256SUMS.txt
```

Expected output shows `: OK` for both the archive and `build-metadata.json`:

```text
Iume.app.zip: OK
build-metadata.json: OK
test-report.txt: OK
```

Do **not** proceed if either check reports `FAILED` or if the file count does not match.

### Step 2: Inspect `build-metadata.json`

Confirm the build matches the commit, configuration, toolchain, and signing expectations you intend to test:

```bash
cat build-metadata.json
```

Verify:
- `configuration` matches the build type you intended to download (`debug` vs. `release`).
- `commit_sha` and `branch` match the target change under test.
- `macos_version`, `xcode_version`, `swift_version`, and `sdk_version` are compatible with your test Mac (minimum runtime target in `Package.swift` is macOS 14).
- `signing_mode` and `notarized: false` match expectations before running on macOS.

### Step 3: Check `test-report.txt` and Unpack

Review `test-report.txt` to confirm all `swift test` and audit suite checks passed for that build:

```bash
cat test-report.txt
```

Unpack the app archive while preserving symlinks (`ditto` is recommended on macOS):

```bash
ditto -x -k Iume.app.zip ./extracted-app/
```

> **Note on TCC & Gatekeeper during local testing:** CI builds have `notarized: false`. On macOS, Gatekeeper (`spctl`) may block unnotarized builds downloaded from the internet unless cleared or locally re-signed. Furthermore, `scripts/package.sh` notes that ad-hoc signatures change `cdhash` on every build, causing macOS TCC (Accessibility/Input Monitoring/Screen Recording) to treat each build as a new app. For repeated local permission testing, re-sign with a persistent `Iume Local Signer` or `Developer ID Application` certificate as implemented in `scripts/package.sh`.

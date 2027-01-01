# Iume — Artifact Provenance & Checksum Report (Run 53044632960)

**CI Run:** [`53044632960`](https://github.com/Bvesroy/Iume/actions/runs/53044632960) (`ci/phase2-integration`, PR [#3](https://github.com/Bvesroy/Iume/pull/3))  
**PR Branch Head (`ci/phase2-integration`):** `47701219e99a9f9ef4309728e3bb7e72fa83e95b`  
**Checked-out PR Merge Commit (`refs/pull/3/merge`):** `39b69375274772e8c9d16fd5f8b361932090e62e` (merging `4770121` into `origin/main` `1f5e897`)  
**Scope Note:** Artifacts below were downloaded and checksum-verified in the agent's local scratch workspace for provenance auditing. **They have NOT been downloaded, installed, or tested on the owner's Mac.**

---

## 1. Uploaded Artifacts Verified

| Artifact Name | Artifact ID | Size (bytes) | Expired | Files Included |
| :--- | :--- | :--- | :--- | :--- |
| `iume-release-39b6937` | `18363381461` | `4,368,757` | `false` | `Iume.app.zip`, `build-metadata.json`, `test-report.txt`, `SHA256SUMS.txt` |
| `iume-debug-39b6937` | `18362888003` | `6,301,482` | `false` | `Iume-debug.app.zip`, `build-metadata.json`, `test-report.txt`, `SHA256SUMS.txt` |

---

## 2. Build Metadata (`build-metadata.json`)

- **Release & Debug Toolchain:**
  - `macos_version`: `15.8.3`
  - `xcode_version`: `Xcode 26.3 Build version 17C529`
  - `swift_version`: `Apple Swift version 6.2.4 (swiftlang-6.2.4.1.4 clang-1700.6.4.2)`
  - `sdk_version`: `26.2`
  - `commit_sha`: `39b69375274772e8c9d16fd5f8b361932090e62e` (`refs/pull/3/merge` for `4770121`)
  - `signing_mode`: `ad-hoc-ci`
  - `notarized`: `false`
  - `built_at_utc`: `2026-12-31T22:03:37Z` (release) / `2026-12-31T22:03:33Z` (debug)

---

## 3. Independent SHA-256 Verification (`shasum -a 256 -c SHA256SUMS.txt`)

- **`iume-release-39b6937`:**
  - `336a1c78fafc79ef4cf7cd33035a3d6b1bfde82c29049f4a91776c4ba69e9091  Iume.app.zip` — **OK**
  - `1fc59e7089b95a38d447579120c31e2f3da2165cd09e4f2073a2e81a431081fa  build-metadata.json` — **OK**
  - `3f100858a804104ebe945330bf98c1cc318e5cde29aad29a2620e518254db03a  test-report.txt` — **OK**
- **`iume-debug-39b6937`:**
  - `9a459e74e137a508a2bab129d34eeba2d9586fb589e8a568b977d7e0e8988a3a  Iume-debug.app.zip` — **OK**
  - `26b0286ac8cc66f031c83618600562fb5a2e071a3803a0668e512d11c24f9bf0  build-metadata.json` — **OK**
  - `3f100858a804104ebe945330bf98c1cc318e5cde29aad29a2620e518254db03a  test-report.txt` — **OK**

---

## 4. Test Report Summary (`test-report.txt`)

- `swift test` (`IumeCoreTests`): **321 tests in 26 suites passed** (`3.176s`)
- `tools/scroll_lock.py verify -v`: **All locked scrolling physics sections verified intact**
- `./scripts/audit/run-all-tests.sh`: **ALL AUDIT SUITES PASSED (413/413 CHECKS GREEN)** (Layout 95, Physics 362, Window/AX 44, Rust 36)

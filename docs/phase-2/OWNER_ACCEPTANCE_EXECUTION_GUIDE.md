# Iume — Owner Acceptance Execution Guide

Use this reproducible guide to merge PR #3, verify the resulting `main` CI release artifact, install `Iume.app` on your Mac (no full Xcode required), execute `RMA-01` through `RMA-15`, and commit the completed acceptance record.

---

## A. PR Integration (Owner-Controlled)

1. **Review PR #3:** [https://github.com/Bvesroy/Iume/pull/3](https://github.com/Bvesroy/Iume/pull/3) (`ci/phase2-integration` → `main`).
2. **Required Check:** `Build & Test on macOS` (enforced by `main` branch protection with `strict: true` and `enforce_admins: true`).
3. **Known Caveats:**
   - CI artifacts use `ad-hoc-ci` signing (`notarized: false`), so macOS TCC resets Accessibility trust across CI rebuilds unless locally re-signed with `Iume Local Signer` or `Developer ID Application`.
   - Headless CI cannot test live WindowServer, Accessibility, Screen Recording, or multi-display interactions.
4. **Merge PR #3:** Use the GitHub UI (**Merge pull request**) or:
   ```bash
   gh pr merge 3 --repo Bvesroy/Iume --merge
   ```
5. **Wait for `main` CI to Pass:**
   ```bash
   gh run list --repo Bvesroy/Iume --branch main --limit 3
   gh run watch <main-run-id> --repo Bvesroy/Iume --exit-status
   ```

---

## B. Artifact Verification

1. **Identify the Release Artifact** on the passing `main` CI run: `iume-release-<short_sha>` (where `<short_sha>` is the first 7 characters of the merged `main` commit SHA).
2. **Download into an isolated directory:**
   ```bash
   gh run download <main-run-id> --repo Bvesroy/Iume -n iume-release-<short_sha> -D ./iume-release-<short_sha>
   cd ./iume-release-<short_sha>
   ```
3. **Verify SHA-256 Checksums (stop if any file fails):**
   ```bash
   shasum -a 256 -c SHA256SUMS.txt
   ```
4. **Verify `build-metadata.json` & Commit SHA:**
   ```bash
   cat build-metadata.json
   git rev-parse origin/main   # Must match commit_sha in build-metadata.json
   ```

---

## C. Installation & Rollback

1. **Back up any existing `/Applications/Iume.app` and install atomically:**
   ```bash
   set -euo pipefail
   if [ -d /Applications/Iume.app ]; then
     BACKUP_TMP="$(mktemp -d "${TMPDIR:-/tmp}/iume-backup.XXXXXX")"
     ditto /Applications/Iume.app "$BACKUP_TMP/Iume.app" && \
       test -d "$BACKUP_TMP/Iume.app" && \
       rm -rf ~/Iume.app.backup && \
       mv "$BACKUP_TMP/Iume.app" ~/Iume.app.backup && \
       rmdir "$BACKUP_TMP"
   fi

   ditto -x -k Iume.app.zip ./extracted && \
     test -d ./extracted/Iume.app && \
     (pkill -9 -x Iume 2>/dev/null || true) && \
     rm -rf /Applications/Iume.app && \
     ditto ./extracted/Iume.app /Applications/Iume.app
   ```
2. **Clear quarantine & verify bundle signature:**
   ```bash
   xattr -cr /Applications/Iume.app
   codesign --verify --deep --strict --verbose=2 /Applications/Iume.app
   ```
3. **First-launch & Accessibility permission procedure:**
   - Launch `/Applications/Iume.app` (if Gatekeeper prompts, use Finder **Right-click → Open** or **System Settings → Privacy & Security → Open Anyway**).
   - Grant **Accessibility** in **System Settings → Privacy & Security → Accessibility** (if a stale `cdhash` blocks trust, run `tccutil reset Accessibility com.iume.Iume` and re-enable).
   - Grant **Screen & System Audio Recording** when prompted by Strip Overview (`⌃⌥O`).
4. **Rollback Procedure (if launch or acceptance fails):**
   ```bash
   pkill -9 -x Iume 2>/dev/null || true
   rm -rf /Applications/Iume.app
   ditto ~/Iume.app.backup /Applications/Iume.app
   ```

---

## D. Physical Mac Testing (`RMA-01` – `RMA-15`)

Execute all 15 tests in [REAL_MAC_ACCEPTANCE_TESTS.md](../../REAL_MAC_ACCEPTANCE_TESTS.md) on your physical Mac:
- `RMA-01` Window discovery · `RMA-02` Window previews · `RMA-03` Dock integration · `RMA-04` File-to-window drop · `RMA-05` Global double-tap Option · `RMA-06` Accessibility permissions · `RMA-07` Screen capture · `RMA-08` Screenshot collection · `RMA-09` Menu bar interactions · `RMA-10` Multi-display behaviour · `RMA-11` Floating panel focus & positioning · `RMA-12` Folder hover & nested drag · `RMA-13` Six visual themes · `RMA-14` Join Windows · `RMA-15` Undo and file recovery.

Do not mark any test `Pass` without executing it on physical hardware.

---

## E. Completion Record Template

```markdown
### Owner Acceptance Completion Record

- **Machine & macOS Version:** <e.g., MacBook Pro 14" M3 Pro / macOS 15.x>
- **Installed Application Version:** <from Info.plist / About, e.g., 2.7.0 (270)>
- **Build SHA (`build-metadata.json`):** <40-char SHA>
- **Artifact Checksum (`Iume.app.zip` SHA-256):** <64-char hex>
- **Overall Result:** <PASS / FAIL>

| Test ID | Result (`Pass`/`Fail`/`N/A`) | Evidence | Failure Notes |
| :--- | :--- | :--- | :--- |
| RMA-01 .. RMA-15 | | | |

- **Owner Sign-off:** <Name / Date>
```

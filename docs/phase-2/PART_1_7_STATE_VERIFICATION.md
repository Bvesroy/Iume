# Iume — Part 1.7 Live Repository & CI State Verification

**Verified At:** 2027-01-01 03:36 IST (2026-12-31 22:06 UTC)  
**Worktree:** `/Users/bves/.gemini/antigravity-cli/brain/2a0718b9-e5e3-4a15-9853-55925ebca07c/scratch/integration-worktree`

---

## 1. Branch & Commit State

| Target | Verified Value |
| :--- | :--- |
| **Current Worktree Branch** | `ci/phase2-integration` tracking `origin/ci/phase2-integration` |
| **Latest `origin/main` SHA** | `1f5e897ea6ad0b378cb09523b4445c1ac10663b9` (Merge PR #1) |
| **Latest `ci/phase2-integration` SHA** | `47701219e99a9f9ef4309728e3bb7e72fa83e95b` |
| **Part 1.6 Commit `4770121` in PR #3 Head?** | **Yes** (`headRefOid == 47701219e99a9f9ef4309728e3bb7e72fa83e95b`) |
| **New Commits Since Part 1.6?** | **None** on `origin/main` or `origin/ci/phase2-integration` prior to Part 1.7 documentation updates |

---

## 2. PR #3 Live Status

- **URL:** `https://github.com/Bvesroy/Iume/pull/3`
- **State:** `OPEN`
- **Mergeability:** `MERGEABLE` (`mergeStateStatus: CLEAN`)
- **Review Decision:** `""` (awaiting owner approval; automated `capy-ai` review comments recorded)
- **Changed Files (24 files vs `origin/main`):**
  - CI & Packaging: `.github/workflows/ci.yml`, `scripts/package-ci.sh`, `Resources/Info.plist`
  - Production Swift (from Agent 1 baseline): `Sources/IumeCore/Permissions/PermissionManager.swift`, `Sources/IumeCore/UI/MinimapHUDView.swift`
  - Tests: `Tests/IumeCoreTests/{LayoutEngineTests,LoopLayoutTests,SettingsMemoryTests,SlidingPhysicsTests,WindowTabGroupingTests,WorkspaceAndStateTests}.swift`
  - Root Guides: `APP_PACKAGING_GUIDE.md`, `BUILD_ARTIFACTS_GUIDE.md`, `CI_PIPELINE_ARCHITECTURE.md`, `CLOUD_DEVELOPMENT_GUIDE.md`, `REAL_MAC_ACCEPTANCE_TESTS.md`
  - Phase 2 Docs: `docs/phase-2/{ARCHITECTURE_READINESS_REVIEW,BASELINE_CLOSURE_REPORT,CI_RECOVERY_REPORT,CI_VALIDATION_DESIGN,INTEGRATION_CLOSURE_REPORT,MERGED_PR_SOURCE_AUDIT,PHASE2_AUTHORIZATION_READINESS,PHASE_2_READINESS}.md`

---

## 3. Latest CI Runs

| Branch | Run ID | Head SHA | Status | Conclusion |
| :--- | :--- | :--- | :--- | :--- |
| `main` | [`53015437374`](https://github.com/Bvesroy/Iume/actions/runs/53015437374) | `1f5e897ea6ad0b378cb09523b4445c1ac10663b9` | `completed` | `failure` (job `164155336687` cancelled) |
| `ci/phase2-integration` | [`53044632960`](https://github.com/Bvesroy/Iume/actions/runs/53044632960) | `47701219e99a9f9ef4309728e3bb7e72fa83e95b` | `completed` | `success` |
| `ci/phase2-integration` | `53031446768` | `07074579f09522acf1c71a10df8ea2739449f527` | `completed` | `success` |
| `ci/phase2-integration` | `53025121333` | `e76d1ca4f7401e262f4406a0125356bb33f09f71` | `completed` | `success` |

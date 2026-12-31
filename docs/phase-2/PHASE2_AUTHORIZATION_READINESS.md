# Phase 2 Authorization Readiness Checklist (Part 1.6 Workstream F)

**Overall Gate Verdict:** **NO-GO / HOLD** — Phase 2 (MorphGlass) production feature implementation is **NOT authorized**. None of the six mandatory authorization conditions are fully satisfied on `main` and the owner's physical Mac (`3` conditions `FAIL`, `3` conditions `NOT VERIFIED` on the owner's Mac).

This checklist tracks the exact six-condition authorization gate required before beginning Phase 2 production work, including evidence, exact commit SHAs / CI runs, remaining actions, and responsible parties.

---

## 1. Six-Condition Authorization Summary

| # | Condition | Status | Exact Commit SHA / CI Run | Responsible Party |
| :--- | :--- | :--- | :--- | :--- |
| **1** | PR #3 has been reviewed and merged by the owner | **`FAIL`** | PR `#3` `headRefOid`: `07074579f09522acf1c71a10df8ea2739449f527` (`OPEN`); `origin/main`: `1f5e897` | **Owner** |
| **2** | The merged `main` branch has a successful required CI run | **`FAIL`** | `main` CI run `53015437374` on `1f5e897` (failed/cancelled); PR `#3` CI run `53031446768` (passed) | **Owner** (merge PR `#3`) + **GitHub Actions** |
| **3** | The CI-produced application artifact has been downloaded | **`NOT VERIFIED`** on owner's Mac (`PASS` in agent scratch check) | CI run `53022397594` — artifact `iume-release-50ad606` | **Owner** |
| **4** | Artifact checksums and build metadata have been verified | **`NOT VERIFIED`** on owner's Mac (`PASS` in agent scratch check) | CI run `53022397594` — `SHA256SUMS.txt` & `build-metadata.json` (`iume-release-50ad606`) | **Owner** |
| **5** | All 15 real-Mac acceptance tests have been executed and passed | **`NOT VERIFIED`** | [`../../REAL_MAC_ACCEPTANCE_TESTS.md`](../../REAL_MAC_ACCEPTANCE_TESTS.md) (awaiting owner execution against `iume-release-50ad606`) | **Owner** |
| **6** | The completed acceptance record has been committed and is available on `main` | **`FAIL`** | Not yet committed (`origin/main` at `1f5e897`) | **Owner** |

---

## 2. Detailed Condition Breakdown

### Condition 1 — PR #3 has been reviewed and merged by the owner
- **Status:** **`FAIL`**
- **Evidence:** PR `#3` remains in `OPEN` state and has not been merged into `origin/main`.
- **Exact Commit SHA / CI Run:**
  - PR `#3` head commit (`headRefOid`): `07074579f09522acf1c71a10df8ea2739449f527`
  - Current `origin/main`: `1f5e897`
- **Remaining Action:** Owner must review PR `#3` (`07074579f09522acf1c71a10df8ea2739449f527`) and merge it into `main`.
- **Responsible Party:** **Owner**

### Condition 2 — The merged `main` branch has a successful required CI run
- **Status:** **`FAIL`**
- **Evidence:** The latest CI run on `main` failed/cancelled, while PR `#3` has not yet been merged to trigger a passing post-merge `main` run (although PR `#3`'s own CI run passed).
- **Exact Commit SHA / CI Run:**
  - Latest `main` CI run: `53015437374` on commit `1f5e897` (failed/cancelled)
  - PR `#3` CI run: `53031446768` (passed)
- **Remaining Action:** Merge PR `#3` into `main` so GitHub Actions executes the required CI workflow on the merged `main` commit, then confirm the required CI run completes with status `success`.
- **Responsible Party:** **Owner** (merge PR `#3`) + **GitHub Actions**

### Condition 3 — The CI-produced application artifact has been downloaded
- **Status:** **`NOT VERIFIED`** on owner's Mac (`PASS` in agent scratch check of run `53022397594` `iume-release-50ad606`)
- **Evidence:** An agent scratch check verified downloading `iume-release-50ad606` from CI run `53022397594`, but download onto the owner's physical Mac for local verification and desktop acceptance execution has not been verified.
- **Exact Commit SHA / CI Run:**
  - CI run: `53022397594`
  - Artifact: `iume-release-50ad606` (and, once merged, the corresponding artifact from the merged `main` CI run if re-downloaded from `main`)
- **Remaining Action:** Owner must download the CI-produced application artifact (`iume-release-50ad606` from run `53022397594`, or the post-merge `main` release artifact) onto their Mac.
- **Responsible Party:** **Owner**

### Condition 4 — Artifact checksums and build metadata have been verified
- **Status:** **`NOT VERIFIED`** on owner's Mac (`PASS` in agent scratch check of `SHA256SUMS.txt` & `build-metadata.json` from `53022397594`)
- **Evidence:** An agent scratch check verified `SHA256SUMS.txt` and `build-metadata.json` from CI run `53022397594`, but the owner has not yet independently verified checksum integrity (`shasum -a 256 -c SHA256SUMS.txt`) and provenance metadata (`build-metadata.json`) on their Mac.
- **Exact Commit SHA / CI Run:**
  - CI run: `53022397594` (`iume-release-50ad606`: `SHA256SUMS.txt`, `build-metadata.json`)
- **Remaining Action:** Owner must run `shasum -a 256 -c SHA256SUMS.txt` and inspect `build-metadata.json` on their Mac to confirm all checksums return `OK` and provenance matches the target commit/run before installing `/Applications/Iume.app`.
- **Responsible Party:** **Owner**

### Condition 5 — All 15 real-Mac acceptance tests have been executed and passed
- **Status:** **`NOT VERIFIED`**
- **Evidence:** [`../../REAL_MAC_ACCEPTANCE_TESTS.md`](../../REAL_MAC_ACCEPTANCE_TESTS.md) defines the 15 real-Mac interactive acceptance tests and is awaiting owner execution on physical macOS hardware.
- **Exact Commit SHA / CI Run:**
  - Target artifact / run under test: CI run `53022397594` (`iume-release-50ad606`) / post-merge `main` CI artifact
  - Test specification: [`../../REAL_MAC_ACCEPTANCE_TESTS.md`](../../REAL_MAC_ACCEPTANCE_TESTS.md) (15 tests)
- **Remaining Action:** Owner must install the verified `Iume.app` into `/Applications/Iume.app`, grant Accessibility and Screen Recording permissions, execute all 15 tests in `REAL_MAC_ACCEPTANCE_TESTS.md` on their physical Mac, and confirm every test passes with no blocking regressions.
- **Responsible Party:** **Owner**

### Condition 6 — The completed acceptance record has been committed and is available on `main`
- **Status:** **`FAIL`**
- **Evidence:** No completed real-Mac Acceptance-Test Run Record has been committed to the repository or landed on `main`.
- **Exact Commit SHA / CI Run:**
  - Current `origin/main`: `1f5e897` (completed acceptance record not yet committed)
- **Remaining Action:** Owner must fill out the completed Acceptance-Test Run Record from [`../../REAL_MAC_ACCEPTANCE_TESTS.md`](../../REAL_MAC_ACCEPTANCE_TESTS.md) after executing all 15 tests and commit/merge it so it is available on `main`.
- **Responsible Party:** **Owner**

---

## 3. Authorization Rule

Phase 2 production implementation remains **BLOCKED** until all six conditions above move to **`PASS`** with verifiable evidence on `main` and the owner's physical Mac. See [`./PHASE_2_READINESS.md`](./PHASE_2_READINESS.md) for the step-by-step owner verification procedure.

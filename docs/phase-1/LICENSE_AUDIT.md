# Licence Audit — Phase 1 candidates

**Method.** For every candidate: GitHub `GET /repos/{owner}/{repo}` (`license.spdx_id`, `archived`, `pushed_at`, stars), `GET /repos/{owner}/{repo}/releases/latest` and the branch HEAD SHA were fetched with `gh api` on 2026-12-30/31 and recorded in `experiments/phase1-poc/results/github_candidates.tsv`. Where GitHub reported `NOASSERTION`, the repository's licence file was read directly (DockDoor, ImageMagick, FFmpeg, HandBrake). Model licences were read from the Hugging Face API (`license:` tags). SDK-framework availability facts come from the installed `MacOSX27.sdk` headers. No licence claim below rests on memory alone.

Tags: **[W]** GitHub/HF API or licence file read; **[S]** SDK header; **[V]** verified on this Mac; **[A]** assumption.

**Iume's own licence:** MIT (`LICENSE`, Copyright BvesRoy). Iume currently ships **zero SPM dependencies** and is **not sandboxed** (`Resources/Iume.entitlements`), hardened-runtime style entitlements only. Any GPL/AGPL code linked into Iume would attach copyleft to the whole MIT-licensed binary distribution — the audit therefore separates "embed" from "external CLI / reference only".

---

## 1. Master licence table

| Candidate | Version / commit investigated | Licence (verified) | Redistribution obligations if **embedded/linked** | If **external CLI** or **reference only** |
| :--- | :--- | :--- | :--- | :--- |
| Apple SDK frameworks (Foundation, AppKit, CoreGraphics, Core Image, ImageIO, AVFoundation, PDFKit, Vision, ScreenCaptureKit, EventKit, CoreAudio, IOKit, SQLite via libsqlite3) | macOS SDK 27 (deployment target 14.0) | Apple SDK licence agreement; OS frameworks | None on the app binary (OS provides them) | — |
| SQLite 3 + FTS5 (system `/usr/lib/libsqlite3.dylib`) | 3.54.0 (system, **[V]**) | Public domain | None | — |
| **Tesseract** | `tesseract-ocr/tesseract` 5.5.6 (2026-12-19), HEAD `ede20859cf5d` | **Apache-2.0** | NOTICE / attribution; patent grant | Attribution note only |
| **qpdf** | `qpdf/qpdf` v12.4.4 (2026-12-20), HEAD `f09fc6833a38` | **Apache-2.0** | NOTICE | — |
| **OpenCV** | `opencv/opencv` 5.1.0 (2026-11-06), HEAD `1f6d728c7011` | **Apache-2.0** | NOTICE | — |
| **PDFium** (binaries via bblanchon/pdfium-binaries) | chromium/8244 (2026-12-29), HEAD `7e67df8b932b` | **BSD-3-Clause** (packaging repo MIT) | copyright notice in binary distribution | — |
| **GRDB.swift** | `groue/GRDB.swift` HEAD at 2026-12-11 | **MIT** | attribution | — |
| **SQLite.swift** | `stephencelis/SQLite.swift` 0.18.0 (2026-12-20) | **MIT** | attribution | — |
| **Tesseract training data (`tessdata`)** | `tesseract-ocr/tessdata` 4.1.0 (2021-02-16), HEAD `59bfb6f4a13e` | **Apache-2.0** **[W]** | attribution | — |
| **libvips** | `libvips/libvips` v8.19.0 (2026-11-30), HEAD `a1397bf1a10b` | **LGPL-2.1-only** | dynamic link + relink provision + licence text | — |
| **FFmpeg** | `FFmpeg/FFmpeg` HEAD `cf5d3bd7cd01` (rolling); default build | **LGPL-2.1-or-later** by default; **GPL-2.0-or-later** if `--enable-gpl` (LICENSE.md read) | dynamic link + relink provision + licence text; **avoid `--enable-gpl`** | user-installed separate tool → no obligation on Iume |
| **gpac** | `gpac/gpac` v26.07.0 (2026-07-24) | **LGPL-2.1** | dynamic link + relink | — |
| **ImageMagick** | `ImageMagick/ImageMagick` 7.1.2-39 (2026-12-25) | **ImageMagick Licence** (Apache-like; attribution + licence text; no trademark use) — file read | include licence + attribute ImageMagick Studio LLC | — |
| **MuPDF** | `ArtifexSoftware/mupdf` HEAD `1b9ef91b2496` | **AGPL-3.0** | copyleft on whole linked work; network-copyleft | — |
| **Poppler** | poppler master (GitLab freedesktop; COPYING behind Anubis JS gate) | **GPL-2.0** **[A — see note]** | GPL applies to linked work | `pdftotext` used only for test validation **[V]** |
| **HandBrake** | `HandBrake/HandBrake` 1.12.0 (2026-12-20) | **GPL-2.0** (app; fdk-aac note in licence file) | — (app, not a library) | reference only |
| **Ice** | `jordanbaird/Ice` HEAD `11edd39115f3`, latest release 0.11.12 (2024-10-29) | **GPL-3.0** | copyleft | reference only (behaviour study) |
| **DockDoor** | `ejbills/DockDoor` 1.42.7 (2026-12-22), HEAD `e5cedae95f42` | **GPL-3.0** (licence file read) | copyleft | reference only |
| **AltTab** | `lwouis/alt-tab-macos` v11.12.0 (2026-12-15) | **GPL-3.0** | copyleft | reference only |
| **Hidden Bar** | `dwarvesf/hidden` v1.15.0 (2026-12-27), HEAD `12bfb883f0aa` | **MIT** | attribution | reference; MIT compatible if copied |
| **Stats** | `exelban/stats` v3.1.6 (2026-12-27) | **MIT** | attribution | reference |
| **AirBattery** | `lihaoyun6/AirBattery` 1.6.3 (2025-06-10) | **AGPL-3.0** | copyleft | reference only |
| **SwiftBar / xbar** | 2.1.1 / 2.1.7-beta | MIT | attribution | reference |
| **yabai** | `asmvik/yabai` HEAD at 2026-12-03 | **MIT** | attribution | reference only (not replacing Iume WM) |
| **AeroSpace** | v0.23.0-Beta (2026-12-24) | **MIT** | attribution | reference |
| **KeyboardShortcuts** | `sindresorhus/KeyboardShortcuts` 3.1.0 (2026-09-11), HEAD `772133d9dbe8` | **MIT** | attribution | — |
| **MetalPetal** | HEAD 2024-04-10 | **MIT** | attribution | not recommended (stale) |
| **rembg** | `danielgatis/rembg` v2.0.100 (2026-12-30) | **MIT** (runtime) | Python runtime would have to ship | reference only |
| **U²-Net** | `xuebinqin/U-2-Net` HEAD 2024-06-26 | **Apache-2.0** | NOTICE | — |
| **DIS** | `xuebinqin/DIS` HEAD 2024-09-23 | **Apache-2.0** | NOTICE | — |
| **BiRefNet** | `ZhengPeng7/BiRefNet` HEAD 2026-12-23; HF `license:mit` | **MIT** | attribution | — |
| **BRIA RMBG-1.4** | HF `briaai/RMBG-1.4` (lastModified 2026-11-16, 184,709 downloads) | **Gated non-commercial only** (`bria-rmbg-1.4` on HF) **[W]** | **disqualified for commercial/MIT redistribution without a separate BRIA commercial licence** | — |
| **OCRmyPDF** | `ocrmypdf/OCRmyPDF` v17.16.1 (2026-12-30) | **MPL-2.0** | file-level copyleft | reference only |

**Poppler note.** `https://gitlab.freedesktop.org/poppler/poppler/-/raw/master/COPYING` was served an Anubis JavaScript proof-of-work page instead of the file; poppler's GPL-2.0 licensing is stated in its distro metadata and is well established **[A]**. Poppler is used only as the Homebrew-installed `pdftotext` validation tool in POC06 — not shipped.

---

## 2. Candidate detail cards

Each card records the fields required by the brief. Values marked **[A]** were not measured or verified and are carried into Phase 2.

### 2.1 Native Apple frameworks (Core Image, ImageIO, CoreGraphics, AVFoundation, PDFKit, Vision, ScreenCaptureKit, EventKit, CoreAudio, IOKit, AppKit, Foundation, libsqlite3)

- **Official source:** Apple SDK (`xcrun --show-sdk-path` → `MacOSX27.sdk`); deployment target available from macOS 14.0 unless noted.
- **Version investigated:** SDK 27.0 headers, compiled at `arm64-apple-macos14.0`; behaviour executed on macOS 27.0.1.
- **Licence / obligations:** Apple SDK agreement; frameworks ship with the OS → no redistribution obligation on the app beyond Apple's SDK terms. SQLite: public domain **[V]** (`sqlite3 3.54.0`).
- **Maintenance:** OS framework — maintained by Apple; deprecations only (e.g. `CGWindowListCreateImage` obsoleted 15.0 **[S]**).
- **Supported macOS:** per-API availability verified in headers (cited in `MACOS_API_FEASIBILITY.md`).
- **Apple Silicon:** native; all POCs ran on arm64.
- **Swift interop:** first class (Swift 6.4.2 toolchain compiled all POCs).
- **Dependencies:** none.
- **Packaging:** none beyond Info.plist privacy keys for EventKit; Screen Recording permission is TCC-granted.
- **Performance/memory:** POC numbers: OCR 177 ms warm, mask 12–20 ms, AVExport 3–94 ms, FTS5 0.02 ms; Vision accurate first-call 28.8 s cold **[P]**.
- **Security:** on-device, no network; Vision/PDFKit processing happens in-process **[A — no network calls in POCs confirmed]**.
- **Known limitations:** availability gates for macOS 26 APIs (`NSGlassEffectView`, `glassEffect`); `CGWindowListCreateImage` unavailable at target 15; Vision OCR 33 languages; foreground mask returns nothing without a salient subject; PDFKit has no redaction API.
- **Evidence:** SDK headers, POC results, compile checks.

### 2.2 Tesseract 5.5.6 (Apache-2.0)

- **Repo:** https://github.com/tesseract-ocr/tesseract — v5.5.6 (2026-12-19), HEAD `ede20859cf5d`. 78,174 stars, not archived, pushed 2026-12-29 **[W]**.
- **Licence:** Apache-2.0 — attribution/NOTICE; patent grant; compatible with MIT distribution **[W]**.
- **macOS / Apple Silicon:** builds on arm64 via Homebrew (installed 5.5.x on this Mac **[V]**); upstream supports macOS.
- **Swift interop:** C++ library (C API `tessbaseapi.h`) → needs a bridging target; or use the CLI.
- **Dependencies:** leptonica, libtiff/libpng/libjpeg; traineddata files per language (external data, ~ 10–15 MB each **[A]**).
- **Packaging:** Homebrew installs `/opt/homebrew/bin/tesseract` + dylibs; static embed requires manual bundling + rpath.
- **Performance/memory:** POC: 201 ms CLI for the test image (vs Vision 177 ms) — CLI startup included **[P]**; memory higher than Vision for large images **[A]**.
- **Security:** local processing; parsing historical C++ file formats — keep to images only.
- **Limitations:** accuracy lower than Vision on the synthetic test (same 6/6 tokens, char count 193); needs bundled data; more moving parts.
- **Evidence:** POC04; GitHub API **[W]**.

### 2.3 SQLite FTS5 (system libsqlite3)

- **Source:** `/usr/lib/libsqlite3.dylib`, version 3.54.0 (system) **[V]**.
- **Licence:** public domain — no obligations.
- **macOS / ARM:** shipped by macOS since 10.x; `CREATE VIRTUAL TABLE … USING fts5` verified on this Mac **[V]**.
- **Swift interop:** `import SQLite3` C API (no dependency).
- **Performance:** POC04: FTS5 create/insert/query 0.02–0.24 ms; DB 24 KB for 3 documents **[P]**.
- **Limitations:** FTS5 tokenizes punctuation (`2026-0042` → tokens `2026` `0042`, so a query for the hyphenated string needs quoted phrase) — design the query builder accordingly **[P]**.
- **Evidence:** POC04.

### 2.4 Tesseract note on alternatives: OCRmyPDF 17.16.1 (MPL-2.0)

- Python application (not a library for Swift); MPL-2.0 file-level copyleft; would require bundling Python + OCRmyPDF — too heavy for Iume's zero-dependency posture. Reference only **[W]**.

### 2.5 PDFium (BSD-3-Clause)

- **Repo:** https://github.com/bblanchon/pdfium-binaries — chromium/8244 (2026-12-29) **[W]**; upstream PDFium is BSD-3-Clause.
- **License:** permissive; attribution in binary distribution.
- **Packaging:** ships as `.dylib`/`.xcframework`; adds ~ tens of MB **[A]**; C++ ABI wrappers; no Swift-native API.
- **Limitations:** no high-level redaction API; would only replace PDFKit's rendering/text extraction (quality/fidelity) — not needed for Phase 2.
- **Verdict:** fallback renderer/extractor.

### 2.6 qpdf 12.4.4 (Apache-2.0)

- Structural PDF tool (linearize, decrypt, merge, JSON inspect); **no redaction feature**; C++ library + CLI. Not needed for v1 **[A]**. Apache-2.0 compatible.

### 2.7 MuPDF (AGPL-3.0)

- Real redaction engine (`pdf_apply_redactions`) — the only permissive-*ish* option for true content-stream redaction, but **AGPL-3.0** makes the combined Iume binary AGPL **[W]**. Escape hatch only (owner decision D-04).

### 2.8 FFmpeg (LGPL-2.1+ / GPL-2.0+)

- **Repo:** https://github.com/FFmpeg/FFmpeg — HEAD `cf5d3bd7cd01`, rolling releases; 71,235 stars, active **[W]**.
- **Licence:** LGPL-2.1-or-later default build; some files MIT/BSD; **GPL-2.0+ only if `--enable-gpl`** (LICENSE.md read) **[W]**.
- **Obligations if embedded:** dynamic linking + provide relink ability for LGPL; NOTICE/licence. A statically linked LGPL build requires providing object files or relinkable form — a distribution burden Iume would rather avoid.
- **Packaging:** Homebrew installs `/opt/homebrew/bin/ffmpeg` (present on this Mac **[V**]) — treat as *user-installed external CLI* optional slot.
- **Performance:** POC05: 317–382 ms for a 1.5 s 960×540 H.264 transcode, 93.8 KB, validated by ffprobe **[P]**.
- **Limitations:** codec coverage (full set incl. AV1/VP9/ProRes variants) exceeds AVFoundation; CLI parsing/quoting risks (pass arguments as arrays, never a shell string).

### 2.9 avconvert (system CLI, `/usr/bin/avconvert`)

- Part of macOS; man page verified; presets only (`PresetHEVC1920x1080` etc.); supports `--start/--duration/--progress`.
- Licence: Apple system tool (no redistribution obligation).
- POC05: 2.0–2.1 s for 1.5 s clip (process launch dominates) **[P]**; no codec choice beyond presets; no resize upscale beyond source.

### 2.10 libvips 8.19.0 (LGPL-2.1-only)

- **Repo:** https://github.com/libvips/libvips — v8.19.0 (2026-11-30), HEAD `a1397bf1a10b`; 11,930 stars; active **[W]**.
- **Licence:** LGPL-2.1-only — dynamic link + relink provision + licence text.
- **Dependencies:** glib, gobject, expat, lcms2, libpng/jpeg/webp/tiff, etc. (Homebrew brings ~30 kegs **[A]**); needs a SwiftPM system-library/C shim target; universal build complexity; **adds C dependencies to a zero-dependency package**.
- **Performance:** excellent for large-image batch/resize **[A]**; not measured.
- **Verdict:** fallback only.

### 2.11 ImageMagick 7.1.2-39 (ImageMagick Licence)

- **Repo:** https://github.com/ImageMagick/ImageMagick — 7.1.2-39 (2026-12-25) **[W]**.
- **Licence:** ImageMagick Licence — Apache-2.0-like: attribution to ImageMagick Studio LLC, include licence, no trademark endorsement **[W]**.
- **Packaging:** C library with many delegates; CLI `magick` not installed on this Mac (Homebrew) **[V: `which magick` empty]**.
- **Verdict:** fallback CLI; permissive but heavier than CoreImage.

### 2.12 OpenCV 5.1.0 (Apache-2.0)

- Huge C++ library; not needed for the listed operations (crop/resize/convert/blur/collage are CoreImage-native). Apache-2.0 OK. **[W]**. Verdict: not needed.

### 2.13 MetalPetal (MIT)

- GPU image processing; MIT; **last push 2024-04-10** — stale; Swift 5.1 tools. Not recommended **[W]**.

### 2.14 GRDB.swift 7 (MIT) / SQLite.swift 0.18 (MIT)

- **GRDB:** https://github.com/groue/GRDB.swift — HEAD 2026-12-11; 8,797 stars; MIT; `swift-tools-version:6.1`, `.macOS(.v10_15)` **[W]**.
- **SQLite.swift:** https://github.com/stephencelis/SQLite.swift — 0.18.0 (2026-12-20); MIT; tools 6.1; `.macOS(.v12)` **[W]**.
- **Integration:** both are SwiftPM packages → adds the first external dependency to `Package.swift`, and **requires bumping Iume's tools version from 6.0 to 6.1** (CI currently selects Xcode 16 / Swift 6.0) **[S]**.
- **Verdict:** optional only; system SQLite C API is used instead.

### 2.15 AltTab / DockDoor / Ice (GPL-3.0 — reference only)

- AltTab: v11.12.0 (2026-12-15), 16,714 stars. DockDoor: 1.42.7 (2026-12-22), 6,749 stars, GPL-3.0 licence file read. Ice: 30,306 stars; main branch pushed 2026-10-06, latest release 0.11.12 (2024-10-29) — activity is ahead of releases; macOS 14+ badge in README **[W]**.
- Their code is GPL-3.0; used to study behaviour (AX on Dock, window previews via ScreenCaptureKit, menu bar approaches), **no code copied**.
- Note: DockDoor's README states it needs Accessibility (and Screen Recording for live previews); Ice uses ScreenCaptureKit for menu-bar item capture **[A — inferred from README/feature list]**.

### 2.16 Hidden Bar 1.15.0 (MIT)

- https://github.com/dwarvesf/hidden — v1.15.0 (2026-12-27), 16,015 stars, MIT, active **[W]**.
- Its `LegacyLengthEngine` hides items by inflating its own separator `NSStatusItem.length` (public API; "macOS <= 26 reflows around any length"). On macOS 27 a **private** native-visibility bridge is used (`HBNativeVisibilityActivate`, private entitlement; App Store sandboxed build cannot) **[W]**.
- `docs/macos27-known-limits.md` documents macOS 27 behaviour (system items hidden anyway; apps outside `/Applications` ignored; clock click workaround) **[W]**.
- MIT — compatible with Iume if any snippet were reused (attribution); Phase 2 recommends independent implementation of the public length trick.

### 2.17 Stats 3.1.6 (MIT) and AirBattery 1.6.3 (AGPL-3.0)

- Stats: MIT; macOS 12+; menu-bar system monitor (battery, sensors, multiple time-zone clock, Bluetooth devices) — behaviour reference for battery/world clock **[W]**.
- AirBattery: AGPL-3.0; uses a "Nearbility Engine" for device battery discovery **[W]** — evidence that AirPods battery is not exposed via public APIs; reference only.

### 2.18 yabai (MIT) / AeroSpace (MIT)

- Both are window managers; the brief explicitly says do not replace Iume's window manager with them. Reference only. yabai uses private APIs + scripting addition (SIP considerations) — not a model to copy given the "no private APIs" constraint **[A]**. AeroSpace is accessibility-based (MIT) — read-only reference.

### 2.19 rembg / U²-Net / BiRefNet / DIS / BRIA RMBG-1.4 (models)

- rembg 2.0.100 (MIT, Python) — not embeddable; reference only **[W]**.
- U²-Net (Apache-2.0), DIS (Apache-2.0) — both last pushed 2024 **[W]**; need CoreML conversion (neither repo ships a maintained CoreML model in the verified metadata).
- BiRefNet (MIT, active 2026-12-23; Hugging Face licence `mit`) — preferred optional CoreML model slot **[W]**.
- BRIA RMBG-1.4 — Hugging Face `bria-rmbg-1.4` gated licence (`extra_gated_description`: source-available for **non-commercial use only**, 184,709 downloads) — **disqualified for commercial/MIT redistribution** without a separate BRIA commercial licence **[W]**.

### 2.20 KeyboardShortcuts 3.1.0 (MIT)

- **Repo:** https://github.com/sindresorhus/KeyboardShortcuts — 3.1.0 (2026-09-11), HEAD `772133d9dbe8`; 2,751 stars, active **[W]**.
- **Licence:** MIT — attribution only; compatible with Iume's MIT distribution **[W]**.
- **Verdict:** optional global-hotkey SPM package (evaluated in `TECHNOLOGY_COMPARISON.md` §13); deferred in v1 to preserve Iume's zero-dependency posture.

---

## 3. Compatibility with Iume's MIT distribution

| Action | Licence consequence | Verdict |
| :--- | :--- | :--- |
| Link Apple frameworks + system SQLite | none | ✅ Recommended |
| Embed Tesseract (Apache-2.0) for extra OCR languages | attribution/NOTICE only | ✅ Allowed (optional) |
| Embed PDFium (BSD-3) | notice in binary | ✅ Allowed (optional) |
| Embed GRDB / SQLite.swift / Hidden Bar / KeyboardShortcuts (MIT) | attribution | ✅ Allowed (optional) |
| Dynamically link libvips / FFmpeg / gpac (LGPL) | relink provision + licence text; must keep libraries replaceable | ⚠️ Allowed but adds packaging work — avoid in v1 |
| Embed FFmpeg with `--enable-gpl` / HandBrake (GPL-2.0) | GPL obligations on the combined distribution | ⚠️ Avoid |
| Link Ice / DockDoor / AltTab code (GPL-3.0) | whole work GPL-3.0 | ⚠️ Reference only |
| Link MuPDF / AirBattery (AGPL-3.0) | AGPL on whole work | ⚠️ Only if required (D-04) |
| Ship BRIA RMBG-1.4 model | `bria-rmbg-1.4` gated non-commercial only | ❌ Disqualified for commercial/MIT redistribution without a separate BRIA commercial licence |
| Run user-installed `ffmpeg`, `tesseract`, `pdftotext` as CLIs | no obligation on Iume (separate program) | ✅ Allowed (optional slots / tests) |

**Audit conclusion:** the Phase 1 recommended stack introduces **no licence obligations** to Iume (Apple frameworks + public-domain SQLite). Optional slots are either permissive (Apache-2.0/MIT/BSD-3) or external tools. Disqualifying-for-v1: GPL/AGPL embedding and the non-commercial BRIA RMBG-1.4 model licence (without a separate commercial licence).

#!/bin/bash
# Collects verified GitHub metadata for every open-source candidate under evaluation.
OUT="results/github_candidates.tsv"
echo -e "repo\tstars\tlicense\tarchived\tpushed_at\tdefault_branch\tlatest_release\trelease_date\thead_sha" > "$OUT"
REPOS="libvips/libvips ImageMagick/ImageMagick opencv/opencv MetalPetal/MetalPetal FFmpeg/FFmpeg HandBrake/HandBrake gpac/gpac qpdf/qpdf bblanchon/pdfium-binaries ArtifexSoftware/mupdf freedesktop/poppler tesseract-ocr/tesseract ocrmypdf/OCRmyPDF garnele007/SwiftOCR grdb/GRDB.swift stephencelis/SQLite.swift danielgatis/rembg xuebinqin/U-2-Net ZhengPeng7/BiRefNet xuebinqin/DIS lwouis/alt-tab-macos ejbills/DockDoor jordanbaird/Ice dwarvesf/hidden exelban/stats lihaoyun6/AirBattery FelixKratz/yabai nikitabobko/AeroSpace swiftbar/SwiftBar matryer/xbar sindresorhus/Defaults"
for r in $REPOS; do
  meta=$(gh api "repos/$r" --jq '[.stargazers_count, (.license.spdx_id // "NONE"), .archived, .pushed_at, .default_branch] | @tsv' 2>/dev/null) || { echo -e "$r\tNOT_FOUND" >> "$OUT"; continue; }
  branch=$(echo "$meta" | cut -f5)
  rel=$(gh api "repos/$r/releases/latest" --jq '[.tag_name, .published_at] | @tsv' 2>/dev/null) || rel="no-release"
  sha=$(gh api "repos/$r/commits/$branch" --jq '.sha[0:12]' 2>/dev/null) || sha="?"
  echo -e "$r\t$meta\t$rel\t$sha" >> "$OUT"
  sleep 0.1
done
cat "$OUT"

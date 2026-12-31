#!/bin/bash
# Phase 1 proof-of-concept runner.
# Compiles every POC against the project's deployment target (macOS 14.0) and runs it.
# Must be run from a GUI session (unconfined) so CoreGraphics/AppKit can talk to WindowServer.
set -u
cd "$(dirname "$0")"
ROOT="$(pwd)"
BUILD="$ROOT/build"
RESULTS="$ROOT/results"
mkdir -p "$BUILD" "$RESULTS"

SWIFTC_FLAGS=(-O -swift-version 5 -target arm64-apple-macos14.0)
passed=0; failed=0
declare -a SUMMARY

compile() {
  local src="$1" out="$2"
  echo "== compiling $src"
  if swiftc "${SWIFTC_FLAGS[@]}" "$src" -o "$out" 2> "$BUILD/$(basename "$src" .swift).build.log"; then
    echo "   ok"
  else
    echo "   COMPILE FAILED (see $BUILD/$(basename "$src" .swift).build.log)"
    head -30 "$BUILD/$(basename "$src" .swift).build.log"
    return 1
  fi
}

run_poc() {
  local name="$1" bin="$2"; shift 2
  echo "== running $name"
  if "$bin" "$@" > "$BUILD/$name.stdout" 2> "$BUILD/$name.stderr"; then
    passed=$((passed+1)); SUMMARY+=("PASS  $name")
  else
    failed=$((failed+1)); SUMMARY+=("FAIL  $name (exit $?)")
  fi
  tail -3 "$BUILD/$name.stdout" | sed 's/^/   /'
}

# --- POC 01 window enumeration & activation ---
compile pocs/poc01_window_enumeration.swift "$BUILD/poc01" && run_poc poc01 "$BUILD/poc01"

# --- POC 02 file delivery (needs helper app bundle) ---
if compile pocs/poc02_helper_app.swift "$BUILD/POC02Helper"; then
  APP="$BUILD/POC02Helper.app"
  rm -rf "$APP"; mkdir -p "$APP/Contents/MacOS"
  cp "$BUILD/POC02Helper" "$APP/Contents/MacOS/POC02Helper"
  cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleIdentifier</key><string>com.iume.poc02helper</string>
  <key>CFBundleExecutable</key><string>POC02Helper</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleName</key><string>POC02Helper</string>
  <key>CFBundleShortVersionString</key><string>1.0</string>
  <key>NSPrincipalClass</key><string>NSApplication</string>
  <key>LSUIElement</key><true/>
  <key>CFBundleDocumentTypes</key><array><dict>
    <key>CFBundleTypeName</key><string>Any</string>
    <key>CFBundleTypeRole</key><string>Viewer</string>
    <key>LSItemContentTypes</key><array><string>public.data</string><string>public.text</string></array>
  </dict></array>
</dict></plist>
PLIST
  compile pocs/poc02_file_delivery.swift "$BUILD/poc02" && run_poc poc02 "$BUILD/poc02" "$BUILD"
fi

# --- POC 03 folder hover navigation ---
compile pocs/poc03_folder_navigation.swift "$BUILD/poc03" && run_poc poc03 "$BUILD/poc03"

# --- POC 04 OCR + search ---
compile pocs/poc04_ocr_search.swift "$BUILD/poc04" && run_poc poc04 "$BUILD/poc04"

# --- POC 05 video ---
compile pocs/poc05_video.swift "$BUILD/poc05" && run_poc poc05 "$BUILD/poc05"

# --- POC 06 PDF redaction ---
compile pocs/poc06_pdf_redaction.swift "$BUILD/poc06" && run_poc poc06 "$BUILD/poc06"

# --- POC 07 menu bar ---
compile pocs/poc07_menu_bar.swift "$BUILD/poc07" && run_poc poc07 "$BUILD/poc07"

# --- POC 08 background removal ---
IMG1="/System/Library/Templates/Data/Library/Application Support/Apple/Photos/Print Products/Previews/Picture_Book_Photos_OSX_Preview.pppreview/Contents/Resources/PictureBook2015_3DD363EC-7133-4BB3-A30B-4044D53F5144.png"
IMG2="/System/Library/Desktop Pictures/.thumbnails/Big Sur Coastline.heic"
if compile pocs/poc08_background_removal.swift "$BUILD/poc08"; then
  if [ -f "$IMG1" ]; then IMG1ARG=("$IMG1"); else IMG1ARG=(); fi
  if [ -f "$IMG2" ]; then IMG2ARG=("$IMG2"); else IMG2ARG=(); fi
  run_poc poc08 "$BUILD/poc08" "${IMG1ARG[@]}" "${IMG2ARG[@]}"
fi

# --- POC 08b foreground scan over the system sample photos + a synthetic subject ---
if compile pocs/poc08b_foreground_scan.swift "$BUILD/poc08b"; then
  PREVIEW_DIR="/System/Library/Templates/Data/Library/Application Support/Apple/Photos/Print Products/Previews/Picture_Book_Photos_OSX_Preview.pppreview/Contents/Resources"
  SCAN_ARGS=()
  for f in "$PREVIEW_DIR"/PictureBook2015_*.png "$PREVIEW_DIR"/PictureBook2015Square_*.png; do [ -f "$f" ] && SCAN_ARGS+=("$f"); done
  run_poc poc08b "$BUILD/poc08b" "${SCAN_ARGS[@]}"
fi

# --- POC 09 file safety ---
compile pocs/poc09_file_safety.swift "$BUILD/poc09" && run_poc poc09 "$BUILD/poc09"

# --- POC 10 trigger monitor ---
compile pocs/poc10_trigger_monitor.swift "$BUILD/poc10" && run_poc poc10 "$BUILD/poc10"

echo
echo "================ SUMMARY ================"
for s in "${SUMMARY[@]}"; do echo "$s"; done
echo "passed=$passed failed=$failed"
{
  echo "# POC run summary — $(date -u +%Y-%m-%dT%H:%M:%SZ)"
  echo "host: macOS $(sw_vers -productVersion) ($(uname -m)), swift $(swift --version 2>&1 | head -1)"
  echo "compiled against deployment target: arm64-apple-macos14.0"
  echo
  for s in "${SUMMARY[@]}"; do echo "$s"; done
  echo "passed=$passed failed=$failed"
} > "$RESULTS/run_summary.txt"

#!/usr/bin/env bash
set -euo pipefail

PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$PROJECT_ROOT"

CONFIG="release"
SKIP_BUILD=false
OUTPUT_DIR=""
TEST_REPORT=""

usage() {
    cat <<'EOF'
Usage: scripts/package-ci.sh [options]

Options:
  --config <debug|release>   Build configuration (default: release)
  --skip-build               Skip Rust and Swift build steps
  --output-dir <dir>         Output directory (default: dist/<config>)
  --test-report <path>       Optional test report file to include in output
  -h, --help                 Show this help message
EOF
}

while [ "$#" -gt 0 ]; do
    case "$1" in
        --config)
            if [ "$#" -lt 2 ]; then
                echo "ERROR: --config requires an argument (debug or release)." >&2
                exit 1
            fi
            CONFIG="$2"
            shift 2
            ;;
        --skip-build)
            SKIP_BUILD=true
            shift
            ;;
        --output-dir)
            if [ "$#" -lt 2 ]; then
                echo "ERROR: --output-dir requires a directory path." >&2
                exit 1
            fi
            OUTPUT_DIR="$2"
            shift 2
            ;;
        --test-report)
            if [ "$#" -lt 2 ]; then
                echo "ERROR: --test-report requires a file path." >&2
                exit 1
            fi
            TEST_REPORT="$2"
            shift 2
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            echo "ERROR: Unknown option: $1" >&2
            usage >&2
            exit 1
            ;;
    esac
done

case "$CONFIG" in
    debug|release)
        ;;
    *)
        echo "ERROR: Invalid --config '$CONFIG'. Must be 'debug' or 'release'." >&2
        exit 1
        ;;
esac

if [ -z "$OUTPUT_DIR" ]; then
    OUTPUT_DIR="$PROJECT_ROOT/dist/$CONFIG"
elif [[ "$OUTPUT_DIR" != /* ]]; then
    OUTPUT_DIR="$PROJECT_ROOT/$OUTPUT_DIR"
fi

if [ -n "$TEST_REPORT" ]; then
    if [[ "$TEST_REPORT" != /* ]]; then
        TEST_REPORT="$PROJECT_ROOT/$TEST_REPORT"
    fi
    if [ ! -f "$TEST_REPORT" ]; then
        echo "ERROR: Test report not found: $TEST_REPORT" >&2
        exit 1
    fi
fi

if [ "$SKIP_BUILD" = false ]; then
    echo "=== Building Rust Engine ==="
    ./scripts/build-rust.sh

    echo "=== Building Iume ($CONFIG) ==="
    swift build --disable-sandbox -c "$CONFIG"
fi

BIN_PATH="$PROJECT_ROOT/.build/$CONFIG/Iume"
if [ ! -f "$BIN_PATH" ] || [ ! -x "$BIN_PATH" ]; then
    echo "ERROR: Expected executable not found at $BIN_PATH" >&2
    exit 1
fi

echo "=== Verifying Dynamic Library Dependencies ==="
OTOOL_OUTPUT="$(otool -L "$BIN_PATH")"
DANGLING_REFS="$(printf '%s\n' "$OTOOL_OUTPUT" | tail -n +2 | grep -E '(\.build|crates/iume_engine/target)' || true)"
if [ -n "$DANGLING_REFS" ]; then
    echo "ERROR: Binary contains dangling references to .build or crates/iume_engine/target:" >&2
    printf '%s\n' "$DANGLING_REFS" >&2
    exit 1
fi

APP_NAME="Iume.app"
BUNDLE_DIR="$PROJECT_ROOT/.build/bundle-$CONFIG"
APP_DIR="$BUNDLE_DIR/$APP_NAME"
CONTENTS_DIR="$APP_DIR/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"

echo "=== Creating macOS App Bundle ($APP_DIR) ==="
rm -rf "$APP_DIR"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"

cp "$BIN_PATH" "$MACOS_DIR/Iume"
chmod +x "$MACOS_DIR/Iume"

cp "$PROJECT_ROOT/Resources/Info.plist" "$CONTENTS_DIR/Info.plist"

if [ -f "$PROJECT_ROOT/Resources/AppIcon.icns" ]; then
    cp "$PROJECT_ROOT/Resources/AppIcon.icns" "$RESOURCES_DIR/AppIcon.icns"
fi

printf 'APPL????' > "$CONTENTS_DIR/PkgInfo"

ENTITLEMENTS_PATH="$PROJECT_ROOT/Resources/Iume.entitlements"
if [ ! -f "$ENTITLEMENTS_PATH" ]; then
    echo "ERROR: Missing entitlements file at $ENTITLEMENTS_PATH" >&2
    exit 1
fi

echo "=== Code Signing ==="
xattr -cr "$APP_DIR"

# Look for a Developer ID Application identity without printing certificate details or credentials.
SIGN_IDENTITY="$(security find-identity -v -p codesigning 2>/dev/null | awk -F'"' '/Developer ID Application/ {print $2; exit}' || true)"

if [ -n "$SIGN_IDENTITY" ]; then
    SIGNING_MODE="developer-id"
    codesign --force --options runtime --entitlements "$ENTITLEMENTS_PATH" --sign "$SIGN_IDENTITY" "$APP_DIR"
else
    SIGNING_MODE="ad-hoc-ci"
    codesign --force --options runtime --entitlements "$ENTITLEMENTS_PATH" --sign - "$APP_DIR"
fi
unset SIGN_IDENTITY
NOTARIZED=false

echo "=== Verifying Code Signature ($SIGNING_MODE) ==="
codesign --verify --deep --strict "$APP_DIR"

echo "=== Verifying Packaged Bundle Structure & Launch Smoke Test ==="
plutil -lint "$CONTENTS_DIR/Info.plist"
file "$MACOS_DIR/Iume" | grep -q "Mach-O"

SMOKE_LOG="$(mktemp)"
"$MACOS_DIR/Iume" >"$SMOKE_LOG" 2>&1 &
SMOKE_PID=$!
sleep 2
if kill -0 "$SMOKE_PID" 2>/dev/null; then
    kill "$SMOKE_PID" 2>/dev/null || true
    wait "$SMOKE_PID" 2>/dev/null || true
    echo "Launch smoke test: process stayed alive for 2s."
else
    wait "$SMOKE_PID" 2>/dev/null || true
    echo "Launch smoke test: process exited within 2s (expected on headless runner without WindowServer)."
fi
if grep -qE "^dyld(\[.*\])?:" "$SMOKE_LOG"; then
    echo "ERROR: Dynamic linker failure during launch smoke test:" >&2
    cat "$SMOKE_LOG" >&2
    rm -f "$SMOKE_LOG"
    exit 1
fi
rm -f "$SMOKE_LOG"

echo "=== Packaging CI Artifacts ==="
mkdir -p "$OUTPUT_DIR"
OUTPUT_DIR_ABS="$(cd "$OUTPUT_DIR" && pwd)"

if [ "$CONFIG" = "release" ]; then
    ZIP_NAME="Iume.app.zip"
else
    ZIP_NAME="Iume-${CONFIG}.app.zip"
fi
ZIP_PATH="$OUTPUT_DIR_ABS/$ZIP_NAME"
rm -f "$ZIP_PATH"
(cd "$BUNDLE_DIR" && zip -r -y -q "$ZIP_PATH" "$APP_NAME")

REPORT_BASENAME=""
if [ -n "$TEST_REPORT" ]; then
    REPORT_BASENAME="$(basename "$TEST_REPORT")"
    TEST_REPORT_ABS="$(cd "$(dirname "$TEST_REPORT")" && pwd)/$REPORT_BASENAME"
    DEST_REPORT="$OUTPUT_DIR_ABS/$REPORT_BASENAME"
    if [ "$TEST_REPORT_ABS" != "$DEST_REPORT" ]; then
        cp "$TEST_REPORT_ABS" "$DEST_REPORT"
    fi
fi

COMMIT_SHA="$(git rev-parse HEAD 2>/dev/null || echo "unknown")"
BRANCH="$(git rev-parse --abbrev-ref HEAD 2>/dev/null || echo "unknown")"
MACOS_VERSION="$(sw_vers -productVersion 2>/dev/null || echo "unknown")"
XCODE_VERSION="$(xcodebuild -version 2>/dev/null | tr '\n' ' ' | sed 's/  */ /g; s/ $//' || true)"
if [ -z "$XCODE_VERSION" ]; then
    XCODE_VERSION="unavailable"
fi
SWIFT_VERSION="$(swift --version 2>/dev/null | head -n 1 || echo "unknown")"
SDK_VERSION="$(xcrun --show-sdk-version 2>/dev/null || echo "unknown")"
BUILT_AT_UTC="$(date -u +"%Y-%m-%dT%H:%M:%SZ")"

METADATA_PATH="$OUTPUT_DIR_ABS/build-metadata.json"
if command -v python3 >/dev/null 2>&1; then
    META_COMMIT_SHA="$COMMIT_SHA" \
    META_BRANCH="$BRANCH" \
    META_CONFIG="$CONFIG" \
    META_MACOS_VERSION="$MACOS_VERSION" \
    META_XCODE_VERSION="$XCODE_VERSION" \
    META_SWIFT_VERSION="$SWIFT_VERSION" \
    META_SDK_VERSION="$SDK_VERSION" \
    META_SIGNING_MODE="$SIGNING_MODE" \
    META_NOTARIZED="$NOTARIZED" \
    META_BUILT_AT_UTC="$BUILT_AT_UTC" \
    META_OUT="$METADATA_PATH" \
    python3 - <<'PY'
import json
import os

payload = {
    "commit_sha": os.environ["META_COMMIT_SHA"],
    "branch": os.environ["META_BRANCH"],
    "config": os.environ["META_CONFIG"],
    "macos_version": os.environ["META_MACOS_VERSION"],
    "xcode_version": os.environ["META_XCODE_VERSION"],
    "swift_version": os.environ["META_SWIFT_VERSION"],
    "sdk_version": os.environ["META_SDK_VERSION"],
    "signing_mode": os.environ["META_SIGNING_MODE"],
    "notarized": os.environ["META_NOTARIZED"].lower() == "true",
    "built_at_utc": os.environ["META_BUILT_AT_UTC"],
}

with open(os.environ["META_OUT"], "w", encoding="utf-8") as f:
    json.dump(payload, f, indent=2)
    f.write("\n")
PY
else
    json_escape() {
        printf '%s' "$1" | sed 's/\\/\\\\/g; s/"/\\"/g'
    }
    cat > "$METADATA_PATH" <<EOF
{
  "commit_sha": "$(json_escape "$COMMIT_SHA")",
  "branch": "$(json_escape "$BRANCH")",
  "config": "$(json_escape "$CONFIG")",
  "macos_version": "$(json_escape "$MACOS_VERSION")",
  "xcode_version": "$(json_escape "$XCODE_VERSION")",
  "swift_version": "$(json_escape "$SWIFT_VERSION")",
  "sdk_version": "$(json_escape "$SDK_VERSION")",
  "signing_mode": "$(json_escape "$SIGNING_MODE")",
  "notarized": false,
  "built_at_utc": "$(json_escape "$BUILT_AT_UTC")"
}
EOF
fi

CHECKSUM_PATH="$OUTPUT_DIR_ABS/SHA256SUMS.txt"
rm -f "$CHECKSUM_PATH"
(
    cd "$OUTPUT_DIR_ABS"
    ARTIFACTS_TO_HASH=("$ZIP_NAME" "build-metadata.json")
    if [ -n "$REPORT_BASENAME" ]; then
        ARTIFACTS_TO_HASH+=("$REPORT_BASENAME")
    fi
    shasum -a 256 "${ARTIFACTS_TO_HASH[@]}" > SHA256SUMS.txt
)

echo "=========================================================="
echo " CI Packaging complete"
echo " Config:       $CONFIG"
echo " Signing Mode: $SIGNING_MODE (notarized=$NOTARIZED)"
echo " App Bundle:   $APP_DIR"
echo " Archive:      $ZIP_PATH"
echo " Metadata:     $METADATA_PATH"
echo " Checksums:    $CHECKSUM_PATH"
echo "=========================================================="

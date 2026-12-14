#!/usr/bin/env bash
# PDF-KHORA (ALKHORA's fork of PdfCraft): build this checkout and install it as a Mac app.
#
#   packaging/macos/install-khora.sh [DEST]      DEST defaults to /Applications
#
# A fork-only file, so merges from upstream never touch it. It builds for this Mac only, signs
# ad hoc (fine on the Mac that built it; other Macs' Gatekeeper will refuse it) and gives the app
# its own bundle id, so it sits beside an official PdfCraft.app without the two being confused.
set -euo pipefail
# shellcheck source=../env.sh
. "$(dirname "${BASH_SOURCE[0]}")/../env.sh"
HERE="$ROOT/packaging/macos"
NAME="PDF-KHORA"
BUNDLE_ID="com.alkhora.pdfkhora"
DEST="${1:-/Applications}"
if [[ ! -w "$DEST" ]]; then
  DEST="$HOME/Applications"
  mkdir -p "$DEST"
fi

# Keep in sync with LSMinimumSystemVersion in Info.plist.in.
export MACOSX_DEPLOYMENT_TARGET=11.0
echo "==> building $NAME $VERSION"
(cd "$ROOT" && cargo build --release --locked -p pdfcraft -p pdfcraft-cli)

WORK="$CARGO_TARGET_DIR/khora-app"
APP="$WORK/$NAME.app"
rm -rf "$WORK"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
# The executable carries the display name (macOS shows it as the process name); the icon keeps
# upstream's file name (CFBundleIconFile).
cp "$CARGO_TARGET_DIR/release/pdfcraft" "$APP/Contents/MacOS/$NAME"
cp "$CARGO_TARGET_DIR/release/pdfcraft-cli" "$APP/Contents/MacOS/pdfcraft-cli"
cp "$ROOT/assets/app-icon/pdfcraft.icns" "$APP/Contents/Resources/PdfCraft.icns"
cp "$ROOT/NOTICE" "$APP/Contents/Resources/NOTICE"
cp "$HERE/Credits.rtf" "$APP/Contents/Resources/Credits.rtf"
copy_docs "$APP/Contents/Resources"
# OCR models, when `cargo xtask models` has fetched them into assets/models.
if [[ -d "$ROOT/assets/models" ]]; then
  cp -R "$ROOT/assets/models" "$APP/Contents/Resources/models"
else
  warn "no assets/models: Scan & OCR needs them (run: cargo xtask models, then this script again)"
fi
sed -e "s/@VERSION@/$VERSION/g" -e "s/@SHORT_VERSION@/${VERSION%%-*}/g" \
  -e "s/@BUILD_SHA@/${PDFCRAFT_BUILD_SHA:-unknown}/g" \
  -e "s/ai\.storyteller\.pdfcraft/$BUNDLE_ID/g" \
  "$HERE/Info.plist.in" >"$APP/Contents/Info.plist"
plutil -replace CFBundleExecutable -string "$NAME" "$APP/Contents/Info.plist"
plutil -lint "$APP/Contents/Info.plist"
printf 'APPL????' >"$APP/Contents/PkgInfo"

# Ad-hoc signatures, inside-out.
codesign --force --sign - --timestamp=none --identifier "$BUNDLE_ID-cli" "$APP/Contents/MacOS/pdfcraft-cli"
codesign --force --sign - --timestamp=none "$APP/Contents/MacOS/$NAME"
codesign --force --sign - --timestamp=none "$APP"
codesign --verify --strict --deep "$APP"

echo "==> installing $DEST/$NAME.app"
rm -rf "$DEST/$NAME.app"
ditto "$APP" "$DEST/$NAME.app"
touch "$DEST/$NAME.app"
echo "installed: $DEST/$NAME.app"

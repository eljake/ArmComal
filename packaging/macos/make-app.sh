#!/usr/bin/env bash
# Build OpenCOMAL.app and a distributable zip on macOS (Apple Silicon).
#
# Usage: packaging/macos/make-app.sh <build-dir> <extra-lib-prefix> <version>
#   build-dir         CMake build directory (Release build with COMAL_BUILD_IDE=ON)
#   extra-lib-prefix  prefix containing libqtermwidget6 (e.g. $HOME/opencomal-deps)
#   version           version string used in Info.plist and the zip name
#
# The app is ad-hoc signed (not notarized); see the README for the Gatekeeper note.
set -euo pipefail

BUILD=$(cd "${1:?build dir}" && pwd)
PREFIX=$(cd "${2:?extra lib prefix}" && pwd)
VERSION=${3:?version}
SRC=$(cd "$(dirname "$0")/../.." && pwd)
QT=$(brew --prefix qt@6)
OUT="$BUILD/dist"
APP="$OUT/OpenCOMAL.app"
SF2_SRC="$(brew --prefix fluid-synth)/share/fluid-synth/sf2"

rm -rf "$OUT"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources/soundfonts" "$APP/Contents/Resources/examples"

cp "$BUILD/comal-ide/comal-ide"       "$APP/Contents/MacOS/"
cp "$BUILD/comal-lsp/comal-lsp"       "$APP/Contents/MacOS/"   # the IDE looks for it next to itself
cp "$BUILD/libcomal-runtime/comal-run" "$APP/Contents/MacOS/"

# Soundfont: freeware, redistributable unmodified together with its copyright notice.
cp "$SF2_SRC/VintageDreamsWaves-v2.sf2" "$APP/Contents/Resources/soundfonts/"
cp "$SF2_SRC/COPYRIGHT.txt"             "$APP/Contents/Resources/soundfonts/VintageDreamsWaves-COPYRIGHT.txt"

cp "$SRC"/examples/*.lst                "$APP/Contents/Resources/examples/"
cp "$SRC/docs/comal-keyword-docs.tsv"   "$APP/Contents/Resources/"
cp "$SRC/legacy/doc/LICENSE"            "$APP/Contents/Resources/LICENSE-GPL.txt"
cp "$SRC/packaging/macos/OpenCOMAL.icns" "$APP/Contents/Resources/"   # regenerate from icon.svg with iconutil

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleName</key><string>OpenCOMAL</string>
  <key>CFBundleDisplayName</key><string>OpenCOMAL</string>
  <key>CFBundleIdentifier</key><string>org.opencomal.ide</string>
  <key>CFBundleExecutable</key><string>comal-ide</string>
  <key>CFBundleIconFile</key><string>OpenCOMAL</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>${VERSION}</string>
  <key>CFBundleVersion</key><string>${VERSION}</string>
  <key>LSMinimumSystemVersion</key><string>13.0</string>
  <key>NSHighResolutionCapable</key><true/>
</dict></plist>
PLIST

# Copy Qt frameworks/plugins and every non-system dylib into the bundle.
"$QT/bin/macdeployqt" "$APP" \
    -libpath="$PREFIX/lib" \
    -executable="$APP/Contents/MacOS/comal-lsp" \
    -executable="$APP/Contents/MacOS/comal-run"

# Some bundled dylibs reference siblings via @rpath but carry no rpath pointing at their own folder
# (macdeployqt reports "Cannot resolve rpath"); let them find each other.
for lib in "$APP"/Contents/Frameworks/*.dylib; do
    if otool -L "$lib" | grep -q '@rpath/' && ! otool -l "$lib" | grep -q 'path @loader_path '; then
        install_name_tool -add_rpath @loader_path "$lib"
    fi
done

# Drop leftover rpath entries that point into the build machine's Homebrew/home
# directories, so the app never picks up libraries other than the bundled ones.
while IFS= read -r -d '' f; do
    otool -l "$f" 2>/dev/null | awk '/cmd LC_RPATH/{r=1} r&&/ path /{print $2; r=0}' \
        | grep -E '^/(opt/homebrew|usr/local|Users)/' \
        | while IFS= read -r rp; do install_name_tool -delete_rpath "$rp" "$f" 2>/dev/null || true; done || true
done < <(find "$APP" -type f \( -perm -u+x -o -name '*.dylib' \) -print0)

# The bundle can only run on the newest OS required by any bundled Mach-O file
# (Homebrew bottles target the OS they were built on), so record that honestly.
MINOS=$(find "$APP" -type f \( -perm -u+x -o -name '*.dylib' \) -print0 \
    | xargs -0 -n1 vtool -show-build 2>/dev/null \
    | awk '/minos/ {print $2}' | sort -V | tail -1)
echo "Minimum macOS required by bundled files: ${MINOS}"
plutil -replace LSMinimumSystemVersion -string "${MINOS}" "$APP/Contents/Info.plist"

codesign --force --deep --sign - "$APP"
codesign --verify --deep --strict "$APP"

ZIP="$OUT/OpenCOMAL-${VERSION}-macos-arm64.zip"
ditto -c -k --keepParent "$APP" "$ZIP"
echo "Created $ZIP"

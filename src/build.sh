#!/bin/sh
# WalkerCut26: builds the program with Free Pascal and the sources of the LCL of Lazarus, without
# lazbuild (the packages of FPC and of the LCL are compiled from their sources, as WalkerRec does).
#
#   src/build.sh [win64|linux64]
#
# win64 (default): dist/win64/WalkerCut26.exe; needs fpc-3.2.2, fpc-source-3.2.2,
#   fp-units-win-rtl-3.2.2, lazarus-src-3.0, MinGW windres (binutils-mingw-w64-x86-64 with
#   gcc-mingw-w64-x86-64 for its preprocessor).
# linux64: dist/linux64/walkercut26 (LCL on GTK2); needs fpc-3.2.2, lazarus-src-3.0,
#   fp-units-gtk2-3.2.2, libgtk2.0-dev.
set -e
TARGET=${1:-win64}
HERE=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$HERE/.." && pwd)
FPCSRC=${FPCSRC:-/usr/share/fpcsrc/3.2.2}
LAZ=${LAZARUS:-/usr/lib/lazarus/3.0}
WORK=${WORK:-/tmp/walkercut26_build}/$TARGET
OUT=${OUT:-$ROOT/dist/$TARGET}
mkdir -p "$WORK/units" "$OUT"
CFG="$WORK/paths.cfg"

lcl_paths() {
  # $1: the widgetset folder of the LCL (win32, gtk2)
  cat <<EOF2
-dLCL
-Fu$LAZ/lcl/interfaces/$1
-Fi$LAZ/lcl/interfaces/$1
-Fu$LAZ/lcl
-Fi$LAZ/lcl/include
-Fu$LAZ/lcl/widgetset
-Fu$LAZ/lcl/forms
-Fu$LAZ/lcl/nonwin32
-Fu$LAZ/components/lazutils
-Fi$LAZ/components/lazutils
-Fu$LAZ/components/freetype
-Fu$LAZ/components/lazcontrols
EOF2
}

cd "$HERE"
case "$TARGET" in
  win64)
    : > "$WORK/dirs.txt"
    for package in chm libvlc fcl-base fcl-extra fcl-image fcl-json fcl-process fcl-registry fcl-res fcl-xml hash paszlib pasjpeg regexpr winunits-base winunits-jedi; do
      find "$FPCSRC/packages/$package" -type d -path "*/src*" | grep -v -E "/(unix|linux|bsd|darwin|amiga|aros|morphos|os2|emx|go32v2|msdos|netware|netwlibc|wince|beos|haiku|amicommon|android|macos|nativent|wasi|embedded|palmos|symbian|atari|freebsd|openbsd|netbsd|solaris|aix|dragonfly|qnx|jvm|java|osx|ios)(/|$)" | grep -v -E "/(examples|tests|test)(/|$)" >> "$WORK/dirs.txt"
    done
    { grep -E "/win(64)?$|/windows$" "$WORK/dirs.txt"; grep -v -E "/win(64)?$|/windows$" "$WORK/dirs.txt"; } > "$WORK/dirs2.txt"
    { sed 's|^|-Fu|' "$WORK/dirs2.txt"; sed 's|^|-Fi|' "$WORK/dirs2.txt"; lcl_paths win32; echo "-dLCLwin32"; } | grep -v "/lcl/nonwin32" > "$CFG"
    # the icon and the manifest: walkercut26_res.res (also kept for Lazarus on Windows)
    x86_64-w64-mingw32-windres -O res -o walkercut26_res.res walkercut26.rc
    ppcx64 -Twin64 -Px86_64 -MObjFPC -Scghi -O2 -WG -vew @"$CFG" -FU"$WORK/units" \
      -o"$OUT/WalkerCut26.exe" walkercut26.lpr
    ls -la "$OUT/WalkerCut26.exe"
    ;;
  linux64)
    { lcl_paths gtk2; echo "-dLCLgtk2"; } > "$CFG"
    ppcx64 -Tlinux -Px86_64 -MObjFPC -Scghi -O2 -vew @"$CFG" -FU"$WORK/units" \
      -o"$OUT/walkercut26" walkercut26.lpr
    ls -la "$OUT/walkercut26"
    ;;
  *)
    echo "target: win64 or linux64"
    exit 1
    ;;
esac

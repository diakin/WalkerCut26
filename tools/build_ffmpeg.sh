#!/bin/sh
# WalkerCut26: builds ffmpeg.exe and ffprobe.exe for Windows 64 bit (Windows 7 and newer) with
# MinGW-w64 on Linux: static, x264 (H.264) and the AAC encoder of FFmpeg, nothing that needs
# Windows 8 or 10 (no Media Foundation, no UCRT; the C runtime is msvcrt.dll of Windows 7).
#
#   tools/build_ffmpeg.sh [work folder]
#
# Needs (Debian/Ubuntu): gcc-mingw-w64-x86-64 (win32 threads), nasm, make, git, pkg-config.
# Result: dist/ffmpeg/ffmpeg.exe, ffprobe.exe and the licenses.
set -e
HERE=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$HERE/.." && pwd)
WORK=${1:-/tmp/walkercut26_ffmpeg}
OUT=$ROOT/dist/ffmpeg
FFMPEG_TAG=${FFMPEG_TAG:-n7.1.6}
X264_COMMIT=${X264_COMMIT:-b35605ace3ddf7c1a5d67a2eb553f034aef41d55}
HOST=x86_64-w64-mingw32
PREFIX=$WORK/prefix
JOBS=$(nproc 2>/dev/null || echo 2)
mkdir -p "$WORK" "$PREFIX" "$OUT"

# x264 (GPL): the encoder of H.264
if [ ! -f "$PREFIX/lib/libx264.a" ]; then
  rm -rf "$WORK/x264"
  git clone -q https://code.videolan.org/videolan/x264.git "$WORK/x264"
  git -C "$WORK/x264" checkout -q "$X264_COMMIT"
  cd "$WORK/x264"
  ./configure --host=$HOST --cross-prefix=$HOST- --prefix="$PREFIX" \
    --enable-static --disable-cli --enable-pic --disable-opencl
  make -j"$JOBS"
  make install
fi

# FFmpeg
if [ ! -d "$WORK/ffmpeg" ]; then
  git clone -q --depth 1 --branch "$FFMPEG_TAG" https://github.com/FFmpeg/FFmpeg.git "$WORK/ffmpeg"
fi
cd "$WORK/ffmpeg"
PKG_CONFIG_PATH="$PREFIX/lib/pkgconfig" ./configure \
  --prefix="$PREFIX" --arch=x86_64 --target-os=mingw32 --cross-prefix=$HOST- \
  --pkg-config=pkg-config --pkg-config-flags=--static \
  --enable-gpl --enable-version3 --enable-static --disable-shared \
  --disable-autodetect --enable-w32threads \
  --enable-libx264 \
  --disable-doc --disable-ffplay --disable-debug \
  --extra-cflags="-I$PREFIX/include -D_WIN32_WINNT=0x0601" \
  --extra-ldflags="-L$PREFIX/lib -static"
make -j"$JOBS"
$HOST-strip -o "$OUT/ffmpeg.exe" ffmpeg.exe
$HOST-strip -o "$OUT/ffprobe.exe" ffprobe.exe
cp COPYING.GPLv3 "$OUT/LICENSE-FFmpeg-GPLv3.txt"
cp "$WORK/x264/COPYING" "$OUT/LICENSE-x264-GPLv2.txt"
{
  echo "ffmpeg.exe, ffprobe.exe: FFmpeg $FFMPEG_TAG (https://github.com/FFmpeg/FFmpeg/tree/$FFMPEG_TAG)"
  echo "with x264 $X264_COMMIT (https://code.videolan.org/videolan/x264/-/tree/$X264_COMMIT),"
  echo "built by tools/build_ffmpeg.sh of WalkerCut26 (https://github.com/diakin/WalkerCut26)."
  echo "License of these two programs: GNU GPL version 3 (FFmpeg with --enable-gpl --enable-version3 and x264)."
  echo "Configuration:"
  ./ffmpeg.exe -hide_banner -buildconf 2>/dev/null || grep -m1 "FFMPEG_CONFIGURATION" config.h
} > "$OUT/SOURCES.txt"
ls -la "$OUT"

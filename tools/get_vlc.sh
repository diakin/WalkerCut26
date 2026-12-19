#!/bin/sh
# WalkerCut26: VLC for playback (Windows 64 bits), only the parts a player of video files needs.
#
#   tools/get_vlc.sh [<work folder>]
#
# Result: dist/vlc (libvlc.dll, libvlccore.dll, plugins, COPYING.txt, SOURCES.txt); the release
# puts it next to WalkerCut26.exe as the folder vlc.
#
# The version is fixed (VLC 3.0 runs on Windows 7; it changes only with a check on Windows 7 by
# the user). The archive is the official build of VideoLAN, checked by its SHA-256.
set -e
VLC_VERSION=3.0.24
VLC_SHA256=fcf30850371ad10c9373cc4f0f4501e7dee49e3e9ae9f20c72fb2661a1ca6323
VLC_URL=https://download.videolan.org/pub/videolan/vlc/$VLC_VERSION/win64/vlc-$VLC_VERSION-win64.zip

HERE=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$HERE/.." && pwd)
WORK=${1:-/tmp/vlc_build}
OUT=$ROOT/dist/vlc
mkdir -p "$WORK"
ARCHIVE="$WORK/vlc-$VLC_VERSION-win64.zip"
if [ ! -f "$ARCHIVE" ] || ! echo "$VLC_SHA256  $ARCHIVE" | sha256sum -c --quiet 2>/dev/null; then
  curl -fsSL --retry 3 -o "$ARCHIVE" "$VLC_URL"
fi
echo "$VLC_SHA256  $ARCHIVE" | sha256sum -c --quiet
rm -rf "$WORK/unpacked" "$OUT"
mkdir -p "$WORK/unpacked" "$OUT/plugins"
unzip -q "$ARCHIVE" -d "$WORK/unpacked"
SRC="$WORK/unpacked/vlc-$VLC_VERSION"

cp "$SRC/libvlc.dll" "$SRC/libvlccore.dll" "$SRC/COPYING.txt" "$OUT/"

# whole folders: reading files, decoding, sound and picture output, conversions
for folder in audio_filter audio_mixer audio_output d3d9 d3d11 demux packetizer stream_filter video_chroma video_output codec; do
  cp -r "$SRC/plugins/$folder" "$OUT/plugins/"
done
# local files only: no network, discs or capture devices
mkdir -p "$OUT/plugins/access"
cp "$SRC/plugins/access/libfilesystem_plugin.dll" "$OUT/plugins/access/"
# encoders, subtitle renderers and players of music formats are not needed to watch a video
for plugin in \
  codec/libx264_plugin.dll codec/libx26410b_plugin.dll codec/libx265_plugin.dll \
  codec/libtwolame_plugin.dll codec/libqsv_plugin.dll codec/libaom_plugin.dll \
  codec/liblibass_plugin.dll codec/libzvbi_plugin.dll codec/libfluidsynth_plugin.dll \
  codec/libaribsub_plugin.dll codec/libcrystalhd_plugin.dll codec/libkate_plugin.dll \
  demux/libadaptive_plugin.dll demux/libgme_plugin.dll demux/libmod_plugin.dll \
  demux/libsid_plugin.dll demux/libdemux_chromecast_plugin.dll \
  video_output/libcaca_plugin.dll video_output/libflaschen_plugin.dll; do
  rm -f "$OUT/plugins/$plugin"
done
# no plugins.dat: VLC looks through the plugins folder itself

cat > "$OUT/SOURCES.txt" <<EOF
VLC media player $VLC_VERSION (VideoLAN), the official build for Windows 64 bits:
$VLC_URL
SHA-256 $VLC_SHA256
Only libvlc.dll, libvlccore.dll and a part of the plugins are taken (tools/get_vlc.sh).
Sources: https://download.videolan.org/pub/videolan/vlc/$VLC_VERSION/vlc-$VLC_VERSION.tar.xz
libVLC is under the GNU LGPL 2.1 or later; some plugins are under the GNU GPL 2 or later
(COPYING.txt).
EOF
echo "dist/vlc: $(du -sh "$OUT" | cut -f1), $(find "$OUT/plugins" -name '*.dll' | wc -l) plugins"

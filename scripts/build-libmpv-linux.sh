#!/usr/bin/env bash
set -euo pipefail

# Ubuntu 24.04 prerequisites are installed by .github/workflows/ci.yml.
# Keep downloads and intermediates outside the portable artifact.
repo_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
build_root="${LASTWAVE_NATIVE_BUILD_DIR:-$repo_dir/target/native-audio}"
prefix="$build_root/install"
jobs="${LASTWAVE_NATIVE_JOBS:-2}"
mkdir -p "$build_root/downloads" "$build_root/src"
build_root="$(cd "$build_root" && pwd)"
prefix="$build_root/install"

fetch_source() {
  local url="$1" archive="$2" checksum="$3"
  if [[ ! -f "$build_root/downloads/$archive" ]]; then
    curl --fail --location --retry 3 "$url" -o "$build_root/downloads/$archive"
  fi
  printf '%s  %s\n' "$checksum" "$build_root/downloads/$archive" | sha256sum --check
}

fetch_source https://ffmpeg.org/releases/ffmpeg-7.1.3.tar.xz ffmpeg-7.1.3.tar.xz \
  f0bf043299db9e3caacb435a712fc541fbb07df613c4b893e8b77e67baf3adbe
fetch_source https://codeload.github.com/mpv-player/mpv/tar.gz/refs/tags/v0.40.0 mpv-0.40.0.tar.gz \
  10a0f4654f62140a6dd4d380dcf0bbdbdcf6e697556863dc499c296182f081a3

# A fresh installation prevents stale libraries surviving recipe changes.
rm -rf "$prefix" "$build_root/src/ffmpeg-7.1.3" "$build_root/src/mpv-0.40.0" "$build_root/mpv-build"
tar -xf "$build_root/downloads/ffmpeg-7.1.3.tar.xz" -C "$build_root/src"
tar -xf "$build_root/downloads/mpv-0.40.0.tar.gz" -C "$build_root/src"

export PKG_CONFIG_PATH="$prefix/lib/pkgconfig${PKG_CONFIG_PATH:+:$PKG_CONFIG_PATH}"
export LD_LIBRARY_PATH="$prefix/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
(
  cd "$build_root/src/ffmpeg-7.1.3"
  # Keep built-in decoders/demuxers/filters for broad playback compatibility.
  # No external codec, speech, subtitle-rendering or video-encoding libraries.
  ./configure --prefix="$prefix" --libdir="$prefix/lib" --cc="${CC:-cc}" --cxx="${CXX:-c++}" \
    --enable-shared --disable-static --enable-pic --enable-small \
    --disable-autodetect --enable-openssl --enable-zlib \
    --disable-programs --disable-doc --disable-debug \
    --disable-encoders --disable-muxers --disable-devices --disable-avdevice \
    --disable-hwaccels
  # Fail before compiling if core streaming/audio capabilities were disabled.
  for feature in HTTPS_PROTOCOL AAC_DECODER OPUS_DECODER MP3_DECODER FLAC_DECODER \
    VORBIS_DECODER ALAC_DECODER MOV_DEMUXER MATROSKA_DEMUXER HLS_DEMUXER \
    EQUALIZER_FILTER ARESAMPLE_FILTER; do
    grep -q "^#define CONFIG_${feature} 1$" config_components.h
  done
  make -j"$jobs"
  make install
)

meson setup "$build_root/mpv-build" "$build_root/src/mpv-0.40.0" \
  --prefix="$prefix" --libdir=lib --buildtype=release --strip --wrap-mode=nofallback \
  -Dauto_features=disabled -Dlibmpv=true -Dcplayer=false -Dlua=disabled \
  -Dgl=disabled -Dalsa=enabled -Dpulse=enabled -Dpipewire=enabled \
  -Dbuild-date=false
meson compile -C "$build_root/mpv-build" -j "$jobs"
meson install -C "$build_root/mpv-build"

# Record versions alongside the build, not inside the application's runtime folder.
printf 'FFmpeg 7.1.3\nmpv 0.40.0\n' > "$prefix/lastwave-native-versions.txt"
echo "Built minimal playback stack in $prefix"

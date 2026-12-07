#!/usr/bin/env bash
set -euo pipefail

repo_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$repo_dir"
mkdir -p release dist/libmpv/licenses target/release-sources/ubuntu
cp target/native-audio/downloads/* target/release-sources/
cp scripts/build-libmpv-linux.sh target/release-sources/
cp target/native-audio/install/lastwave-native-versions.txt dist/libmpv/
cp target/native-audio/src/ffmpeg-7.1.3/COPYING.* dist/libmpv/licenses/
cp target/native-audio/src/mpv-0.40.0/Copyright dist/libmpv/licenses/mpv-Copyright
cp target/native-audio/src/mpv-0.40.0/LICENSE* dist/libmpv/licenses/
dpkg-query -W > release/build-packages.txt

# Capture source package versions for the exact system libraries copied into the bundle.
export LD_LIBRARY_PATH="$repo_dir/target/native-audio/install/lib"
ldd target/native-audio/install/lib/libmpv.so > target/native-audio/ldd.txt
: > target/native-audio/ubuntu-sources.txt
while read -r soname arrow source rest; do
  [[ "$arrow" == '=>' && "$source" == /* ]] || continue
  [[ -f "dist/libmpv/$soname" ]] || continue
  [[ "$source" != "$repo_dir/target/native-audio/install/"* ]] || continue
  source="$(realpath "$source")"
  ownership="$(dpkg-query -S "$source" 2>/dev/null || dpkg-query -S "${source#/usr}")"
  package="${ownership%%: /*}"
  dpkg-query -W -f='${source:Package}=${source:Version}\n' "$package" >> target/native-audio/ubuntu-sources.txt
  mkdir -p "dist/libmpv/licenses/$package"
  cp -L "/usr/share/doc/${package%%:*}/copyright" "dist/libmpv/licenses/$package/copyright"
done < target/native-audio/ldd.txt
sort -u target/native-audio/ubuntu-sources.txt -o target/native-audio/ubuntu-sources.txt
cp target/native-audio/ubuntu-sources.txt target/release-sources/

# Ubuntu's runner uses deb822 sources. Enable matching source repositories.
sudo sed -i 's/^Types: deb$/Types: deb deb-src/' /etc/apt/sources.list.d/ubuntu.sources
sudo apt-get update
while IFS= read -r package; do
  (cd target/release-sources/ubuntu && apt-get source --download-only "$package")
done < target/native-audio/ubuntu-sources.txt

tar -cJf release/libmpv-linux-x64.tar.xz -C dist libmpv
tar -cJf release/libmpv-linux-x64-sources.tar.xz -C target/release-sources .
(cd release && sha256sum *.tar.xz build-packages.txt > SHA256SUMS)
du -sh dist/libmpv release/*

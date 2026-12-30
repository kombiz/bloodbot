#!/bin/bash
# Install only the renderer SDK, without writing to /usr or changing the shell.
set -euo pipefail
[[ $(uname -sm) == "Linux x86_64" ]] || { echo "Expected x86-64 Linux" >&2; exit 1; }
version=29.0.1.1
prefix="${XDG_DATA_HOME:-$HOME/.local/share}/bloodbot/wgpu-$version"
wrapper=$(dirname "$(realpath "$0")")/linux-cc
stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
cd "$stage"
curl -fsSL --retry 3 "https://github.com/gfx-rs/wgpu-native/releases/download/v$version/wgpu-linux-x86_64-release.zip" -o wgpu.zip
echo '95a4d90c071005a98d03eab348beaa6b07e16eb00d1dcdb9f8348f75eb97ec5a  wgpu.zip' | sha256sum -c -
unzip -q wgpu.zip 'include/webgpu/*' lib/libwgpu_native.so
mkdir -p "$prefix/bin" "$prefix/include/webgpu" "$prefix/lib"
install -m644 include/webgpu/*.h "$prefix/include/webgpu/"
install -m755 lib/libwgpu_native.so "$prefix/lib/"
install -m755 "$wrapper" "$prefix/bin/blood-cc"
echo "Installed wgpu-native in $prefix"

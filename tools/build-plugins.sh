#!/bin/bash
# Builds the plugins that come with Strays, each a package of its own in plugins/, into the folder given.
#   ./tools/build-plugins.sh build/plugins          ARCHS="arm64 x86_64" for both
set -euo pipefail
OUT="$1"
mkdir -p "$OUT"
OUT="$(cd "$OUT" && pwd)"
cd "$(dirname "$0")/../plugins"
for manifest in */plugin.json; do
  id="$(dirname "$manifest")"
  mkdir -p "$OUT/$id"
  cp "$manifest" "$OUT/$id/plugin.json"
  # One without a program is only its plugin.json.
  [ -f "$id/main.blood" ] || continue
  made=()
  for arch in ${ARCHS:-arm64}; do
    target=()
    [ "$arch" = "x86_64" ] && target=(--target x86_64-apple-macos15.0 --lto full)
    blood build "strays_$id.main" ${target[@]+"${target[@]}"} -o "$OUT/$id/$id-$arch"
    made+=("$OUT/$id/$id-$arch")
  done
  lipo -create "${made[@]}" -output "$OUT/$id/$id"
  rm "${made[@]}"
done

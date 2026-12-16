#!/bin/bash
# Packs "build/Link Director.app" into a disk image: open it and drag the app onto Applications.
#
#   Tools/make-dmg.sh <version>     → build/Link-Director-<version>.dmg
set -euo pipefail
cd "$(dirname "$0")/.."

version=${1:?Give the version, e.g. Tools/make-dmg.sh 0.1.0}
app="build/Link Director.app"
dmg="build/Link-Director-$version.dmg"
[ -d "$app" ] || { echo "Build the app first: ./build.sh" >&2; exit 1; }

stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
ditto "$app" "$stage/Link Director.app"
ln -s /Applications "$stage/Applications"

rm -f "$dmg"
hdiutil create -volname "Link Director" -srcfolder "$stage" -fs HFS+ -format UDZO -imagekey zlib-level=9 -ov "$dmg" >/dev/null
echo "$dmg"

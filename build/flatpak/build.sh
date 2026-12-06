#!/bin/sh
# Offline build used by the Flatpak manifest: registers the vendored dub
# packages, builds server + desktop with LDC and installs into PREFIX.
set -eu
PREFIX="${1:-/app}"
export DUB_HOME="$PWD/.dub-home"
mkdir -p "$DUB_HOME"
sh ./dub-register.sh
OPTS="--skip-registry=all --compiler=ldc2 -b release"
dub build $OPTS -c server
dub build $OPTS -c desktop
sh build/scripts/install.sh "$PREFIX"

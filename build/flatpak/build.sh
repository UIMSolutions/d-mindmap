#!/bin/sh
# Offline build used by the Flatpak manifest: registers the vendored dub
# packages, builds server + desktop with LDC and installs into PREFIX.
set -eu
PREFIX="${1:-/app}"
export DUB_HOME="$PWD/.dub-home"
mkdir -p "$DUB_HOME"
sh ./dub-register.sh
DUB="dub --skip-registry=all --compiler=ldc2"
$DUB build -b release -c server
$DUB build -b release -c desktop
sh build/scripts/install.sh "$PREFIX"

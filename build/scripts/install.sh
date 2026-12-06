#!/bin/sh
# Installs D-Mindmap into PREFIX (default /usr/local).
#   build/scripts/install.sh [PREFIX] [DESTDIR]
# Expects build/bin/d-mindmap and optionally build/bin/d-mindmap-desktop.
set -eu

PREFIX="${1:-/usr/local}"
DESTDIR="${2:-}"
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
APP_ID="io.github.UIMSolutions.DMindmap"
SHARE="$DESTDIR$PREFIX/share"

install -Dm755 "$ROOT/build/bin/d-mindmap" "$DESTDIR$PREFIX/bin/d-mindmap"
if [ -x "$ROOT/build/bin/d-mindmap-desktop" ]; then
    install -Dm755 "$ROOT/build/bin/d-mindmap-desktop" "$DESTDIR$PREFIX/bin/d-mindmap-desktop"
    install -Dm644 "$ROOT/build/linux/$APP_ID.desktop" "$SHARE/applications/$APP_ID.desktop"
    install -Dm644 "$ROOT/build/linux/$APP_ID.metainfo.xml" "$SHARE/metainfo/$APP_ID.metainfo.xml"
    install -Dm644 "$ROOT/build/linux/$APP_ID.svg" "$SHARE/icons/hicolor/scalable/apps/$APP_ID.svg"
fi

# resources looked up at <bin>/../share/d-mindmap
mkdir -p "$SHARE/d-mindmap"
cp -r "$ROOT/public" "$ROOT/config" "$SHARE/d-mindmap/"
install -Dm644 "$ROOT/LICENSE" "$SHARE/licenses/d-mindmap/LICENSE"
install -Dm644 "$ROOT/NOTICE" "$SHARE/licenses/d-mindmap/NOTICE"

echo "D-Mindmap installed to $DESTDIR$PREFIX"

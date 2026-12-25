#!/bin/bash
# Runs the installed game headless from a scratch copy, with its own settings folder. The install and the player's saves
# are only read.   sandbox.sh <scratch dir> <seconds> <plugin dir>...
set -e
G="${DEFILADE_DIR:?set DEFILADE_DIR to the game folder}"; R="$(cd "$(dirname "$0")/.." && pwd)"; D="$1"; T="$2"; shift 2
N=libgodotsteam.windows.template_release.x86_64.dll
mkdir -p "$D"; rm -rf "$D/dfl" "$D/appdata" "$D/local"; mkdir -p "$D/dfl/plugins" "$D/appdata" "$D/local"
cp "$G"/Defilade.exe "$G"/steam_api64.dll "$G"/libsentry*.dll "$D/"
cp "${ORIGINAL_DLL:?set ORIGINAL_DLL to the original Steam DLL}" "$D/libgodotsteam.beforedfl.dll"
cp "$R/packages/core/files/$N" "$D/"; cp "$R"/packages/core/files/dfl/*.* "$D/dfl/"
for p in "$@"; do cp -r "$p" "$D/dfl/plugins/"; done
[ "$(stat -c %s "$D/Defilade.pck" 2>/dev/null)" = "$(stat -c %s "$G/Defilade.pck")" ] || cp "$G/Defilade.pck" "$D/"
[ -n "$ANY_VERSION" ] && touch "$D/dfl/ANY_VERSION"
echo 5246700 > "$D/steam_appid.txt"; cd "$D"
APPDATA="$(cygpath -w "$D/appdata")" LOCALAPPDATA="$(cygpath -w "$D/local")" nice -n 19 timeout "$T" ./Defilade.exe --headless > out.txt 2>&1 || echo "exit $?"

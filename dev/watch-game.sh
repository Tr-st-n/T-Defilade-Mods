#!/bin/bash
# Waits until the game has a build that games.json doesn't know, either public on Steam or installed here, then says so and ends.
#   watch-game.sh [<build already reported as public>]
G="$(cd "$(dirname "$0")/.." && pwd)/packages/core/files/dfl/games.json"; M="${MANIFEST:-/h/SteamLibrary/steamapps/appmanifest_5246700.acf}"; told="$1"; bad=0
while true; do
  here="$(sed -n 's/.*"buildid"[^0-9]*\([0-9]*\).*/\1/p' "$M" 2>/dev/null)"; ready="$(sed -n 's/.*"StateFlags"[^0-9]*\([0-9]*\).*/\1/p' "$M" 2>/dev/null)"
  if [ -n "$here" ] && [ "$ready" = 4 ] && ! grep -q "build $here\"" "$G"; then echo "INSTALLED new build $here: test it and prepare a release"; exit; fi
  pub="$(curl -s -m 30 https://api.steamcmd.net/v1/info/5246700 | python -c 'import sys,json; print(json.load(sys.stdin)["data"]["5246700"]["depots"]["branches"]["public"]["buildid"])' 2>/dev/null | tr -d '\r')"
  if [ -n "$pub" ]; then bad=0; else bad=$((bad+1)); fi
  if [ -n "$pub" ] && [ "$pub" != "$told" ] && ! grep -q "build $pub\"" "$G"; then echo "PUBLIC new build $pub, installed here: $here"; exit; fi
  [ $bad -ge 60 ] && { echo "WATCH BLIND: no answer about the public build for 2 hours"; exit; }
  sleep 120
done

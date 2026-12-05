#!/bin/bash
# Takes screenshots of the Bible Journey in the simulator after the CI build (no UI test target needed): the app is
# started with its settings as launch arguments (UserDefaults' argument domain), a small game state is put in its
# container, and the screens are opened with agape:// links.
#
#     tools/ci_screenshots.sh <simulator-udid> <path/to/AGAPE.app> <out-dir>
set -u
SIM=$1
APP=$2
OUT=$3
BID=agapfdsbdfrbdfre.app
mkdir -p "$OUT"

xcrun simctl boot "$SIM" 2>/dev/null || true
xcrun simctl bootstatus "$SIM" -b >/dev/null
xcrun simctl status_bar "$SIM" override --time "9:41" --batteryState charged --batteryLevel 100 || true
xcrun simctl install "$SIM" "$APP"

shot() { sleep "$2"; xcrun simctl io "$SIM" screenshot "$OUT/$1.png" >/dev/null 2>&1 && echo "shot $1"; }

for LANG_CODE in nl en; do
  xcrun simctl terminate "$SIM" "$BID" 2>/dev/null || true
  DATA=$(xcrun simctl get_app_container "$SIM" "$BID" data)
  mkdir -p "$DATA/Library/Application Support"
  # Genesis 1 to 22 walked: the cards of those stops are earned, the rest are still silhouettes.
  python3 - "$DATA/Library/Application Support/game.json" <<'PY'
import json, sys
stars = {f"GEN.{c}": 3 if c % 3 else 2 for c in range(1, 23)}
json.dump({"stars": stars, "talents": 120, "hearts": 5}, open(sys.argv[1], "w"))
PY
  ARGS=(-welcome_seen YES -terms_accepted YES -tradition EASTERN_ORTHODOX -style NAVY_CREAM -theme_mode LIGHT
        -language "$LANG_CODE" -opening_seen YES -prayer_intro_seen YES -agape_dev_auth_email ci@agape.invalid)

  # A fresh start, then straight into the game: the clouds are caught half open, then the front page.
  xcrun simctl launch "$SIM" "$BID" "${ARGS[@]}" >/dev/null
  sleep 9
  xcrun simctl openurl "$SIM" "agape://journey"
  shot "$LANG_CODE-1-clouds" 0.9
  shot "$LANG_CODE-2-front-page" 5
  xcrun simctl openurl "$SIM" "agape://journey/cards"
  shot "$LANG_CODE-3-my-cards" 4
  xcrun simctl openurl "$SIM" "agape://journey/cards/x.isaac"
  shot "$LANG_CODE-4-card-front" 4
  xcrun simctl terminate "$SIM" "$BID" 2>/dev/null || true
  xcrun simctl launch "$SIM" "$BID" "${ARGS[@]}" >/dev/null
  sleep 9
  xcrun simctl openurl "$SIM" "agape://journey/cards/x.isaac?side=back"
  shot "$LANG_CODE-5-card-back" 6
done
ls -la "$OUT"

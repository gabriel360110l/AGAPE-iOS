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
        -language "$LANG_CODE" -opening_seen YES -prayer_intro_seen YES -agape_dev_auth_email ci@agape.invalid
        -tour_seen "(HOME,BIBLE,PRAYER,ME)")

  # Each screen from a fresh start, opened by a launch link (simctl openurl would ask "Open in AGAPE?").
  launch_at() {
    xcrun simctl terminate "$SIM" "$BID" 2>/dev/null || true
    xcrun simctl launch "$SIM" "$BID" "${ARGS[@]}" -agape_open_link "$1" -agape_open_link_delay "$2" >/dev/null
  }
  # The startup intro takes about two seconds; the game is opened after it, and the clouds are caught half open.
  # One picture takes longer here than the whole opening, so the clouds are held at 0.9 s for theirs.
  ARGS_KEEP=("${ARGS[@]}")
  ARGS+=(-agape_hold_opening_ms 900)
  launch_at "agape://journey" 3
  shot "$LANG_CODE-1-clouds" 7
  ARGS=("${ARGS_KEEP[@]}")
  launch_at "agape://journey" 3
  shot "$LANG_CODE-2-front-page" 9
  launch_at "agape://journey/cards" 0
  shot "$LANG_CODE-3-my-cards" 8
  launch_at "agape://journey/cards/x.isaac" 0
  shot "$LANG_CODE-4-card-front" 8
  launch_at "agape://journey/cards/x.isaac?side=back" 0
  shot "$LANG_CODE-5-card-back" 8
done
ls -la "$OUT"

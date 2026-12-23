#!/bin/bash
# Screenshots of the app in the simulator after the CI build (no UI test target needed). The app is started with its
# settings as launch arguments; AGAPE/App/LaunchArguments.swift holds an animation still or opens a page. Every page and
# sheet by itself is pictured by the tests (AGAPETests/Stage.swift).
#
#     tools/ci_screenshots.sh <simulator-udid> <path/to/AGAPE.app> <out-dir>
set -u
SIM=$1
APP=$2
OUT=$3
[ -f "$APP/Info.plist" ] || { echo "no app was built"; exit 0; }
BID=$(/usr/libexec/PlistBuddy -c "Print CFBundleIdentifier" "$APP/Info.plist")
CRASHES=~/Library/Logs/DiagnosticReports
mkdir -p "$OUT"

xcrun simctl boot "$SIM" 2>/dev/null || true
xcrun simctl bootstatus "$SIM" -b >/dev/null
xcrun simctl status_bar "$SIM" override --time "9:41" --batteryState charged --batteryLevel 100 || true
xcrun simctl install "$SIM" "$APP"
touch "$OUT/.begin"

BASE=(-welcome_seen YES -terms_accepted YES -style NAVY_CREAM -theme_mode LIGHT -language nl -opening_seen YES
      -prayer_intro_seen YES -tour_seen "(HOME,BIBLE,PRAYER,CALENDAR,SEARCH,ME)")
ACCOUNT=(-agape_dev_auth_email ci@agape.invalid)

picture() { xcrun simctl io "$SIM" screenshot "$1" >/dev/null 2>&1 && stat -f %z "$1"; }

# start <name> <seconds to wait> <launch arguments…>: opens where the app was closed, as for a reader.
start() {
  local name=$1 wait=$2 size
  shift 2
  xcrun simctl terminate "$SIM" "$BID" 2>/dev/null || true
  xcrun simctl launch "$SIM" "$BID" "${BASE[@]}" "$@" >/dev/null
  sleep "$wait"
  size=$(picture "$OUT/$name.png")
  # An even, empty screen: a slow simulator gets a second chance, and the log says so either way.
  if [ "${size:-0}" -lt 100000 ]; then
    sleep 6
    echo "shot $name was empty (${size:-0} bytes), then $(picture "$OUT/$name.png") bytes"
  else
    echo "shot $name"
  fi
  xcrun simctl spawn "$SIM" launchctl list | grep -q "$BID" || echo "CLOSED: the app is not running after $name"
}

# shot <name> <seconds to wait> <extra launch arguments…>: opens on Home, or where the arguments say.
shot() {
  local name=$1 wait=$2
  shift 2
  start "$name" "$wait" "${ACCOUNT[@]}" -last_place none "$@"
}

# page <name> <tab> <pages as JSON> <extra launch arguments…>: opens on those pages, as if the app was closed there.
page() {
  local name=$1 place
  place=$(printf '{"tab":"%s","pages":%s}' "$2" "$3" | base64 | tr -d '\n')
  shift 3
  start "$name" 7 "${ACCOUNT[@]}" -last_place "<data>$place</data>" "$@"
}

EO=(-tradition EASTERN_ORTHODOX)
OO=(-tradition ORIENTAL_ORTHODOX)
CA=(-tradition CATHOLIC)
DARK=(-theme_mode DARK)

# The start of the app. The first start after the install is slow.
shot splash 14 "${EO[@]}" -agape_hold_splash_ms 260
shot splash-done 6 "${EO[@]}" -agape_hold_splash_ms 519
shot opening-first 6 -opening_seen "<false/>" -welcome_seen "<false/>" -agape_hold_opening_ms 1600
shot opening-replay 9 "${OO[@]}" -opening_replay "<true/>" -agape_hold_opening_ms 1500
start account 7 "${EO[@]}" -last_place none -account_step_done "<false/>"

# Home, the calendar and search.
shot home 8 "${EO[@]}"
shot home-dark 7 "${OO[@]}" "${DARK[@]}"
shot home-end 7 "${CA[@]}" -agape_page_at 1
shot home-solid 7 "${EO[@]}" -liquid_glass "<false/>" -agape_page_at 0.5
page calendar calendar '[]' "${CA[@]}"
page calendar-dark calendar '[]' "${OO[@]}" "${DARK[@]}"
page search search '[]' "${EO[@]}" -agape_search licht

# Settings, About AGAPE.
shot settings 7 "${EO[@]}" -agape_settings YES
shot about 7 "${EO[@]}" -agape_about YES
shot about-app 7 "${EO[@]}" -agape_about app
shot about-pictures-end 7 "${OO[@]}" "${DARK[@]}" -agape_about pictures -agape_page_at 1

# The Church half of the Bible tab and its pages.
page church bible '[]' "${EO[@]}" -agape_bible_church YES
page church-dark bible '[]' "${OO[@]}" "${DARK[@]}" -agape_bible_church YES
page councils bible '[{"councils":{}}]' "${EO[@]}"
page council bible '[{"council":{"_0":"nicaea-1"}}]' "${EO[@]}"
page council-end-dark bible '[{"council":{"_0":"nicaea-1"}}]' "${EO[@]}" "${DARK[@]}" -agape_page_at 1
page father bible '[{"father":{"_0":"athanasius"}}]' "${OO[@]}"
page leaders bible '[{"leaders":{}}]' "${CA[@]}"
page article bible '[{"article":{"_0":"guide-how-to-pray-ca"}}]' "${CA[@]}"

# Prayer, with "What are you struggling with?".
shot prayer 8 "${EO[@]}" -agape_open_link agape://prayer
page prayer-ropes prayer '[]' "${EO[@]}" -agape_page_at 0.12
page prayer-services prayer '[]' "${OO[@]}" "${DARK[@]}" -agape_page_at 0.36
page struggles prayer '[{"struggles":{}}]' "${EO[@]}"
page struggles-dark prayer '[{"struggles":{}}]' "${CA[@]}" "${DARK[@]}" -agape_page_at 1
page struggle prayer '[{"struggles":{}},{"struggle":{"_0":"depression"}}]' "${EO[@]}"
shot hour-full 7 "${OO[@]}" -agape_open_link agape://prayer/vespers
shot hour-counter 7 "${EO[@]}" -agape_open_link agape://prayer/third -agape_page_at 0.81
page rosary prayer '[{"hour":{"_0":"rosary"}}]' "${CA[@]}" -agape_rosary_step 20
page chotki-dark prayer '[{"chotki":{}}]' "${EO[@]}" "${DARK[@]}"

# Reading plans.
page plan home '[{"plans":{}},{"plan":{"_0":"bible-1y"}}]' "${EO[@]}"

# The reader, what a chapter means, and closing the app in a chapter and opening it again: the same verse on top,
# nothing lit.
shot reader-open 7 "${EO[@]}" -agape_open_link agape://bible/GEN/1
shot reader-folded 10 "${EO[@]}" -agape_open_link "agape://bible/GEN/1?verse=12" -agape_reader_folded YES
shot reader-end 7 "${EO[@]}" -agape_open_link "agape://bible/PSA/117?verse=2"
page meaning bible '[{"reader":{"book":"GEN","chapter":1,"verse":0,"at":0}},{"meaning":{"book":"GEN","chapter":1,"part":0}}]' "${EO[@]}"
page meaning-fathers bible '[{"meaning":{"book":"JHN","chapter":1,"part":1}}]' "${OO[@]}" "${DARK[@]}"
page meaning-more bible '[{"meaning":{"book":"GEN","chapter":1,"part":2}}]' "${CA[@]}"
start reader-left 9 "${ACCOUNT[@]}" "${EO[@]}" -agape_open_link "agape://bible/JHN/3?verse=16"
start reader-again 7 "${ACCOUNT[@]}" "${EO[@]}"

# What went wrong, if anything did.
find "$CRASHES" -name '*.ips' -newer "$OUT/.begin" 2>/dev/null | grep -i agape | head -3 | while read -r report; do
  echo "=== CRASH $report"
  head -c 6000 "$report"
  echo
done
rm -f "$OUT/.begin"
ls -la "$OUT"

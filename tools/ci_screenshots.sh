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
OUT=$(cd "$OUT" && pwd)

xcrun simctl boot "$SIM" 2>/dev/null || true
xcrun simctl bootstatus "$SIM" -b >/dev/null
xcrun simctl status_bar "$SIM" override --time "9:41" --batteryState charged --batteryLevel 100 || true
xcrun simctl install "$SIM" "$APP"
touch "$OUT/.begin"

BASE=(-welcome_seen YES -terms_accepted YES -style NAVY_CREAM -theme_mode LIGHT -language nl -opening_seen YES
      -prayer_intro_seen YES -tour_seen "(HOME,BIBLE,PRAYER,CALENDAR,SEARCH,ME)")
ACCOUNT=(-agape_dev_auth_email ci@agape.invalid)

READY=$OUT/.ready

picture() { xcrun simctl io "$SIM" screenshot "$1" >/dev/null 2>&1 && stat -f %z "$1"; }

# launch <launch arguments…>
launch() {
  xcrun simctl terminate "$SIM" "$BID" 2>/dev/null || true
  rm -f "$READY"
  xcrun simctl launch "$SIM" "$BID" "${BASE[@]}" -agape_ready_file "$READY" "$@" >/dev/null
}

# ready <seconds>: waits that long at most for the logo to give way to the app.
ready() {
  local began=$SECONDS
  until [ -f "$READY" ]; do
    [ $((SECONDS - began)) -lt "$1" ] || return 1
    sleep 0.2
  done
}

# start <name> <seconds the page needs> <launch arguments…>: opens where the app was closed, as for a reader. The time
# only runs once the logo has given way: on a slow Mac that alone can take longer than all the rest.
start() {
  local name=$1 wait=$2 began=$SECONDS size
  shift 2
  launch "$@"
  ready 40 || echo "SLOW: $name still shows the logo"
  local gone=$((SECONDS - began))
  sleep "$wait"
  size=$(picture "$OUT/$name.png")
  # An even, empty screen: a slow simulator gets a second chance, and the log says so either way.
  if [ "${size:-0}" -lt 100000 ]; then
    sleep 6
    echo "shot $name was empty (${size:-0} bytes), then $(picture "$OUT/$name.png") bytes"
  else
    echo "shot $name (the logo was gone after $gone s)"
  fi
  xcrun simctl spawn "$SIM" launchctl list | grep -q "$BID" || echo "CLOSED: the app is not running after $name"
}

# logo <name> <seconds to wait> <extra launch arguments…>: the logo itself, held still.
logo() {
  local name=$1 wait=$2
  shift 2
  launch "${ACCOUNT[@]}" -last_place none "$@"
  sleep "$wait"
  echo "shot $name: $(picture "$OUT/$name.png") bytes"
}

# shot <name> <seconds the page needs> <extra launch arguments…>: opens on Home, or where the arguments say.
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
  start "$name" 5 "${ACCOUNT[@]}" -last_place "<data>$place</data>" "$@"
}

EO=(-tradition EASTERN_ORTHODOX)
OO=(-tradition ORIENTAL_ORTHODOX)
CA=(-tradition CATHOLIC)
DARK=(-theme_mode DARK)

# In its first minutes the iOS 27 simulator does not let an app get past its first screen. Once one does, it can begin.
SINCE=$SECONDS
until launch "${ACCOUNT[@]}" "${EO[@]}" -last_place none && ready 15; do
  [ $((SECONDS - SINCE)) -lt 420 ] || break
  sleep 5
done
echo "the simulator was ready after $((SECONDS - SINCE)) s"

# The start of the app.
logo splash 10 "${EO[@]}" -agape_hold_splash_ms 260
logo splash-done 10 "${EO[@]}" -agape_hold_splash_ms 519
shot opening-first 5 -opening_seen "<false/>" -welcome_seen "<false/>" -agape_hold_opening_ms 1600
shot opening-replay 5 "${OO[@]}" -opening_replay "<true/>" -agape_hold_opening_ms 1500
start account 5 "${EO[@]}" -last_place none -account_step_done "<false/>"

# Home, the calendar and search.
shot home 5 "${EO[@]}"
shot home-dark 5 "${OO[@]}" "${DARK[@]}"
shot home-end 5 "${CA[@]}" -agape_page_at 1
shot home-flat 5 "${EO[@]}" -liquid_glass "<false/>"
shot home-solid 5 "${EO[@]}" -liquid_glass "<false/>" -agape_page_at 0.5
page calendar calendar '[]' "${CA[@]}"
page calendar-dark calendar '[]' "${OO[@]}" "${DARK[@]}"
page search search '[]' "${EO[@]}" -agape_search licht

# Settings, About AGAPE.
shot settings 5 "${EO[@]}" -agape_settings YES
shot about 5 "${EO[@]}" -agape_about YES
shot about-app 5 "${EO[@]}" -agape_about app
shot about-pictures-end 5 "${OO[@]}" "${DARK[@]}" -agape_about pictures -agape_page_at 1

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
shot prayer 5 "${EO[@]}" -agape_open_link agape://prayer
page prayer-ropes prayer '[]' "${EO[@]}" -agape_page_at 0.12
page prayer-services prayer '[]' "${OO[@]}" "${DARK[@]}" -agape_page_at 0.36
page struggles prayer '[{"struggles":{}}]' "${EO[@]}"
page struggles-dark prayer '[{"struggles":{}}]' "${CA[@]}" "${DARK[@]}" -agape_page_at 1
page struggle prayer '[{"struggles":{}},{"struggle":{"_0":"depression"}}]' "${EO[@]}"
shot hour-full 5 "${OO[@]}" -agape_open_link agape://prayer/vespers
page rosary prayer '[{"hour":{"_0":"rosary"}}]' "${CA[@]}" -agape_rosary_step 20
page chotki-dark prayer '[{"chotki":{}}]' "${EO[@]}" "${DARK[@]}"

# Reading plans.
page plan home '[{"plans":{}},{"plan":{"_0":"bible-1y"}}]' "${EO[@]}"

# The reader, what a chapter means, and closing the app in a chapter and opening it again: the same verse on top,
# nothing lit.
shot reader-open 5 "${EO[@]}" -agape_open_link agape://bible/GEN/1
shot reader-folded 8 "${EO[@]}" -agape_open_link "agape://bible/GEN/1?verse=12" -agape_reader_folded YES
shot reader-end 5 "${EO[@]}" -agape_open_link "agape://bible/PSA/117?verse=2"
page meaning bible '[{"reader":{"book":"GEN","chapter":1,"verse":0,"at":0}},{"meaning":{"book":"GEN","chapter":1,"part":0}}]' "${EO[@]}"
page meaning-fathers bible '[{"meaning":{"book":"JHN","chapter":1,"part":1}}]' "${OO[@]}" "${DARK[@]}"
page meaning-more bible '[{"meaning":{"book":"GEN","chapter":1,"part":2}}]' "${CA[@]}"
start reader-left 7 "${ACCOUNT[@]}" "${EO[@]}" -agape_open_link "agape://bible/JHN/3?verse=16"
start reader-again 5 "${ACCOUNT[@]}" "${EO[@]}"
shot reader-text-size 6 "${EO[@]}" -agape_open_link "agape://bible/JHN/3" -agape_text_size YES

# On a phone that is set to very large letters, those of the app are large as well.
xcrun simctl ui "$SIM" content_size accessibility-large
shot big-home 5 "${EO[@]}"
shot big-reader 6 "${EO[@]}" "${DARK[@]}" -agape_open_link "agape://bible/JHN/3" -agape_text_size YES
page big-search search '[]' "${EO[@]}"
xcrun simctl ui "$SIM" content_size large

# With "Reduce Transparency" on, iOS 26 leaves the strip of a hidden tab bar lying over the page (TabBarStrip in
# MainTabView.swift): pages without the tabs that were still open, one opened from Home, the reader from a link and as it
# was left, and the tabs again once the page is closed.
SOLID=(spawn "$SIM" defaults write com.apple.Accessibility EnhancedBackgroundContrastEnabled -bool)
xcrun simctl "${SOLID[@]}" true
launch "${ACCOUNT[@]}" "${EO[@]}" -last_place none && ready 40
page solid-page bible '[{"council":{"_0":"nicaea-1"}}]' "${EO[@]}"
page solid-pages bible '[{"councils":{}},{"council":{"_0":"nicaea-1"}}]' "${EO[@]}"
shot solid-pushed 6 "${EO[@]}" -agape_open_link agape://rope -agape_open_link_delay 3
shot solid-reader 5 "${EO[@]}" -agape_open_link agape://bible/GEN/1
page solid-kept-reader bible '[{"reader":{"book":"PSA","chapter":119,"verse":0,"at":60}}]' "${EO[@]}"
page solid-back home '[{"councils":{}}]' "${EO[@]}" -agape_open_link agape://home -agape_open_link_delay 3
xcrun simctl "${SOLID[@]}" false

# What went wrong, if anything did.
find "$CRASHES" -name '*.ips' -newer "$OUT/.begin" 2>/dev/null | grep -i agape | head -3 | while read -r report; do
  echo "=== CRASH $report"
  head -c 6000 "$report"
  echo
done
rm -f "$OUT/.begin" "$READY"
ls -la "$OUT"

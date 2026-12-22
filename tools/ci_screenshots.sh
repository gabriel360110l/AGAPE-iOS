#!/bin/bash
# Screenshots of the app in the simulator after the CI build (no UI test target needed). The app is started with its
# settings as launch arguments; AGAPE/App/LaunchArguments.swift holds an animation still or opens a page.
#
#     tools/ci_screenshots.sh <simulator-udid> <path/to/AGAPE.app> <out-dir>
set -u
SIM=$1
APP=$2
OUT=$3
BID=$(/usr/libexec/PlistBuddy -c "Print CFBundleIdentifier" "$APP/Info.plist")
mkdir -p "$OUT"

xcrun simctl boot "$SIM" 2>/dev/null || true
xcrun simctl bootstatus "$SIM" -b >/dev/null
xcrun simctl status_bar "$SIM" override --time "9:41" --batteryState charged --batteryLevel 100 || true
xcrun simctl install "$SIM" "$APP"

BASE=(-welcome_seen YES -terms_accepted YES -style NAVY_CREAM -theme_mode LIGHT -language nl -opening_seen YES
      -prayer_intro_seen YES -agape_dev_auth_email ci@agape.invalid -tour_seen "(HOME,BIBLE,PRAYER,CALENDAR,SEARCH,ME)")

# shot <name> <seconds to wait> <extra launch arguments…>
shot() {
  local name=$1 wait=$2
  shift 2
  xcrun simctl terminate "$SIM" "$BID" 2>/dev/null || true
  xcrun simctl launch "$SIM" "$BID" "${BASE[@]}" "$@" >/dev/null
  sleep "$wait"
  xcrun simctl io "$SIM" screenshot "$OUT/$name.png" >/dev/null 2>&1 && echo "shot $name"
}

for church in EASTERN_ORTHODOX ORIENTAL_ORTHODOX CATHOLIC; do
  # The first start after the install is slow.
  shot "opening-$church" 12 -tradition $church -agape_hold_opening_ms 1500
done
shot opening-first 6 -opening_seen "<false/>" -welcome_seen "<false/>" -agape_hold_opening_ms 1800
EO=(-tradition EASTERN_ORTHODOX)
OO=(-tradition ORIENTAL_ORTHODOX)
shot prayer 10 "${EO[@]}" -agape_open_link agape://prayer
shot prayer-dark 10 "${OO[@]}" -theme_mode DARK -agape_open_link agape://prayer
shot prayer-solid 10 -tradition CATHOLIC -liquid_glass "<false/>" -agape_open_link agape://prayer
shot hour-full 10 "${OO[@]}" -agape_open_link agape://prayer/vespers
shot hour-ask 10 "${OO[@]}" -agape_open_link agape://prayer/vespers -agape_short_hour ASK
shot hour-short-dark 10 "${OO[@]}" -theme_mode DARK -agape_open_link agape://prayer/compline -agape_short_hour YES
shot rope 9 "${EO[@]}" -agape_open_link agape://rope -rope.count "33|12|0"
shot rope-dark 9 "${OO[@]}" -theme_mode DARK -agape_open_link agape://rope -rope.count "100|37|1"
shot rosary 9 -tradition CATHOLIC -agape_open_link agape://prayer/rosary -agape_rosary_step 24
shot rosary-dark 9 -tradition CATHOLIC -theme_mode DARK -agape_open_link agape://prayer/rosary -agape_rosary_step 24
shot door-crossed 9 -tradition CATHOLIC -agape_hold_church CATHOLIC -agape_hold_church_ms 1200
shot door-sliding 9 -tradition CATHOLIC -agape_hold_church CATHOLIC -agape_hold_church_ms 2400
shot door-turned 9 -tradition CATHOLIC -agape_hold_church CATHOLIC -agape_hold_church_ms 3200
shot home 9 -tradition EASTERN_ORTHODOX
shot reader-open 9 -tradition EASTERN_ORTHODOX -agape_open_link agape://bible/GEN/1
shot reader-tapped 11 -tradition EASTERN_ORTHODOX -agape_open_link agape://bible/GEN/1 -agape_open_link_delay 5
shot reader-folded 9 -tradition EASTERN_ORTHODOX -agape_open_link "agape://bible/GEN/1?verse=12" -agape_reader_folded YES
shot reader-open-solid 9 -tradition EASTERN_ORTHODOX -agape_open_link agape://bible/GEN/1 -liquid_glass "<false/>"
shot reader-folded-dark 9 -tradition EASTERN_ORTHODOX -theme_mode DARK -agape_open_link "agape://bible/GEN/1?verse=12" -agape_reader_folded YES
shot reader-end 9 -tradition EASTERN_ORTHODOX -agape_open_link "agape://bible/PSA/117?verse=2"
ls -la "$OUT"

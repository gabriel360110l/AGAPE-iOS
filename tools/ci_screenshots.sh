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
      -prayer_intro_seen YES -tour_seen "(HOME,BIBLE,PRAYER,CALENDAR,SEARCH,ME)")
ACCOUNT=(-agape_dev_auth_email ci@agape.invalid)

# start <name> <seconds to wait> <launch arguments…>: opens where the app was closed, as for a reader.
start() {
  local name=$1 wait=$2
  shift 2
  xcrun simctl terminate "$SIM" "$BID" 2>/dev/null || true
  xcrun simctl launch "$SIM" "$BID" "${BASE[@]}" "$@" >/dev/null
  sleep "$wait"
  xcrun simctl io "$SIM" screenshot "$OUT/$name.png" >/dev/null 2>&1 && echo "shot $name"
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
  start "$name" 8 "${ACCOUNT[@]}" -last_place "<data>$place</data>" "$@"
}

EO=(-tradition EASTERN_ORTHODOX)
OO=(-tradition ORIENTAL_ORTHODOX)
CA=(-tradition CATHOLIC)
DARK=(-theme_mode DARK)

# The start of the app. The first start after the install is slow.
shot splash 14 "${EO[@]}" -agape_hold_splash_ms 260
shot splash-done 6 "${EO[@]}" -agape_hold_splash_ms 519
shot opening-first 6 -opening_seen "<false/>" -welcome_seen "<false/>" -agape_hold_opening_ms 1600
shot opening-replay 6 "${OO[@]}" -opening_replay "<true/>" -agape_hold_opening_ms 1500
start account 7 "${EO[@]}" -last_place none -account_step_done "<false/>"
shot home 8 "${EO[@]}"
shot home-dark 8 "${OO[@]}" "${DARK[@]}"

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
page prayer-further prayer '[]' "${EO[@]}" -agape_page_at 0.4
page struggles prayer '[{"struggles":{}}]' "${EO[@]}"
page struggles-dark prayer '[{"struggles":{}}]' "${CA[@]}" "${DARK[@]}" -agape_page_at 1
page struggle prayer '[{"struggles":{}},{"struggle":{"_0":"depression"}}]' "${EO[@]}"
page struggle-end prayer '[{"struggles":{}},{"struggle":{"_0":"depression"}}]' "${EO[@]}" -agape_page_at 1
shot hour-full 8 "${OO[@]}" -agape_open_link agape://prayer/vespers

# The reader, and closing the app in a chapter and opening it again: the same verse on top, nothing lit.
shot reader-open 8 "${EO[@]}" -agape_open_link agape://bible/GEN/1
shot reader-folded 8 "${EO[@]}" -agape_open_link "agape://bible/GEN/1?verse=12" -agape_reader_folded YES
shot reader-end 8 "${EO[@]}" -agape_open_link "agape://bible/PSA/117?verse=2"
start reader-left 10 "${ACCOUNT[@]}" "${EO[@]}" -agape_open_link "agape://bible/JHN/3?verse=16"
start reader-again 7 "${ACCOUNT[@]}" "${EO[@]}"
ls -la "$OUT"

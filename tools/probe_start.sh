#!/bin/bash
# TEMPORARY: how long the app stays on its logo, and what its main thread does meanwhile.
#     tools/probe_start.sh <simulator-udid> <Debug|Release> <variant>…
set -u
SIM=$1
CONFIG=$2
shift 2
VARIANTS=("$@")
HERE=/tmp/probe
rm -rf $HERE; mkdir -p $HERE
cp tools/probe_start.py $HERE/
HEAD_REV=5cc6b2a
BASE_REV=0f5617e

make() {
  local name=$1 rev=$HEAD_REV
  [ "$name" = base ] && rev=$BASE_REV
  git checkout -q -f "$rev" || exit 1
  python3 $HERE/probe_start.py patch || exit 1
  [ "$name" = nosoft ] && sed -i '' 's/content.scrollEdgeEffectStyle(.soft, for: .top)/content/' AGAPE/UI/Components/ScreenEdges.swift
  local t=$SECONDS
  xcodebuild build -project AGAPE.xcodeproj -scheme AGAPE -configuration "$CONFIG" -destination "id=$SIM" \
    CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO -derivedDataPath /tmp/dd > $HERE/build-$name.log 2>&1 \
    || { grep -E "error:" $HERE/build-$name.log | sort -u | head -20; tail -5 $HERE/build-$name.log; }
  cp -R "/tmp/dd/Build/Products/$CONFIG-iphonesimulator/AGAPE.app" $HERE/$name.app
  echo "built $name ($rev) in $((SECONDS - t)) s"
}
for v in "${VARIANTS[@]}"; do make "$v"; done
FIRST=${VARIANTS[0]}
BID=$(/usr/libexec/PlistBuddy -c "Print CFBundleIdentifier" "$HERE/$FIRST.app/Info.plist")

xcrun simctl boot "$SIM" 2>/dev/null || true
xcrun simctl bootstatus "$SIM" -b >/dev/null
echo "booted at $SECONDS s"
BASE=(-welcome_seen YES -terms_accepted YES -style NAVY_CREAM -theme_mode LIGHT -language nl -opening_seen YES
      -prayer_intro_seen YES -tour_seen "(HOME,BIBLE,PRAYER,CALENDAR,SEARCH,ME)" -tradition EASTERN_ORTHODOX)
ACCOUNT=(-agape_dev_auth_email ci@agape.invalid)

# measure <variant> <scenario> <arguments…>
measure() {
  local v=$1 n=$2
  shift 2
  xcrun simctl terminate "$SIM" "$BID" 2>/dev/null
  xcrun simctl launch --console-pty "$SIM" "$BID" "${BASE[@]}" "$@" > $HERE/out.txt 2>&1 &
  local console=$!
  sleep 13
  xcrun simctl terminate "$SIM" "$BID" 2>/dev/null
  wait $console
  echo "$v $n: $(grep -a TIMING $HERE/out.txt | tr -d '\r' | sed 's/TIMING //' | tr '\n' ';' | cut -c1-900)"
}

# pictures <variant> <arguments…>: the size of the screen's picture, moment by moment (the logo alone is about 139 kB).
pictures() {
  local v=$1 line=""
  shift
  xcrun simctl terminate "$SIM" "$BID" 2>/dev/null
  xcrun simctl launch "$SIM" "$BID" "${BASE[@]}" "$@" >/dev/null
  local t0=$(python3 -c 'import time; print(time.time())')
  for i in $(seq 1 14); do
    xcrun simctl io "$SIM" screenshot $HERE/p.png >/dev/null 2>&1
    line="$line $(python3 -c "import time,os; print(f'{time.time()-$t0:.1f}s={os.path.getsize(\"$HERE/p.png\")//1024}k')")"
    sleep 0.4
  done
  echo "$v pictures:$line"
}

hogs() { top -l 2 -n 14 -o cpu -stats pid,command,cpu,time 2>/dev/null | tail -14; }

for round in 1 2 3; do
  echo "== round $round at $SECONDS s"
  hogs
  for v in "${VARIANTS[@]}"; do
    xcrun simctl install "$SIM" "$HERE/$v.app"
    measure "$v" first "${ACCOUNT[@]}" -last_place none
    measure "$v" home "${ACCOUNT[@]}" -last_place none
    measure "$v" account -last_place none -account_step_done "<false/>"
    pictures "$v" "${ACCOUNT[@]}" -last_place none
  done
done

# What the main thread does during a start.
for v in "${VARIANTS[@]}"; do
  xcrun simctl install "$SIM" "$HERE/$v.app"
  xcrun simctl launch "$SIM" "$BID" "${BASE[@]}" "${ACCOUNT[@]}" -last_place none >/dev/null
  sleep 8
  xcrun simctl terminate "$SIM" "$BID" 2>/dev/null
  PID=$(xcrun simctl launch "$SIM" "$BID" "${BASE[@]}" "${ACCOUNT[@]}" -last_place none | awk '{print $NF}')
  sudo sample "$PID" 7 5 -mayDie -file $HERE/sample-$v.txt >/dev/null 2>&1
  echo "== main thread of $v"
  python3 $HERE/probe_start.py sample $HERE/sample-$v.txt
done
hogs

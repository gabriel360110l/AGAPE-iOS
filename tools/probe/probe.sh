#!/bin/bash
# TEMPORARY: does the start of the app wait for the system's services (iOS 27)? "after" is the app as it is now, "before"
# the same app without the change in fix.patch.
#     tools/probe/probe.sh <simulator-udid>
set -u
SIM=$1
HERE=/tmp/probe; rm -rf $HERE; mkdir -p $HERE
cp tools/probe/beats.py $HERE/

cp tools/probe/Beats.swift AGAPE/App/Beats.swift
python3 - <<'PY'
def swap(path, old, new):
    s = open(path).read()
    assert s.count(old) == 1, (path, s.count(old), old)
    open(path, "w").write(s.replace(old, new))
swap("AGAPE/App/AgapeApp.swift", "        Fonts.registerRestInBackground()\n", "        Beats.start()\n        Fonts.registerRestInBackground()\n")
r = "AGAPE/App/RootView.swift"
swap(r, "        revealed = true\n", "        revealed = true\n        Beats.mark(\"REVEALED\")\n")
swap(r, "        splash = false\n", "        splash = false\n        Beats.mark(\"GONE\")\n")
PY

build() {
  local t=$SECONDS
  xcodebuild build -project AGAPE.xcodeproj -scheme AGAPE -destination "id=$SIM" CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO \
    -derivedDataPath /tmp/dd > $HERE/build.log 2>&1 || { grep -E "error:" $HERE/build.log | sort -u | head -20; tail -5 $HERE/build.log; }
  cp -R /tmp/dd/Build/Products/Debug-iphonesimulator/AGAPE.app "$HERE/$1.app"
  echo "built $1 in $((SECONDS - t)) s"
}
build after
git apply -R tools/probe/fix.patch || exit 1
build before
name() { /usr/libexec/PlistBuddy -c "$1" "$2/Info.plist"; }
AFTER=$(name "Print CFBundleIdentifier" $HERE/after.app)
BEFORE=probe.before
name "Set CFBundleIdentifier $BEFORE" $HERE/before.app
for x in $HERE/before.app/PlugIns/*.appex; do name "Set CFBundleIdentifier $BEFORE.widgets" "$x"; done

xcrun simctl boot "$SIM" 2>/dev/null || true
xcrun simctl bootstatus "$SIM" -b >/dev/null
BOOTED=$SECONDS
echo "booted at $SECONDS s"
xcrun simctl install "$SIM" $HERE/after.app
xcrun simctl install "$SIM" $HERE/before.app
echo "installed $((SECONDS - BOOTED)) s after the boot"
BASE=(-welcome_seen YES -terms_accepted YES -style NAVY_CREAM -theme_mode LIGHT -language nl -opening_seen YES -prayer_intro_seen YES
      -tour_seen "(HOME,BIBLE,PRAYER,CALENDAR,SEARCH,ME)" -tradition EASTERN_ORTHODOX -agape_dev_auth_email ci@agape.invalid -last_place none)

# run <before|after> <note>: one start of 14 seconds.
run() {
  local id=$AFTER
  [ "$1" = before ] && id=$BEFORE
  xcrun simctl launch --console-pty "$SIM" "$id" "${BASE[@]}" > $HERE/out.txt 2>&1 &
  local console=$!
  sleep 14
  xcrun simctl terminate "$SIM" "$id" 2>/dev/null
  wait $console
  python3 $HERE/beats.py "$1 at $((SECONDS - BOOTED)) s after the boot$2" $HERE/out.txt | xcrun swift-demangle --simplified
}

echo "== as it goes, straight after the boot"
for i in 1 2 3; do run after ""; run before ""; done

# The service made as slow as it can be: standing still for the length of a start.
daemon() { ps -axo pid=,command= | grep "RuntimeRoot.*/$1" | grep -v grep | awk '{print $1}'; }
for service in usernotificationsd chronod; do
  echo "== with $service standing still"
  ps -axo pid=,command= | grep "/$service" | grep -v grep | cut -c1-200
  for v in before after; do
    PIDS=$(daemon $service)
    [ -z "$PIDS" ] && continue
    kill -STOP $PIDS
    ( sleep 40; kill -CONT $PIDS 2>/dev/null ) &
    run $v ", $service stopped"
    kill -CONT $PIDS
    sleep 3
  done
done
echo "== and at rest"
run after ""; run before ""

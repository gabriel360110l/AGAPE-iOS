#!/bin/bash
# TEMPORARY: why the app stays on its logo in the first minutes after the simulator has started (iOS 27).
#     tools/probe/probe.sh <simulator-udid>
set -u
SIM=$1
HERE=/tmp/probe; rm -rf $HERE; mkdir -p $HERE/mini.app
cp tools/probe/beats.py $HERE/

# The app, with the beats in it.
cp tools/probe/Beats.swift AGAPE/App/Beats.swift
python3 - <<'PY'
def swap(path, old, new):
    s = open(path).read()
    assert s.count(old) == 1, (path, s.count(old), old)
    open(path, "w").write(s.replace(old, new))
swap("AGAPE/App/AgapeApp.swift", "        Fonts.registerRestInBackground()\n", "        Beats.start()\n        Fonts.registerRestInBackground()\n")
r = "AGAPE/App/RootView.swift"
swap(r, "    private func reveal() async {\n", "    private func reveal() async {\n        Beats.mark(\"TASK\")\n")
swap(r, "        revealed = true\n", "        revealed = true\n        Beats.mark(\"REVEALED\")\n")
swap(r, "        splash = false\n", "        splash = false\n        Beats.mark(\"GONE\")\n")
PY
xcodebuild build -project AGAPE.xcodeproj -scheme AGAPE -destination "id=$SIM" CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO \
  -derivedDataPath /tmp/dd > $HERE/build.log 2>&1 || { grep -E "error:" $HERE/build.log | sort -u | head -20; tail -5 $HERE/build.log; }
APP=/tmp/dd/Build/Products/Debug-iphonesimulator/AGAPE.app
BID=$(/usr/libexec/PlistBuddy -c "Print CFBundleIdentifier" "$APP/Info.plist")

# The empty app.
SDK=$(xcrun --sdk iphonesimulator --show-sdk-path)
xcrun swiftc -parse-as-library -swift-version 5 -sdk "$SDK" -target "$(uname -m)-apple-ios18.0-simulator" \
  tools/probe/Mini.swift tools/probe/Beats.swift -o $HERE/mini.app/mini 2>&1 | grep error: 
cat > $HERE/mini.app/Info.plist <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>probe.mini</string><key>CFBundleExecutable</key><string>mini</string>
<key>CFBundleName</key><string>mini</string><key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleVersion</key><string>1</string><key>CFBundleShortVersionString</key><string>1</string>
<key>MinimumOSVersion</key><string>18.0</string><key>LSRequiresIPhoneOS</key><true/>
<key>UILaunchScreen</key><dict/><key>UIApplicationSceneManifest</key><dict><key>UIApplicationSupportsMultipleScenes</key><false/></dict>
</dict></plist>
PLIST
codesign -s - --force $HERE/mini.app 2>&1 | tail -1
echo "built at $SECONDS s, booting"
xcrun simctl boot "$SIM" 2>/dev/null || true
xcrun simctl bootstatus "$SIM" -b >/dev/null
BOOTED=$SECONDS
echo "booted at $SECONDS s"
xcrun simctl install "$SIM" "$APP"
xcrun simctl install "$SIM" $HERE/mini.app
BASE=(-welcome_seen YES -terms_accepted YES -style NAVY_CREAM -theme_mode LIGHT -language nl -opening_seen YES -prayer_intro_seen YES
      -tour_seen "(HOME,BIBLE,PRAYER,CALENDAR,SEARCH,ME)" -tradition EASTERN_ORTHODOX -agape_dev_auth_email ci@agape.invalid -last_place none)

says() { xcrun simctl spawn "$SIM" log show --last "$1" --style compact --predicate "$2" 2>/dev/null; }

# run <name> <bundle id> <seconds> <arguments…>: one start; its beats summed up.
run() {
  local name=$1 id=$2 wait=$3
  shift 3
  xcrun simctl terminate "$SIM" "$id" 2>/dev/null
  xcrun simctl launch --console-pty "$SIM" "$id" "$@" > $HERE/out.txt 2>&1 &
  local console=$!
  sleep "$wait"
  PID=$(pgrep -nf "$name.app/$name" | tail -1)
  STUCK=0
  if [ "$name" = AGAPE ] && ! grep -aq "BEAT GONE" $HERE/out.txt; then STUCK=1; fi
  [ -n "$PID" ] && ps -o pid,stat,time -p "$PID" | tail -1
  if [ $STUCK = 1 ] && [ "$TOLD" -lt 2 ]; then
    TOLD=$((TOLD + 1))
    echo "-- all threads of the app that does not go on"
    sudo sample "$PID" 2 10 -mayDie -file $HERE/sample.txt >/dev/null 2>&1
    sed -n '/Call graph:/,/Total number in stack/p' $HERE/sample.txt | grep -v "^$" | cut -c1-170 | head -260
    echo "-- runningboardd"
    says 40s 'process == "runningboardd"' | grep -a "$id\|\[$PID\]\|:$PID" | grep -aiv "assertion.*invalidat" | cut -c1-330 | tail -60
    echo "-- SpringBoard"
    says 40s 'process == "SpringBoard"' | grep -a "$id" | cut -c1-330 | tail -40
  fi
  xcrun simctl terminate "$SIM" "$id" 2>/dev/null
  wait $console
  python3 $HERE/beats.py "$name at $((SECONDS - BOOTED)) s after the boot" $HERE/out.txt
}

TOLD=0
good=0
while [ $good -lt 3 ] && [ $((SECONDS - BOOTED)) -lt 900 ]; do
  run mini probe.mini 10
  run AGAPE "$BID" 14 "${BASE[@]}"
  if [ $STUCK = 0 ]; then good=$((good + 1)); else good=0; fi
done
top -l 2 -n 12 -o cpu -stats pid,command,cpu,time 2>/dev/null | tail -12

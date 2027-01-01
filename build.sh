#!/bin/sh
set -eu
cd "$(dirname "$0")"
app="$PWD/内键锁.app"
mkdir -p "$app/Contents/MacOS"
cat > "$app/Contents/Info.plist" <<'PLIST'
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>local.internalkeylock.app</string>
<key>CFBundleName</key><string>内键锁</string>
<key>CFBundleExecutable</key><string>InternalKeyLock</string>
<key>CFBundleVersion</key><string>1</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>LSUIElement</key><true/>
</dict></plist>
PLIST
clang -fobjc-arc -Wall -O2 main.m -framework Cocoa -framework IOKit -o "$app/Contents/MacOS/InternalKeyLock"
codesign --force --options runtime -s - "$app"
codesign --verify --strict "$app"
"$app/Contents/MacOS/InternalKeyLock" --check
hash=$(codesign -dv --verbose=4 "$app" 2>&1 | sed -n 's/^CDHash=//p')
test "${#hash}" = 40
clang -fobjc-arc -Wall -O2 -DCLIENT_UID="$(id -u)" -DCLIENT_HASH="\"$hash\"" service.m -framework Foundation -framework IOKit -o service
codesign -f --options runtime -s - -i local.internalkeylock.service service
plutil -lint service.plist
./service --check

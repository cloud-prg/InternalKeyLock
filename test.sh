#!/bin/sh
set -eu
cd "$(dirname "$0")"
d=$(mktemp -d /tmp/KeyLockTest.XXXXXX)
cp keyboard.h service.m service.plist main.m build.sh "$d"
cd "$d"
sed -i '' 's/local.internalkeylock.service/local.internalkeylock.test/g' service.plist keyboard.h
sed -i '' "s|/Library/PrivilegedHelperTools/local.internalkeylock.test|$d/service|" service.plist
sed -i '' 's/XPC_CONNECTION_MACH_SERVICE_PRIVILEGED/0/g' main.m
sed -i '' '/if (geteuid()/d;s/result=IOHIDDeviceOpen(d,kIOHIDOptionsTypeSeizeDevice);/result=0;/; /IOHIDDeviceClose/d' service.m
sh build.sh
launchctl bootstrap gui/$(id -u) "$d/service.plist"
trap 'launchctl bootout gui/$(id -u)/local.internalkeylock.test' EXIT
./内键锁.app/Contents/MacOS/InternalKeyLock --probe
"./内键锁.app/Contents/MacOS/InternalKeyLock" --window-test

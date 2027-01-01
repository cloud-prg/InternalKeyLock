#!/bin/sh
set -eu
cd "$(dirname "$0")"
if [ "$(id -u)" = 0 ]; then echo '请用当前登录用户运行，不要用 sudo 启动安装脚本。' >&2; exit 1; fi
sh build.sh
d=$(mktemp -d /private/tmp/KeyLockPkg.XXXXXX)
name=local.internalkeylock.service
bundle="/Library/Application Support/InternalKeyLock/内键锁服务.app"
target="$d/root$bundle/Contents"
mkdir -p "$target/MacOS" "$d/root/Library/LaunchDaemons"
cp service "$target/MacOS/KeyLockService"
cat > "$target/Info.plist" <<'PLIST'
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>local.internalkeylock.service</string>
<key>CFBundleExecutable</key><string>KeyLockService</string>
<key>CFBundleName</key><string>内键锁服务</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleVersion</key><string>1</string>
<key>LSBackgroundOnly</key><true/>
</dict></plist>
PLIST
codesign -f -s - --options runtime "$d/root$bundle"
codesign --verify --strict "$d/root$bundle"
sed "s|/Library/PrivilegedHelperTools/$name|$bundle/Contents/MacOS/KeyLockService|" service.plist > "$d/root/Library/LaunchDaemons/$name.plist"
pkgbuild --root "$d/root" --identifier local.internalkeylock.pkg --version 1 --ownership recommended "$d/KeyLock.pkg"
hash=$(shasum -a 256 "$d/KeyLock.pkg" | cut -d' ' -f1)
cmd="set -eu
export PATH=/usr/bin:/bin:/usr/sbin:/sbin
cd /
launchctl bootout system/$name 2>/dev/null || true
t=\$(mktemp -d /private/var/root/KeyPkg.XXXXXX)
install -m 600 '$d/KeyLock.pkg' \"\$t/KeyLock.pkg\"
test \"\$(shasum -a 256 \"\$t/KeyLock.pkg\" | cut -d' ' -f1)\" = '$hash'
installer -pkg \"\$t/KeyLock.pkg\" -target /
rm \"\$t/KeyLock.pkg\"
rmdir \"\$t\"
launchctl bootstrap system /Library/LaunchDaemons/$name.plist
sleep 3
if ! launchctl print system/$name | grep -q 'state = running'; then
 launchctl bootout system/$name
 rm -f /Library/LaunchDaemons/$name.plist
 exit 1
fi"
osascript - "$cmd" <<'OSA'
on run argv
  do shell script (item 1 of argv) with administrator privileges with prompt "安装内键锁后台服务，让开关控制本机内置键盘。"
end run
OSA
mkdir -p "$HOME/Applications"
ditto 内键锁.app "$HOME/Applications/内键锁.app"
codesign --verify --strict "$HOME/Applications/内键锁.app"
open "$HOME/Applications/内键锁.app"
echo '请在系统设置 → 隐私与安全 → 输入监控中允许「内键锁服务」，然后按 README 重启服务。'

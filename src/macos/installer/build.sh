#!/usr/bin/env bash
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
app="${1:-$root/src/build/macos/Build/Products/Release/MoneyPot.app}"

if [[ $# -eq 0 ]]; then
  if ! xcodebuild -version >/dev/null 2>&1; then
    echo '需要完整的 Xcode，并通过 xcode-select 设为当前开发工具。' >&2
    exit 1
  fi
  (cd "$root/src" && flutter build macos --release)
fi

if [[ ! -d "$app" ]]; then
  echo "找不到应用：$app" >&2
  exit 1
fi

info="$app/Contents/Info.plist"
version="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$info")"
executable="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' "$info")"
for binary in "$app/Contents/MacOS/$executable" \
              "$app/Contents/Frameworks/App.framework/App" \
              "$app/Contents/Frameworks/FlutterMacOS.framework/FlutterMacOS"; do
  lipo "$binary" -verify_arch arm64
  lipo "$binary" -verify_arch x86_64
done
codesign --verify --deep --strict "$app"

out="$root/dist"
name="MoneyPot-$version-macos-universal.dmg"
mkdir -p "$out"
work="$(mktemp -d "$out/.macos.XXXXXX")"
trap 'rm -rf "$work"' EXIT
staging="$work/payload"
mkdir "$staging"
ditto "$app" "$staging/MoneyPot.app"
ln -s /Applications "$staging/Applications"
cp "$root/LICENSE" "$staging/LICENSE.txt"
mkdir "$staging/Third-Party Licenses"
cp "$root/docs/third-party/"*.txt "$staging/Third-Party Licenses/"

hdiutil create -volname 'Money Pot' -srcfolder "$staging" -format UDZO "$work/$name"
hdiutil verify "$work/$name"
(cd "$work" && shasum -a 256 "$name" > "$name.sha256")
mv -f "$work/$name" "$work/$name.sha256" "$out/"
printf '已生成 %s\n' "$out/$name"

#!/bin/zsh
set -euo pipefail

root_dir="${0:A:h:h}"
app_dir="$root_dir/.build/smart-popup.app"
binary_path="$root_dir/.build/release/smart-popup"

cd "$root_dir"
swift build -c release

if [[ "$app_dir" != "$root_dir/.build/smart-popup.app" ]]; then
    exit 1
fi

rm -rf "$app_dir"
mkdir -p "$app_dir/Contents/MacOS" "$app_dir/Contents/Resources"
cp "$binary_path" "$app_dir/Contents/MacOS/smart-popup"
cp "$root_dir/Resources/Info.plist" "$app_dir/Contents/Info.plist"
codesign --force --deep --sign - "$app_dir"
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$app_dir"

print "$app_dir"

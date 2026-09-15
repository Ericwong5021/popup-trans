#!/bin/zsh
set -euo pipefail

root_dir="${0:A:h:h}"
app_dir="$root_dir/.build/Cliky.app"
binary_path="$root_dir/.build/release/Cliky"

cd "$root_dir"
swift build -c release

if [[ "$app_dir" != "$root_dir/.build/Cliky.app" ]]; then
    exit 1
fi

rm -rf "$app_dir"
mkdir -p "$app_dir/Contents/MacOS" "$app_dir/Contents/Resources"
cp "$binary_path" "$app_dir/Contents/MacOS/Cliky"
cp "$root_dir/Resources/Info.plist" "$app_dir/Contents/Info.plist"
cp "$root_dir/Resources/Brand/Cliky.icns" "$app_dir/Contents/Resources/Cliky.icns"
cp "$root_dir/Resources/Brand/ClikyTemplate.png" "$app_dir/Contents/Resources/ClikyTemplate.png"
codesign --force --deep --sign - "$app_dir"
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$app_dir"

print "$app_dir"

#!/bin/zsh
# Builds "Naadi Notch.app" with only the Xcode Command Line Tools.
#
#   scripts/build-app.sh            build into build/
#   scripts/build-app.sh install    also copy to ~/Applications and open it
#
# With full Xcode, open boringNotch.xcodeproj instead. That build also carries the
# upstream translations, which need Xcode's string compiler; this one is English.
set -euo pipefail
root=${0:A:h:h}
clt=$root/scripts/clt
app="$root/build/Naadi Notch.app"
id=com.naadinotch.app

# From the macOS 27 SDK on, @State is a macro whose plugin ships only with Xcode.
if ! /usr/bin/xcrun --find xcodebuild >/dev/null 2>&1 || ! xcodebuild -version >/dev/null 2>&1; then
    sdks=(/Library/Developer/CommandLineTools/SDKs/MacOSX26*.sdk(N) /Library/Developer/CommandLineTools/SDKs/MacOSX15*.sdk(N))
    (( $#sdks )) || { echo "Needs a macOS 15 or 26 SDK, or full Xcode."; exit 1; }
    export SDKROOT=${sdks[1]}
fi

# #Preview also needs an Xcode-only plugin, so previews are removed from copies of
# the sources. The originals are not touched.
rm -rf "$clt/Sources"
mkdir -p "$clt/Sources/NaadiNotch"
rsync -a --include='*/' --include='*.swift' --exclude='*' "$root/boringNotch/" "$clt/Sources/NaadiNotch/"
rsync -a --include='*.swift' --exclude='*' "$root/BoringNotchXPCHelper/" "$clt/Sources/BoringNotchXPCHelper/"
swift package --package-path "$clt" resolve
python3 "$root/scripts/prepare_sources.py" "$root" "$clt/Sources/NaadiNotch" "$clt/.build/checkouts/KeyboardShortcuts/Sources"
swift build --build-system native -c release --package-path "$clt"
out=$(swift build --build-system native -c release --package-path "$clt" --show-bin-path)

rm -rf "$app"
mkdir -p "$app/Contents/"{MacOS,Frameworks,Resources,XPCServices}
cp "$out/NaadiNotch" "$app/Contents/MacOS/Naadi Notch"
for framework in "$out"/*.framework(N) "$root/mediaremote-adapter/MediaRemoteAdapter.framework"; do
    ditto "$framework" "$app/Contents/Frameworks/${framework:t}"
done
for bundle in "$out"/*.bundle(N); do ditto "$bundle" "$app/Contents/Resources/${bundle:t}"; done
cp "$root/mediaremote-adapter/mediaremote-adapter.pl" "$root/mediaremote-adapter/MediaRemoteAdapterTestClient" "$root/boringNotch/boring.m4a" "$app/Contents/Resources/"
python3 "$root/scripts/loose_assets.py" "$root/boringNotch/Assets.xcassets" "$app/Contents/Resources"

plist() { /usr/libexec/PlistBuddy -c "$1" "$2" >/dev/null }
version=$(sed -n 's/.*MARKETING_VERSION = \(.*\);/\1/p' "$root/boringNotch.xcodeproj/project.pbxproj" | sort -V | tail -1)
info="$app/Contents/Info.plist"
cp "$root/boringNotch/Info.plist" "$info"
for pair in "CFBundleIdentifier $id" "CFBundleName Naadi Notch" "CFBundleDisplayName Naadi Notch" "CFBundleExecutable Naadi Notch" \
    "CFBundlePackageType APPL" "CFBundleIconFile AppIcon" "CFBundleShortVersionString $version" "CFBundleVersion 1" "LSMinimumSystemVersion 14.0" \
    "NSAppleEventsUsageDescription This app uses AppleEvents to control music" \
    "NSCalendarsUsageDescription This app uses the calendar to display your calendar events" \
    "NSCameraUsageDescription This app uses the camera to display a live camera view" \
    "NSCalendarsFullAccessUsageDescription This app uses the calendar to display your calendar events" \
    "NSRemindersFullAccessUsageDescription This app uses Reminders to display your scheduled reminder in the calendar" \
    "NSRemindersUsageDescription This app uses Reminders to display your scheduled reminder in the calendar"; do
    plist "Add :${pair%% *} string ${pair#* }" "$info"
done
plist "Add :LSUIElement bool true" "$info"

xpc="$app/Contents/XPCServices/BoringNotchXPCHelper.xpc"
mkdir -p "$xpc/Contents/MacOS"
cp "$out/BoringNotchXPCHelper" "$xpc/Contents/MacOS/"
cp "$root/BoringNotchXPCHelper/Info.plist" "$xpc/Contents/Info.plist"
for pair in "CFBundleIdentifier $id.BoringNotchXPCHelper" "CFBundleName BoringNotchXPCHelper" "CFBundleExecutable BoringNotchXPCHelper" \
    "CFBundlePackageType XPC!" "CFBundleShortVersionString $version" "CFBundleVersion 1"; do
    plist "Add :${pair%% *} string ${pair#* }" "$xpc/Contents/Info.plist"
done

# Local signature. No Apple account is needed to run it on this Mac.
entitlements=$root/build/app.entitlements
sed "s/\$(PRODUCT_BUNDLE_IDENTIFIER)/$id/" "$root/boringNotch/boringNotch.entitlements" > "$entitlements"
chmod -R u+w "$app"
xattr -cr "$app"
for framework in "$app/Contents/Frameworks/"*.framework; do codesign --force --deep --sign - "$framework"; done
codesign --force --sign - "$app/Contents/Resources/MediaRemoteAdapterTestClient"
codesign --force --sign - "$xpc"
codesign --force --sign - --entitlements "$entitlements" "$app"
codesign --verify --deep --strict "$app"
echo "Built $app"

if [[ ${1:-} == install ]]; then
    mkdir -p ~/Applications
    pkill -x "Naadi Notch" || true
    rm -rf ~/Applications/"Naadi Notch.app"
    ditto "$app" ~/Applications/"Naadi Notch.app"
    open ~/Applications/"Naadi Notch.app"
fi

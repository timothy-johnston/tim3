#!/bin/zsh -f
set -euo pipefail
repo="${0:A:h:h}"
app=/Applications/tim3.app
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
cd "$repo"

if pgrep -x tim3 >/dev/null; then
    print -u2 "tim3 is running. Quit it, then run this script again."
    exit 1
fi

if [[ ! -d Vendor/GhosttyKit.xcframework ]]; then
    scripts/build-libghostty.sh
fi

xcodebuild build \
    -project tim3.xcodeproj \
    -scheme tim3 \
    -configuration Release \
    -destination 'platform=macOS,arch=arm64' \
    -derivedDataPath build/DerivedData \
    -quiet \
    TIM3_BUNDLE_ID_SUFFIX= \
    CURRENT_PROJECT_VERSION="$(git rev-list --count HEAD)"

rm -rf "$app"
ditto build/DerivedData/Build/Products/Release/tim3.app "$app"
rm -rf build/DerivedData/Build/Products/Release/tim3.app
print "Installed $app"

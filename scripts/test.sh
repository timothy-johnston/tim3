#!/bin/zsh -f
set -euo pipefail
repo="${0:A:h:h}"
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
cd "$repo"
swift test --package-path Packages/Tim3Core
xcodebuild test \
    -project tim3.xcodeproj \
    -scheme tim3 \
    -destination 'platform=macOS,arch=arm64' \
    -derivedDataPath build/TestDerivedData.noindex \
    -resultBundlePath "build/TestResults-$(date +%Y%m%d-%H%M%S).xcresult" \
    -test-timeouts-enabled YES \
    -default-test-execution-time-allowance 120 \
    "$@"

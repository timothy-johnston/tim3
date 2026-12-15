#!/bin/zsh -f
set -euo pipefail
repo="${0:A:h:h}"
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
demo="$repo/build/demo"
out="$repo/build/readme"
helper="$repo/build/window-id"
derived="$repo/build/TestDerivedData.noindex"
binary="$derived/Build/Products/Debug/tim3.app/Contents/MacOS/tim3"
requests="$HOME/Library/Containers/io.github.timothy-johnston.tim3.uitests.xctrunner/Data/tmp/tim3-readme"

"$repo/scripts/make-demo-env.sh" "$demo" > /dev/null
xcrun swiftc -O "$repo/scripts/window-id.swift" -o "$helper"
rm -rf "$out" "$requests"
mkdir -p "$out"

capture() {
    while true; do
        for request in "$requests"/*.request(N); do
            name="${request:t:r}"
            if [[ "$name" == reply ]]; then
                cat "$demo/reply.jsonl" >> "$(<"$demo/reply-target")"
            elif pid="$(pgrep -n -f "$binary")" && window="$("$helper" "$pid")"; then
                screencapture -x -l"$window" "$out/$name.png"
            fi
            rm -f -- "$request"
        done
        sleep 0.2
    done
}
capture &
capturer=$!
trap 'kill $capturer 2> /dev/null' EXIT

TEST_RUNNER_TIM3_DEMO_DIR="$demo" xcodebuild test \
    -project "$repo/tim3.xcodeproj" \
    -scheme tim3 \
    -destination 'platform=macOS,arch=arm64' \
    -derivedDataPath "$derived" \
    -only-testing:tim3UITests/ReadmeScreenshotTests \
    "$@"

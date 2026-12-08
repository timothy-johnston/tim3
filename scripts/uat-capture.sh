#!/bin/zsh -f
repo="${0:A:h:h}"
requests="$HOME/Library/Containers/io.github.timothy-johnston.tim3.uitests.xctrunner/Data/tmp/tim3-uat"
out="$repo/build/uat"
mkdir -p "$out"
while true; do
    for request in "$requests"/*.request(N); do
        rect="$(<"$request")"
        name="${request:t:r}"
        screencapture -x -R"$rect" "$out/$name.png"
        rm -f -- "$request"
    done
    sleep 0.2
done

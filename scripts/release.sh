#!/bin/zsh -f
set -euo pipefail
repo="${0:A:h:h}"
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
cd "$repo"

fail() {
    print -u2 "$1"
    exit 1
}

version=${1:-}
[[ $version =~ '^[0-9]+\.[0-9]+\.[0-9]+$' ]] || fail "Usage: scripts/release.sh <version>, for example 0.2.0."

github=timothy-johnston/tim3
tag=v$version
sparkle=build/DerivedData/SourcePackages/artifacts/sparkle/Sparkle/bin
built=build/DerivedData/Build/Products/Release/tim3.app
zip=build/release/tim3-$version.zip

[[ $(git branch --show-current) == main ]] || fail "Release from main."
[[ -z $(git status --porcelain) ]] || fail "Commit your changes first."
git remote get-url origin >/dev/null 2>&1 || fail "The repository has no origin remote."
git rev-parse -q --verify "refs/tags/$tag" >/dev/null && fail "Tag $tag exists."

notes=$(awk -v heading="## $version" '
    $0 == heading { found = 1; next }
    found && /^## / { exit }
    found { print }
' CHANGELOG.md)
[[ -n ${notes//[[:space:]]/} ]] || fail "CHANGELOG.md has no section headed \"## $version\"."

sed -i '' -E "s/MARKETING_VERSION = [^;]+;/MARKETING_VERSION = $version;/" tim3.xcodeproj/project.pbxproj
git diff --quiet || git commit -q -am "Release $version"
build=$(git rev-list --count HEAD)

[[ -d Vendor/GhosttyKit.xcframework ]] || scripts/build-libghostty.sh

xcodebuild build \
    -project tim3.xcodeproj \
    -scheme tim3 \
    -configuration Release \
    -destination 'platform=macOS,arch=arm64' \
    -derivedDataPath build/DerivedData \
    -quiet \
    TIM3_BUNDLE_ID_SUFFIX= \
    CURRENT_PROJECT_VERSION="$build"

rm -rf build/release
mkdir -p build/release
ditto -c -k --keepParent "$built" "$zip"
rm -rf "$built"
signature=$("$sparkle/sign_update" "$zip")

git tag "$tag"
git push origin main "$tag"
gh release create "$tag" "$zip" --repo "$github" --title "tim3 $version" --notes "$notes"

item="    <item>
      <title>tim3 $version</title>
      <pubDate>$(LC_ALL=C date -u '+%a, %d %b %Y %H:%M:%S +0000')</pubDate>
      <sparkle:version>$build</sparkle:version>
      <sparkle:shortVersionString>$version</sparkle:shortVersionString>
      <sparkle:minimumSystemVersion>26.0</sparkle:minimumSystemVersion>
      <description sparkle:format=\"markdown\"><![CDATA[
$notes
]]></description>
      <enclosure url=\"https://github.com/$github/releases/download/$tag/tim3-$version.zip\" $signature type=\"application/octet-stream\"/>
    </item>"
feed=$(<appcast.xml)
print -r -- "${feed/  <\/channel>/$item
  </channel>}" > appcast.xml
git commit -q -m "Add $version to the update feed" appcast.xml
git push origin main

print "Released tim3 $version (build $build)."

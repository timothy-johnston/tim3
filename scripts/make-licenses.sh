#!/bin/zsh -f
set -euo pipefail
repo="${0:A:h:h}"
cd "$repo"

ghostty=vendor-build/ghostty-1.4.0
packages=$ghostty/zig-pkg
sparkle=build/DerivedData/SourcePackages/artifacts/sparkle/Sparkle
out=tim3/Resources/Licenses.txt

entry() {
    local name=$1 url=$2
    shift 2
    print -- "================================================================"
    print -- "$name"
    print -- "$url"
    print -- ""
    local file
    for file in "$@"; do
        cat "$file"
        print -- ""
    done
}

package() {
    local name=$1 url=$2 dir=$packages/$3
    shift 3
    entry "$name" "$url" "${@/#/$dir/}"
}

{
    print -- "tim3 is open source under the MIT License. It includes the code and data listed below, each under its own license."
    print -- ""
    entry "tim3" "https://github.com/timothy-johnston/tim3" LICENSE
    entry "Ghostty 1.4.0 (libghostty, shell integration, terminfo)" "https://github.com/ghostty-org/ghostty" Vendor/GHOSTTY-LICENSE
    entry "Zig standard library" "https://ziglang.org" vendor-build/zig-aarch64-macos-0.17.0/LICENSE
    entry "Sparkle" "https://sparkle-project.org" $sparkle/LICENSE
    entry "iTerm2-Color-Schemes (Ghostty's bundled themes)" "https://github.com/mbadolato/iTerm2-Color-Schemes" scripts/licenses/iTerm2-Color-Schemes.txt
    entry "JetBrains Mono" "https://github.com/JetBrains/JetBrainsMono" scripts/licenses/JetBrainsMono-OFL.txt
    package "Symbols Nerd Font" "https://github.com/ryanoasis/nerd-fonts" N-V-__8AAMVLTABmYkLqhZPLXnMl-KyN38R8UVYqGrxqO26s LICENSE
    package "Dear ImGui" "https://github.com/ocornut/imgui" N-V-__8AAEbOfQBnvcFcCX2W5z7tDaN8vaNZGamEQtNOe0UI LICENSE.txt
    entry "Dear Bindings" "https://github.com/dearimgui/dear_bindings" scripts/licenses/dear_bindings.txt
    print -- "================================================================"
    print -- "Portions of this software are copyright (c) 2023 The FreeType Project (https://freetype.org). All rights reserved. tim3 uses FreeType under the FreeType License (FTL)."
    print -- ""
    package "FreeType" "https://freetype.org" N-V-__8AAKLKpwC4H27Ps_0iL3bPkQb-z6ZVSrB-x_3EEkub LICENSE.TXT docs/FTL.TXT
    package "glslang" "https://github.com/KhronosGroup/glslang" N-V-__8AABzkUgISeKGgXAzgtutgJsZc0-kkeqBBscJgMkvy LICENSE.txt
    package "Highway" "https://github.com/google/highway" N-V-__8AAGmZhABbsPJLfbqrh6JTHsXhY6qCaLAQyx25e0XE LICENSE LICENSE-BSD3
    package "libpng" "http://www.libpng.org/pub/png/libpng.html" N-V-__8AAJrvXQCqAT8Mg9o_tk6m0yf5Fz-gCNEOKLyTSerD LICENSE
    package "Oniguruma" "https://github.com/kkos/oniguruma" N-V-__8AAHjwMQDBXnLq3Q2QhaivE0kE2aD138vtX2Bq1g7c COPYING
    package "SPIRV-Cross" "https://github.com/KhronosGroup/SPIRV-Cross" N-V-__8AANb6pwD7O1WG6L5nvD_rNMvnSc9Cpg1ijSlTYywv LICENSE
    package "Wuffs" "https://github.com/google/wuffs" N-V-__8AAP5JWgCGP_AD0teWpa4krRvE9VPZzvviGdbmN4jI LICENSE LICENSE-APACHE LICENSE-MIT
    package "zlib" "https://zlib.net" N-V-__8AAB0eQwD-0MdOEBmz7intriBReIsIDNlukNVoNu6o LICENSE
    package "pixels" "https://github.com/ghostty-org/ghostty" N-V-__8AADYiAAB_80AWnH1AxXC0tql9thT-R-DYO1gBqTLc LICENSE
    package "libxev" "https://github.com/mitchellh/libxev" libxev-0.0.0-86vtc8QQFACz0sVc7U-VDiDIgH-XfBuEY5JpABLjHNpn LICENSE
    package "uucode" "https://github.com/jacobsandlund/uucode" uucode-0.2.0-ZZjBPoGFVgCiflJNFc6Io8xzC67B6PA5bUkk4LT0kCxg LICENSE.md
    package "libvaxis" "https://github.com/rockorager/libvaxis" vaxis-0.6.0-BWNV_MafDAAEzkVUvrW9NFUqnnMUoeHqrs2mecnD6D7w LICENSE
    package "z2d" "https://github.com/vancluever/z2d" z2d-0.13.0-j5P_HgsRFABzZDH54gI35P0OSrg7HFyJwS2bXX5uBdU4 LICENSE COPYING
    package "zf" "https://github.com/natecraddock/zf" zf-0.11.0-OIRy8XCRAAB6FiMwIrtD6FqlagnFwpI6YyOu7bXeYH5J LICENSE
    package "zig-objc" "https://github.com/mitchellh/zig-objc" zig_objc-0.0.0-Ir_Sp_4tAQDXtPi51nW_jD9LOEzBvU9lofwO9Pzi6IB4 LICENSE
    package "zigimg" "https://github.com/zigimg/zigimg" zigimg-0.1.0-8_eo2ri_FwBqF5UYiggLz4IGjHJO_n9-B6gT9Ayqg8G4 LICENSE
} > $out

print "Wrote $out"

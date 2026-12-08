#!/bin/zsh -f
set -euo pipefail

dest="${1:?usage: make-test-env.sh <empty-folder>}"
repo="${0:A:h:h}"
rm -rf "$dest"
mkdir -p "$dest"
dest="${dest:A}"
config="$dest/claude-config"
mkdir -p "$config/projects" "$config/sessions" "$dest/support" "$dest/logs" "$dest/xdg" "$dest/projects"

session() {
    local folder="$1" id="$2" age="$3" template="$4"
    local cwd="$dest/projects/$folder"
    local encoded="$config/projects/${cwd//[^A-Za-z0-9]/-}"
    mkdir -p "$cwd" "$encoded"
    local time="$(date -u -v"$age" +%Y-%m-%dT%H:%M:%S.000Z)"
    sed "s|__CWD__|$cwd|g; s|__ID__|$id|g; s|__TIME__|$time|g" "$repo/TestSupport/sessions/$template.jsonl" > "$encoded/$id.jsonl"
    touch -t "$(date -v"$age" +%Y%m%d%H%M.%S)" "$encoded/$id.jsonl"
}

session alpha 11111111-1111-4111-8111-111111111111 -5M login-bug
session alpha 22222222-2222-4222-8222-222222222222 -3H refactor-auth
session alpha 33333333-3333-4333-8333-333333333333 -2d dark-mode
session alpha 77777777-7777-4777-8777-777777777777 -1M empty
session beta 44444444-4444-4444-8444-444444444444 -1H release-notes
session beta 55555555-5555-4555-8555-555555555555 -2M headless
session gamma 66666666-6666-4666-8666-666666666666 -40d legacy-summary
session deleted 88888888-8888-4888-8888-888888888888 -3M deleted-folder
rm -rf "$dest/projects/deleted"

print -r -- "$dest"

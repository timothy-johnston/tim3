#!/bin/zsh -f
set -euo pipefail

dest="${1:?usage: make-demo-env.sh <empty-folder>}"
rm -rf "$dest"
mkdir -p "$dest"
dest="${dest:A}"
home="$dest/home"
config="$dest/claude-config"
mkdir -p "$config/projects" "$config/sessions" "$dest/support" "$dest/logs" "$dest/xdg"

calls=0

stamp() {
    date -u -v"$1" +%Y-%m-%dT%H:%M:%S.000Z
}

begin() {
    cwd="$home/code/$1"
    id="$2"
    local encoded="$config/projects/${cwd//[^A-Za-z0-9]/-}"
    mkdir -p "$cwd" "$encoded"
    file="$encoded/$id.jsonl"
    : > "$file"
}

emit() {
    jq -cn --arg cwd "$cwd" --arg id "$id" "$@" >> "$file"
}

prompt() {
    emit --arg text "$1" --arg time "$(stamp "$2")" \
        '{type: "user", isSidechain: false, userType: "external", cwd: $cwd, sessionId: $id, version: "2.1.339",
          gitBranch: "main", entrypoint: "cli", timestamp: $time, message: {role: "user", content: $text}}'
}

reply() {
    emit --arg text "$1" --arg time "$(stamp "$2")" \
        '{type: "assistant", isSidechain: false, cwd: $cwd, sessionId: $id, timestamp: $time,
          message: {role: "assistant", stop_reason: "end_turn", content: [{type: "text", text: $text}]}}'
}

tool() {
    calls=$((calls + 1))
    local call="toolu_demo$calls" time="$(stamp "$3")"
    emit --arg name "$1" --arg path "$cwd/$2" --arg call "$call" --arg time "$time" \
        '{type: "assistant", isSidechain: false, sessionId: $id, timestamp: $time,
          message: {role: "assistant", content: [{type: "tool_use", id: $call, name: $name, input: {file_path: $path}}]}}'
    emit --arg call "$call" --arg time "$time" \
        '{type: "user", isSidechain: false, sessionId: $id, timestamp: $time,
          message: {role: "user", content: [{type: "tool_result", tool_use_id: $call, content: "ok"}]}}'
}

recap() {
    emit --arg text "$1" --arg time "$(stamp "$2")" \
        '{type: "system", subtype: "away_summary", content: $text, isMeta: false, timestamp: $time, sessionId: $id}'
}

finish() {
    emit --arg title "$1" '{type: "ai-title", aiTitle: $title, sessionId: $id}'
    if [[ -n "${2:-}" ]]; then
        emit --arg text "$2" '{type: "last-prompt", lastPrompt: $text, sessionId: $id}'
    fi
}

simple() {
    begin "$1" "$2"
    prompt "$4" "$3"
    reply "Done." "$3"
    finish "$5"
}

checkout_prompt="The checkout test fails about one in ten runs on CI. Find out why and fix it."
begin acme-api a1000000-0000-4000-8000-000000000001
prompt "$checkout_prompt" -40M
reply "I'll run the checkout tests in a loop and look at the failures." -39M
tool Read src/orders/checkout.ts -38M
tool Read test/checkout.test.ts -37M
tool Read src/payments/stripe.ts -33M
tool Read src/pricing/daily-price.ts -30M
tool Write test/fake-clock.ts -20M
tool Edit test/checkout.test.ts -18M
tool Edit test/checkout.test.ts -15M
tool Edit src/orders/checkout.ts -12M
tool Edit test/checkout.test.ts -8M
reply "Fixed. The test used the real clock, so an order placed just before midnight got the next day's price and the total check failed. The checkout tests now use a fake clock from test/fake-clock.ts, and the suite passed 50 runs in a row." -4M
recap "You asked why the checkout test fails about one run in ten on CI. The test used the real clock, so an order placed near midnight got the next day's price. I added a fake clock helper and used it in the checkout tests, and the suite then passed 50 runs in a row. Next: decide if the other tests that read the clock should use the helper too." -3M
finish "Fix flaky checkout test" "$checkout_prompt"

begin acme-api a1000000-0000-4000-8000-000000000002
prompt "Add rate limiting to the public endpoints." -3H
reply "I'll start with the middleware that the public routes share." -2H
finish "Add rate limiting to public endpoints" "Add rate limiting to the public endpoints."
jq -cn --arg cwd "$cwd" --arg id "$id" --arg time "$(stamp -1M)" \
    '{type: "assistant", isSidechain: false, cwd: $cwd, sessionId: $id, timestamp: $time,
      message: {role: "assistant", stop_reason: "end_turn",
                content: [{type: "text", text: "Rate limiting is in. Public endpoints allow 100 requests a minute for each key."}]}}' \
    > "$dest/reply.jsonl"
print -r -- "$file" > "$dest/reply-target"

simple acme-api a1000000-0000-4000-8000-000000000003 -1d "Upgrade the database to Postgres 17." "Upgrade to Postgres 17"
simple acme-api a1000000-0000-4000-8000-000000000004 -21d "Try a structured logger." "Try a structured logger"
simple acme-api a1000000-0000-4000-8000-000000000005 -35d "Find the slow query on login." "Find the slow login query"
simple acme-api a1000000-0000-4000-8000-000000000006 -56d "Remove the old feature flags." "Remove old feature flags"
simple web-dashboard b1000000-0000-4000-8000-000000000001 -40M "Add dark mode to the charts." "Dark mode for charts"
simple web-dashboard b1000000-0000-4000-8000-000000000002 -5H "Make the first page load faster." "Speed up first page load"
simple web-dashboard b1000000-0000-4000-8000-000000000003 -3d "The date picker breaks in Safari." "Fix date picker in Safari"
simple ios-app c1000000-0000-4000-8000-000000000001 -1H "Save drafts when the phone is offline." "Offline drafts"
simple ios-app c1000000-0000-4000-8000-000000000002 -2d "The app crashes on launch after the update." "Crash on launch after update"
simple infra d1000000-0000-4000-8000-000000000001 -6d "Write a Terraform module for the job queue." "Terraform module for the job queue"
simple docs-site e1000000-0000-4000-8000-000000000001 -9d "Rewrite the getting started guide." "Rewrite getting started guide"
simple docs-site e1000000-0000-4000-8000-000000000002 -12d "Find and fix the broken links." "Fix broken links"

repo="$home/code/acme-api"
mkdir -p "$repo/src/orders" "$repo/src/payments" "$repo/src/pricing" "$repo/test"
for name in src/orders/checkout.ts src/payments/stripe.ts src/pricing/daily-price.ts test/checkout.test.ts README.md package.json; do
    print -r -- "// $name" > "$repo/$name"
done
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
git -C "$repo" init -q -b main
git -C "$repo" add -A
git -C "$repo" -c user.name="tim3 demo" -c user.email=demo@example.com commit -q -m "Start"
for name in src/orders/checkout.ts test/checkout.test.ts README.md; do
    print -r -- "// changed" >> "$repo/$name"
done
print -r -- "// test/fake-clock.ts" > "$repo/test/fake-clock.ts"

jq -n --arg docs "$home/code/docs-site" '{
    appearance: "light",
    pinnedSessions: ["b1000000-0000-4000-8000-000000000001", "c1000000-0000-4000-8000-000000000001"],
    archivedSessions: ["a1000000-0000-4000-8000-000000000004", "a1000000-0000-4000-8000-000000000005",
                       "a1000000-0000-4000-8000-000000000006"],
    collapsedFolders: [$docs]
}' > "$dest/support/tim3.json"

print -r -- "$dest"

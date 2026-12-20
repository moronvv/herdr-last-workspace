#!/usr/bin/env bash
# Run after building the release binary. Requires Herdr and jq.
set -euo pipefail

root=$(cd "$(dirname "$0")/.." && pwd)
plugin=moronvv.last-workspace
# Keep Unix socket paths below the macOS length limit.
sandbox=$(mktemp -d /tmp/herdr.XXXXXXXX)
pids=()
cleanup() {
    if (( ${#pids[@]} )); then
        kill "${pids[@]}" 2>/dev/null || true
        wait || true
    fi
    rm -rf "$sandbox"
}
trap cleanup EXIT

cd "$sandbox"
cli=(env -i PATH="$PATH" HOME="$sandbox" SHELL=/bin/sh herdr)

session() {
    "${cli[@]}" --session "$name" "$@"
}

# Herdr launches hooks and actions asynchronously, in either completion order.
await_logs() {
    local logs i
    for ((i=0; i<100; i++)); do
        if logs=$(session plugin log list --plugin "$plugin" 2>/dev/null) &&
            jq -e --argjson count "$expected" '
                .result.logs | length >= $count and all(.status == "succeeded")
            ' <<< "$logs" >/dev/null; then
            return
        fi
        sleep 0.1
    done
    echo "$name: expected $expected successful commands, got $logs" >&2
    return 1
}

start() {
    name=$1
    "${cli[@]}" --session "$name" server &
    pids+=("$!")
    expected=1 # startup
    await_logs
    session plugin action list --plugin "$plugin" |
        jq -e 'any(.result.actions[]; .action_id == "toggle")' >/dev/null
}

assert_focus() {
    local actual
    actual=$(session workspace list | jq -r '.result.workspaces[] | select(.focused) | .workspace_id')
    if [[ "$actual" != "$1" ]]; then
        echo "$name: expected focus on $1, got $actual" >&2
        return 1
    fi
}

create() {
    session workspace create --focus >/dev/null
    expected=$((expected + 1))
    await_logs
    assert_focus "$1"
}

toggle() {
    session plugin action invoke "$plugin.toggle" >/dev/null
    expected=$((expected + 1))
    if [[ ${2:-} != unchanged ]]; then
        expected=$((expected + 1)) # workspace.focused
    fi
    await_logs
    assert_focus "$1"
}

"${cli[@]}" plugin link "$root" >/dev/null
start first
create w1
toggle w1 unchanged
create w2
toggle w1
toggle w2
create w3
toggle w2
first_count=$expected

# Both servers allocate w1 and w2, but only the first has a w3.
start second
create w1
create w2
toggle w1

name=first
expected=$first_count
toggle w3
session workspace close w2 >/dev/null
toggle w3 unchanged
toggle w3 unchanged
echo "Herdr integration tests passed"

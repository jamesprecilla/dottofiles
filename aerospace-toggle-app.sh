#!/bin/bash
# Show / hide an app on the active AeroSpace workspace (aerospace.toml: alt-d = Claude).
# Shown here -> its windows go to the never-shown workspace "<name>hidden";
# otherwise they come to the active workspace (launching the app if needed) and get the focus.
# Usage: aerospace-toggle-app.sh <bundle id> <name>   e.g. com.anthropic.claudefordesktop claude
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
app=$1 hidden="${2}hidden"
ws=$(aerospace list-workspaces --focused)
windows=$(aerospace list-windows --monitor all --app-bundle-id "$app" --format '%{window-id} %{workspace}')
if [[ -z "$windows" ]]; then open -b "$app"; exit; fi
if awk -v ws="$ws" '$2 == ws { found = 1 } END { exit !found }' <<<"$windows"; then
    while read -r id _; do aerospace move-node-to-workspace --window-id "$id" "$hidden"; done <<<"$windows"
else
    while read -r id _; do aerospace move-node-to-workspace --window-id "$id" "$ws"; done <<<"$windows"
    aerospace focus --window-id "$(head -1 <<<"$windows" | cut -d' ' -f1)"
fi

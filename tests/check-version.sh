#!/usr/bin/env bash
# Fails when the plugin changed since <base> (default origin/main) while its version did not go up:
# users only receive a change, and the hook's update notice, when the version changes.
# Usage: bash tests/check-version.sh [base ref]

base="${1:-origin/main}"
manifest="plugins/agent-isolation/.claude-plugin/plugin.json"
cd "$(dirname "$0")/.." || exit 1

git rev-parse --verify -q "$base" >/dev/null || { echo "check-version: unknown base ref $base" >&2; exit 1; }
merge_base="$(git merge-base "$base" HEAD)" || exit 1

# Compared with the working tree, so it also answers before the commit.
if git diff --quiet "$merge_base" -- plugins/agent-isolation; then
    echo "check-version: plugin unchanged since $base"
    exit 0
fi

old="$(git show "$merge_base:$manifest" 2>/dev/null | jq -r '.version // empty')"
new="$(jq -r '.version // empty' "$manifest")"
if [ -n "$new" ] && [ "$old" != "$new" ] && [ "$(printf '%s\n' "$old" "$new" | sort -V | tail -n 1)" = "$new" ]; then
    echo "check-version: plugin changed, version ${old:-none} -> $new"
    exit 0
fi
echo "check-version: the plugin changed since $base but its version is still ${new:-missing}. Bump it in $manifest." >&2
exit 1

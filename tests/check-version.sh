#!/usr/bin/env bash
# Fails when a plugin changed since <base> (default origin/main) while its version did not go up:
# users only receive a change, and the hook's update notice, when the version changes.
# Usage: bash tests/check-version.sh [base ref]

base="${1:-origin/main}"
cd "$(dirname "$0")/.." || exit 1

git rev-parse --verify -q "$base" >/dev/null || { echo "check-version: unknown base ref $base" >&2; exit 1; }
merge_base="$(git merge-base "$base" HEAD)" || exit 1

status=0
for dir in plugins/*/; do
    dir="${dir%/}"
    name="${dir#plugins/}"
    manifest="$dir/.claude-plugin/plugin.json"
    # Compared with the working tree (untracked files included), so it also answers before the commit.
    if git diff --quiet "$merge_base" -- "$dir" && [ -z "$(git ls-files --others --exclude-standard -- "$dir")" ]; then
        echo "check-version: $name unchanged since $base"
        continue
    fi
    old="$(git show "$merge_base:$manifest" 2>/dev/null | jq -r '.version // empty')"
    new="$(jq -r '.version // empty' "$manifest" 2>/dev/null)"
    if [ -n "$new" ] && [ "$old" != "$new" ] && [ "$(printf '%s\n' "$old" "$new" | sort -V | tail -n 1)" = "$new" ]; then
        echo "check-version: $name changed, version ${old:-none} -> $new"
        continue
    fi
    echo "check-version: $name changed since $base but its version is still ${new:-missing}. Bump it in $manifest." >&2
    status=1
done
exit "$status"

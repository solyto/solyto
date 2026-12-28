#!/usr/bin/env bash
# Checks every git repository in the workspace subfolders and reports
# branch, ahead/behind counts against upstream and uncommitted changes.
# Usage: ./status.sh [--no-fetch]

set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
FETCH=true
[ "${1:-}" = "--no-fetch" ] && FETCH=false

RED=$'\033[31m'
GREEN=$'\033[32m'
YELLOW=$'\033[33m'
BOLD=$'\033[1m'
RESET=$'\033[0m'

attention=0

for dir in "$ROOT"/*/; do
    repo="$(basename "$dir")"
    [ -d "$dir/.git" ] || continue

    if $FETCH && ! git -C "$dir" fetch --quiet 2>/dev/null; then
        fetch_note=" ${YELLOW}(fetch failed)${RESET}"
    else
        fetch_note=""
    fi

    branch="$(git -C "$dir" symbolic-ref --short -q HEAD || echo "detached")"
    issues=()

    if upstream="$(git -C "$dir" rev-parse --abbrev-ref --symbolic-full-name '@{u}' 2>/dev/null)"; then
        read -r behind ahead < <(git -C "$dir" rev-list --left-right --count "$upstream...HEAD")
        [ "$ahead" -gt 0 ] && issues+=("${YELLOW}${ahead} ahead${RESET}")
        [ "$behind" -gt 0 ] && issues+=("${RED}${behind} behind${RESET}")
    else
        issues+=("${YELLOW}no upstream${RESET}")
    fi

    changes="$(git -C "$dir" status --porcelain | wc -l)"
    [ "$changes" -gt 0 ] && issues+=("${YELLOW}${changes} uncommitted${RESET}")

    if [ "${#issues[@]}" -eq 0 ]; then
        printf "%-20s %-20s ${GREEN}up to date${RESET}%s\n" "$repo" "$branch" "$fetch_note"
    else
        attention=$((attention + 1))
        joined="$(printf '%s, ' "${issues[@]}")"
        printf "${BOLD}%-20s${RESET} %-20s %s%s\n" "$repo" "$branch" "${joined%, }" "$fetch_note"
    fi
done

echo
if [ "$attention" -eq 0 ]; then
    echo "${GREEN}All repositories are in sync.${RESET}"
else
    echo "${YELLOW}${attention} repositor$([ "$attention" -eq 1 ] && echo y || echo ies) need attention.${RESET}"
fi

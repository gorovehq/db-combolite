#!/usr/bin/env bash
#
# check-submodule-sync.sh -- deterministic, fail-closed submodule-sync gate.
#
# Invariant: on the umbrella, every first-party combolite-* submodule pointer
# committed at HEAD equals that submodule's origin/main. A submodule whose main
# advanced but whose umbrella pointer was NOT bumped is DRIFT -> exit 1. Keeping
# the umbrella in sync with its submodule mains is a mandatory pipeline step, not
# an optional bump. Vendored / nested third-party submodules (no origin/main) are
# skipped -- they are tag-pinned on purpose.
#
# Usage:
#   check-submodule-sync.sh            run the gate (fetches each origin/main first)
#   check-submodule-sync.sh --no-fetch run against already-fetched refs (offline/CI)
#   check-submodule-sync.sh --self-test chaos: prove the verdict goes red on drift
#   check-submodule-sync.sh --help     show this header
#
# See gorovehq/db-combolite#25; ~/.claude/rules/topic-deterministic-gates.md.
set -euo pipefail

# Pure verdict for one submodule: "ok" when the two object ids match, else "DRIFT".
# Factored out so --self-test can prove the drift detection without touching git.
verdict() {
    if [ "$1" = "$2" ]; then
        printf 'ok'
    else
        printf 'DRIFT'
    fi
}

# Chaos-validation: prove the oracle flags drift (red) and sync (green). This is the
# baked-in "show the guard goes red" check; a fresh clone / CI can run it anytime.
self_test() {
    local fail=0
    [ "$(verdict abc123 abc123)" = "ok" ] || { echo "self-test: matched ids not ok"; fail=1; }
    [ "$(verdict abc123 def456)" = "DRIFT" ] || { echo "self-test: mismatched ids not DRIFT"; fail=1; }
    if [ "$fail" -ne 0 ]; then
        echo "SELF-TEST FAIL: drift detection is broken." >&2
        exit 1
    fi
    echo "self-test OK: verdict() returns red on drift, green on sync."
}

run_gate() {
    local fetch="$1"
    local root drift=0 checked=0 skipped=0
    local mode sha path main v
    root=$(git rev-parse --show-toplevel)
    cd "$root"

    # Root gitlinks only (mode 160000); nested third-party submodules are not root
    # entries, so this already excludes them -- the case guard is belt-and-braces.
    while read -r mode _ sha path; do
        [ "$mode" = "160000" ] || continue
        case "$path" in
            */third-party/* | third-party/*)
                skipped=$((skipped + 1))
                continue
                ;;
        esac
        if [ ! -e "$path/.git" ]; then
            printf 'DRIFT  %-22s not initialized (run: git submodule update --init)\n' "$path"
            drift=$((drift + 1))
            continue
        fi
        if [ "$fetch" -eq 1 ]; then
            git -C "$path" fetch -q origin main 2>/dev/null || true
        fi
        main=$(git -C "$path" rev-parse --verify --quiet origin/main 2>/dev/null || true)
        if [ -z "$main" ]; then
            printf 'skip   %-22s no origin/main (vendored/pinned)\n' "$path"
            skipped=$((skipped + 1))
            continue
        fi
        checked=$((checked + 1))
        v=$(verdict "$sha" "$main")
        if [ "$v" = "ok" ]; then
            printf 'ok     %-22s %s\n' "$path" "${sha:0:12}"
        else
            printf 'DRIFT  %-22s umbrella=%s origin/main=%s -> bump owed\n' \
                "$path" "${sha:0:12}" "${main:0:12}"
            drift=$((drift + 1))
        fi
    done < <(git ls-tree HEAD)

    printf -- '--- %d checked, %d skipped, %d drifted ---\n' "$checked" "$skipped" "$drift"
    if [ "$drift" -ne 0 ]; then
        echo "FAIL: umbrella submodule pointer(s) drifted from origin/main (fail-closed)." >&2
        exit 1
    fi
    echo "PASS: all first-party submodule pointers track origin/main."
}

main() {
    case "${1:-}" in
        --self-test) self_test ;;
        --no-fetch) run_gate 0 ;;
        "") run_gate 1 ;;
        -h | --help) sed -n '2,19p' "$0" | sed 's/^#\{1,\} \{0,1\}//' ;;
        *)
            echo "unknown argument: $1 (try --help)" >&2
            exit 2
            ;;
    esac
}

main "$@"

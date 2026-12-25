#!/usr/bin/env bash
#
# install-hooks.sh -- point this clone's git hooks at the versioned .githooks/ dir,
# so the submodule-sync pre-push gate (and any future shared hook) runs. Idempotent;
# run once per clone / worktree. Undo: git config --unset core.hooksPath.
#
# See .githooks/pre-push, scripts/check-submodule-sync.sh, db-combolite#25.
set -euo pipefail

root=$(git rev-parse --show-toplevel)
cd "$root"

if [ ! -d .githooks ]; then
    echo "install-hooks: .githooks/ not found at repo root." >&2
    exit 1
fi

chmod +x .githooks/* 2>/dev/null || true
git config core.hooksPath .githooks

echo "Installed: core.hooksPath=.githooks"
echo "  pre-push now runs scripts/check-submodule-sync.sh (bypass: git push --no-verify)."

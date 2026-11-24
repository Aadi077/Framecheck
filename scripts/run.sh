#!/usr/bin/env bash
# Rebuilds the app, quits the running copy (it saves your post first) and opens the new build.
# Your photos, crops and caption come back automatically.
set -euo pipefail

cd "$(dirname "$0")/.."

./scripts/build-app.sh

if pgrep -x Framecheck >/dev/null; then
    pkill -TERM -x Framecheck
    for _ in $(seq 1 50); do
        pgrep -x Framecheck >/dev/null || break
        sleep 0.1
    done
fi

open build/Framecheck.app

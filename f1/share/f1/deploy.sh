#!/usr/bin/env bash
# Sends this lab to the car, as TEAM@CAR from [activation.env] in pixi.toml.
# Run it with:
#   pixi run deploy
# pixi runs pack first, and pack skips itself when the lab hasn't changed.
#
# By hand, this is:
#   rsync -a --delete --filter='P cache/' .pack/env/ TEAM@CAR:f1/pack/
#   ssh TEAM@CAR 'rm -rf f1/env f1/activate.sh && pixi-unpack f1/pack -o f1'
#   ssh TEAM@CAR 'rm -rf f1/lab && mkdir f1/lab'
#   git ls-files -co --exclude-standard | rsync -a --files-from=- . TEAM@CAR:f1/lab/
#
# It has to work on Linux, WSL and macOS: bash 3.2, BSD sed and grep, no
# GNU-only options.

set -eu
cd "$(dirname "$0")/.."

if [ -z "${TEAM:-}" ] || [ -z "${CAR:-}" ]; then
    echo "Set TEAM and CAR in [activation.env] in pixi.toml, and run this with pixi run deploy." >&2
    exit 1
fi
car=$TEAM@$CAR
[ -d .pack/env ] || { echo "There's no .pack/env. Run pixi run pack first." >&2; exit 1; }

ssh "$car" 'mkdir -p f1/lab'

# 1. The environment. Unpacking takes a while, so only unpack it when the pack
#    changed or it isn't there yet (a new car, or a teammate's account).
#    pixi-unpack leaves a cache in f1/pack, so keep it, or every deploy
#    would count as a change.
changed=$(rsync -a --delete --filter='P cache/' --itemize-changes .pack/env/ "$car:f1/pack/" |
    grep -E '^(<|>|\*deleting)' || true)
# shellcheck disable=SC2029 # expands here on purpose
ssh "$car" "if [ -n '${changed:+1}' ] || [ ! -f f1/activate.sh ]; then
    echo 'Unpacking the environment on the car...'
    rm -rf f1/env f1/activate.sh && pixi-unpack f1/pack -o f1
fi"

# 2. The lab's files, as git sees them, so the car has your launch files and
#    configs. f1/lab is replaced, so files from an earlier lab, or files you
#    deleted, don't stay behind.
ssh "$car" 'rm -rf f1/lab && mkdir f1/lab'
git ls-files -co --exclude-standard | rsync -a --files-from=- . "$car:f1/lab/"

echo "Deployed the lab to $car."

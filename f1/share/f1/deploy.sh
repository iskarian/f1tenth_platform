#!/usr/bin/env bash
# Sends this lab to the car, as TEAM@CAR from [activation.env] in pixi.toml.
# Run it with:
#   pixi run deploy
# pixi runs pack first, and pack skips itself when the lab hasn't changed.
#
# Nothing is sent while someone is using the car (f1-run holds the car's
# lock), since replacing the environment or the lab under running nodes can
# crash them. That includes a teammate, who shares the team account.
#
# By hand, while nobody is driving, this is:
#   rsync -a --delete --filter='P cache/' .pack/env/ TEAM@CAR:f1/pack/
#   ssh TEAM@CAR 'rm -rf f1/env f1/activate.sh && pixi-unpack f1/pack -o f1'
#   ssh TEAM@CAR 'rm -rf f1/lab && mkdir f1/lab'
#   git ls-files -co --exclude-standard | rsync -a --files-from=- . TEAM@CAR:f1/lab/
#
# It has to work on Linux and WSL. macOS isn't supported.

set -eu
cd "$(dirname "$0")/.."

if [ -z "${TEAM:-}" ] || [ -z "${CAR:-}" ]; then
    echo "Set TEAM and CAR in [activation.env] in pixi.toml, and run this with pixi run deploy." >&2
    exit 1
fi
car=$TEAM@$CAR
[ -d .pack/env ] || { echo "There's no .pack/env. Run pixi run pack first." >&2; exit 1; }

# Runs a command on the car. Exit status 3 means the car's lock is held.
on_car() {
    rc=0
    ssh "$car" "$@" || rc=$?
    if [ "$rc" -eq 3 ]; then
        echo "Someone is using this car (another team, or a teammate running pixi run drive). Nothing was sent. Try again when they're done, or use another car." >&2
        exit 1
    fi
    [ "$rc" -eq 0 ] || exit "$rc"
}

# Check the lock before sending anything, and make a place for the lab's files.
on_car 'exec 9</run/lock/f1tenth.lock && { flock -n 9 || exit 3; } &&
    mkdir -p f1 && rm -rf f1/lab.new && mkdir f1/lab.new'

# 1. The environment. Unpacking takes a while, so it's only unpacked when the
#    pack changed or it isn't there yet (a new car, or a teammate's account).
#    f1/unpack-needed stays on the car from before the pack is sent until
#    it's unpacked, so a deploy that stops in between unpacks the next time.
#    pixi-unpack leaves a cache in f1/pack, so keep it, or every deploy
#    would count as a change.
changed=$(rsync -an --delete --filter='P cache/' --itemize-changes .pack/env/ "$car:f1/pack/" |
    grep -E '^(<|>|\*deleting)' || true)
[ -z "$changed" ] || on_car 'touch f1/unpack-needed'
rsync -a --delete --filter='P cache/' .pack/env/ "$car:f1/pack/"

# 2. The lab's files, as git sees them, so the car has your launch files and
#    configs. They go to f1/lab.new first, and replace f1/lab below, so files
#    from an earlier lab, or files you deleted, don't stay behind.
git ls-files -co --exclude-standard | rsync -a --files-from=- . "$car:f1/lab.new/"

# 3. Unpack and swap in the lab while holding the car's lock, so nobody
#    starts driving halfway through.
on_car 'bash -s' <<'EOF'
set -e
exec 9</run/lock/f1tenth.lock
flock -n 9 || exit 3
if [ -e f1/unpack-needed ] || [ ! -f f1/activate.sh ]; then
    echo 'Unpacking the environment on the car...'
    rm -rf f1/env f1/activate.sh
    pixi-unpack f1/pack -o f1
    rm -f f1/unpack-needed
fi
rm -rf f1/lab
mv f1/lab.new f1/lab
EOF

echo "Deployed the lab to $car."

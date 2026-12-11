#!/usr/bin/env bash
# Send this lab to the car, as TEAM@CAR from [activation.env] in pixi.toml.
# Run it with:
#   pixi run deploy
# pixi runs pack first, and pack skips itself when the lab hasn't changed.
#
# Nothing is sent while someone is using the car (f1-run holds the car's
# lock), since replacing the environment or the lab under running nodes can
# crash them. That includes a teammate, who shares the team account.
#
# If you have to deploy without this script:
#   ssh TEAM@CAR 'mkdir -p f1-deploys/a && ln -sfT f1-deploys/a f1'
#   rsync -a --delete --filter='P cache/' .pack/env/ TEAM@CAR:f1-deploys/pack/
#   ssh TEAM@CAR 'rm -rf f1/env f1/activate.sh && pixi-unpack f1-deploys/pack -o f1-deploys/a'
#   ssh TEAM@CAR 'rm -rf f1/lab && mkdir f1/lab'
#   git ls-files -co --exclude-standard | rsync -a --files-from=- . TEAM@CAR:f1/lab/
#
# It has to work on Linux and WSL. macOS isn't supported.

set -eu
cd "$(dirname "$0")/.."

die() { printf '!! %s\n' "$*" >&2; exit 1; }

[ -n "${TEAM:-}" ] && [ -n "${CAR:-}" ] ||
    die "Set TEAM and CAR in [activation.env] in pixi.toml, and run this with pixi run deploy."
car=$TEAM@$CAR
[ -d .pack/env ] || die "There's no .pack/env. Run pixi run pack first."

# Runs a command on the car. Exit status 3 means the car's lock is held.
on_car() {
    rc=0
    ssh "$car" "$@" || rc=$?
    [ "$rc" -ne 3 ] || die "Someone is using $host. Nothing was sent. Try again when they're done."
    [ "$rc" -eq 0 ] || exit "$rc"
}

# Messages name the car by its hostname, since CAR can be an address.
host=$(ssh "$car" hostname)

# Check the lock before sending anything, and make a place for the lab's files.
on_car 'exec 9</run/lock/f1tenth.lock && { flock -n 9 || exit 3; } &&
    mkdir -p f1-deploys && rm -rf f1-deploys/lab.new && mkdir f1-deploys/lab.new'

echo "==> Sending the lab to $TEAM@$host."

# 1. The environment. pixi-unpack leaves a cache in f1-deploys/pack, so keep
#    it, or every unpack starts from scratch (about 15s instead of 4s).
rsync -a --delete --filter='P cache/' .pack/env/ "$car:f1-deploys/pack/"

# 2. The lab's files, as git sees them, so the car has your launch files and
#    configs. Send them to a new directory, so files from an earlier lab, or
#    files you deleted, don't stay behind.
git ls-files -co --exclude-standard | rsync -a --files-from=- . "$car:f1-deploys/lab.new/"

# 3. Unpack and switch to the new lab while holding the car's lock, so nobody
#    starts driving halfway through. It unpacks every time, since an
#    unchanged pack unpacks from the cache.
#
#    f1 links to f1-deploys/a or f1-deploys/b. Unpack directly to the other
#    one, since the environment holds absolute paths.
on_car 'bash -s' <<'EOF'
set -e
exec 9</run/lock/f1tenth.lock
flock -n 9 || exit 3
echo "==> Unpacking the environment on $(hostname)."
if [ "$(readlink f1)" = f1-deploys/a ]; then new=b; else new=a; fi
rm -rf "f1-deploys/$new"
pixi-unpack f1-deploys/pack -o "f1-deploys/$new"
mv f1-deploys/lab.new "f1-deploys/$new/lab"
# Write everything to disk before switching, in case the car loses power.
sync -f f1-deploys
ln -sfT "f1-deploys/$new" f1
EOF

echo "Deployed the lab to $TEAM@$host."

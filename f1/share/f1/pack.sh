#!/usr/bin/env bash
# Pack this lab for the car into .pack/env.
# Run it with: pixi run pack
#
# pixi run deploy and pixi run drive run it for you when the lab has changed.
# tools/deploy.sh sends the result to the car.
#
# It has to work on Linux and WSL. macOS isn't supported, because pixi-build
# has no cross-compilers from macOS to the car.
#
# WORKAROUND: pixi-pack can't pack a lab's own packages yet. Once it can,
# replace this whole script with:
#   pixi exec --spec "pixi-pack==VERSION" pixi-pack \
#       --platform linux-aarch64 --environment car --directory-only -o .pack/env
# pixi-pack 0.7.12 fails on them because it
#  1. only builds a source package that has its own pixi.toml (ours have
#     package.xml), and
#  2. builds each source package alone, so packages that depend on each other
#     don't build.
# Check for both when pixi-pack is updated.
# Until then, this builds them for the car into a local channel, then packs a
# copy of pixi.toml that takes them from there, with the same pixi.lock.

set -eu
cd "$(dirname "$0")/.."

PIXI_PACK_VERSION=0.7.12
OUT=.pack

# Gather the lab's packages from the path dependencies in pixi.toml. A path is
# either a package.xml or a directory with a pixi.toml (such as a wrapper for
# a package from git). Paths can't have spaces.
pkgs=$(grep -v '^[[:space:]]*#' pixi.toml | sed -n 's/.*{ path = "\([^"]*\)".*/\1/p')
[ -n "$pkgs" ] || { echo "!! pixi.toml has no path dependencies." >&2; exit 1; }

rm -rf "$OUT"
mkdir "$OUT"

# 1. Build every package for the car in one call, so packages that depend on
#    each other build in order.
# shellcheck disable=SC2086 # split on purpose
pixi publish -t linux-aarch64 --target-channel "$PWD/$OUT/release" --path $pkgs

# 2. Write the car's manifest. Path dependencies become "*", and every
#    platforms line becomes the car's platform only. Without the second,
#    adding the local channel re-solves linux-64, where it has no builds.
sed -e 's/{ path = .* }/"*"/' \
    -e 's/^platforms = .*/platforms = ["linux-aarch64"]/' \
    pixi.toml >"$OUT/pixi.toml"
cp pixi.lock "$OUT/"

# 3. Take the lab's packages from the local channel, and pack. Each command
#    names the manifest, because pixi run sets PIXI_WORKSPACE_MANIFEST to the
#    lab's.
pixi workspace channel add --manifest-path "$OUT/pixi.toml" --no-install --prepend ./release
pixi exec --spec "pixi-pack==$PIXI_PACK_VERSION" pixi-pack "$OUT/pixi.toml" \
    --platform linux-aarch64 --environment car --directory-only -o "$OUT/env"

echo "Packed the lab into $OUT/env."

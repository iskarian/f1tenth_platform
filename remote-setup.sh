#!/usr/bin/env bash
#
# ######## Remote setup, run on the TA's laptop ########
#
#   ./remote-setup.sh CAR [--addr ADDRESS]
#
# Builds and packs the car stack here, copies it and this repo to the car,
# and runs setup.sh there. Settings come from ./config (copy it from
# config.example first). Safe to re-run.
#

set -euo pipefail

SCRIPT_DIR=$(dirname "$(realpath -s "${BASH_SOURCE[0]}")")
PIXI_INSTALL_URL="https://pixi.prefix.dev/latest/installation/"
PIXI_PACK_VERSION="0.7.12"
USB_ADDR="192.168.55.1"

die() { printf '!! %s\n' "$*" >&2; exit 1; }
say() { printf '==> %s\n' "$*"; }

usage() {
    printf 'usage: %s CAR [--addr ADDRESS]\n' "$0" >&2
    printf '  CAR is the car hostname, as used in config (TEAMS).\n' >&2
    printf '  Without --addr, tries CAR.local, then %s (USB-C).\n' "$USB_ADDR" >&2
    exit 2
}

# ---- Arguments ----------------------------------------------------------
CAR="" ADDR=""
while [ $# -gt 0 ]; do
    case "$1" in
        --addr)    [ $# -ge 2 ] || usage; ADDR=$2; shift 2 ;;
        -h|--help) usage ;;
        -*)        usage ;;
        *)         [ -z "$CAR" ] || usage; CAR=$1; shift ;;
    esac
done
[ -n "$CAR" ] || usage

# ---- Tools on this laptop -------------------------------------------------
command -v pixi >/dev/null ||
    die "pixi isn't installed. Install it from $PIXI_INSTALL_URL"
for tool in git ssh curl; do
    command -v "$tool" >/dev/null || die "$tool isn't installed."
done

# ---- Config ---------------------------------------------------------------
CONFIG="$SCRIPT_DIR/config"
[ -f "$CONFIG" ] ||
    die "No config file. Copy config.example to config, edit it, and run this again."
# shellcheck source=config.example
source "$CONFIG"

[ -n "${CAR_ADMIN:-}" ] || die "CAR_ADMIN is not set in config."
[ -n "${STACK_REPO:-}" ] && [ -n "${STACK_BRANCH:-}" ] ||
    die "STACK_REPO or STACK_BRANCH is not set in config."
[ -z "${TEAMS[*]:-}" ] || [ -n "${DEFAULT_TEAM_PASS:-}" ] ||
    die "DEFAULT_TEAM_PASS is not set in config, but TEAMS has accounts."

# Usernames and IDs are unique across cars, since cars can share a network.
declare -A id_owner=() user_seen=()
car_teams=0
for entry in ${TEAMS[@]+"${TEAMS[@]}"}; do
    [ -n "$entry" ] || continue
    IFS=: read -r t_car t_user t_id t_extra <<<"$entry"
    [ -n "$t_car" ] && [ -n "$t_user" ] && [ -n "$t_id" ] && [ -z "$t_extra" ] ||
        die "TEAMS entry '$entry' is not car:username:ROS_DOMAIN_ID."
    [[ $t_id =~ ^[0-9]+$ ]] && [ "$((10#$t_id))" -le 100 ] ||
        die "ROS_DOMAIN_ID in TEAMS entry '$entry' must be a number from 0 to 100."
    [ "$t_user" != "$CAR_ADMIN" ] ||
        die "TEAMS entry '$entry' uses the admin account, $CAR_ADMIN. Give the team its own username."
    [[ $t_user =~ ^[a-z_][a-z0-9_-]*$ ]] ||
        die "'$t_user' in TEAMS entry '$entry' is not a valid username. Use lowercase letters, digits, _ and -."
    t_id=$((10#$t_id))
    [ -z "${id_owner[$t_id]:-}" ] ||
        die "ROS_DOMAIN_ID $t_id is used twice in TEAMS ('${id_owner[$t_id]}' and '$entry')."
    id_owner[$t_id]=$entry
    [ -z "${user_seen[$t_user]:-}" ] ||
        die "Username $t_user is used twice in TEAMS ('${user_seen[$t_user]}' and '$entry')."
    user_seen[$t_user]=$entry
    [ "$t_car" != "$CAR" ] || car_teams=$((car_teams + 1))
done
# Setup deletes team accounts missing from TEAMS, so a misspelled car name
# would delete every team on this car. An empty TEAMS=() is fine.
[ "$car_teams" -gt 0 ] || [ "${#user_seen[@]}" -eq 0 ] ||
    die "TEAMS has no accounts for $CAR, so setup would delete every team account on it. Check the car names in TEAMS."

# ---- Find the car -----------------------------------------------------------
# Use only IPv4 and map all possible addresses for a car to one known_hosts entry
SSH_OPTS=(-o AddressFamily=inet -o "HostKeyAlias=$CAR" -o ConnectTimeout=10)

# If address wasn't given, check CAR.local first, then the USB-C address
if [ -z "$ADDR" ]; then
    for ADDR in "$CAR.local" "$USB_ADDR"; do
        ssh-keyscan -4 -T 3 "$ADDR" >/dev/null 2>&1 && break
    done || die "Cannot connect to $CAR. Check the connection, or pass --addr ADDRESS."
fi
say "Connecting to $CAR at $ADDR."

# ---- SSH access ---------------------------------------------------------------
# Set up/verify key-based SSH access for the admin account.
TARGET="$CAR_ADMIN@$ADDR"

car() { ssh "${SSH_OPTS[@]}" "$TARGET" "$@"; }
car -o BatchMode=yes true 2>/dev/null || ssh-copy-id "${SSH_OPTS[@]}" "$TARGET"

remote_host=$(car hostname)
if [ "$remote_host" != "$CAR" ]; then
    die "$ADDR says its hostname is \"$remote_host\", not \"$CAR\". Check --addr or the car name."
fi

# ---- Build and pack the stack ---------------------------------------------
UNPACK_CACHE="${XDG_CACHE_HOME:-$HOME/.cache}/f1tenth_platform"
mkdir -p "$UNPACK_CACHE"

STACK_SRC="$UNPACK_CACHE/f1tenth_system"
git init --quiet "$STACK_SRC"
git -C "$STACK_SRC" fetch --quiet --depth 1 "$STACK_REPO" "$STACK_BRANCH"
git -C "$STACK_SRC" reset --quiet --hard FETCH_HEAD
git -C "$STACK_SRC" submodule update --quiet --init --recursive --depth 1

# ---- WORKAROUND: pixi-pack can't pack the stack's path dependencies yet ----
# Once it can, replace this whole block with:
#   pixi exec --spec "pixi-pack==$PIXI_PACK_VERSION" pixi-pack \
#       --platform linux-aarch64 --create-executable -o "$PACK_DIR/packed.sh" "$STACK_SRC"
# pixi-pack 0.7.12 fails on them because it
#  1. only builds a source package that has its own pixi.toml (ours have
#     package.xml), and
#  2. builds each source package alone, so packages that depend on each other
#     don't build.
# Check for both when pixi-pack is updated.
# Until then, publish the path dependencies into a local channel, and pack a
# copy of f1tenth_system's pixi.toml that takes them from there.
PACK_DIR="$UNPACK_CACHE/pack"
rm -rf "$PACK_DIR" && mkdir -p "$PACK_DIR"
say "Building and packing the stack."
# shellcheck disable=SC2046 # the paths have no spaces
(cd "$STACK_SRC" && pixi publish -t linux-aarch64 --target-channel "$PACK_DIR/release" \
    --path $(grep -o 'path = "[^"]*/package.xml"' pixi.toml | cut -d'"' -f2))
sed -e 's/{ path = .* }/"*"/' -e 's/^platforms = .*/platforms = ["linux-aarch64"]/' \
    "$STACK_SRC/pixi.toml" >"$PACK_DIR/pixi.toml"
cp "$STACK_SRC/pixi.lock" "$PACK_DIR/"
(cd "$PACK_DIR" && pixi workspace channel add --no-install --prepend ./release &&
    pixi exec --spec "pixi-pack==$PIXI_PACK_VERSION" pixi-pack \
        --platform linux-aarch64 --create-executable -o packed.sh)
# ---- END WORKAROUND ----------------------------------------------------------

# Students' pixi run deploy sends a pack directory, which needs pixi-unpack on the car
UNPACK_BIN="$UNPACK_CACHE/pixi-unpack-$PIXI_PACK_VERSION"
if [ ! -x "$UNPACK_BIN" ]; then
    curl -fsSL -o "$UNPACK_BIN.part" \
        "https://github.com/Quantco/pixi-pack/releases/download/v$PIXI_PACK_VERSION/pixi-unpack-aarch64-unknown-linux-musl"
    chmod 755 "$UNPACK_BIN.part" && mv "$UNPACK_BIN.part" "$UNPACK_BIN"
fi

# ---- Copy to the car and run setup.sh --------------------------------------
REMOTE_DIR=$(car 'mktemp -d /tmp/f1tenth_platform.XXXXXX')
say "Copying the setup repo and the stack to $CAR."
scp -r "${SSH_OPTS[@]}" "$SCRIPT_DIR"/* "$PACK_DIR/packed.sh" "$UNPACK_BIN" "$TARGET:$REMOTE_DIR/"

# use tmux (if available) to persist setup in case connection drops
SETUP_CMD="sudo $REMOTE_DIR/setup.sh --stack $REMOTE_DIR/packed.sh --unpack $REMOTE_DIR/$(basename "$UNPACK_BIN") && echo 'Setup complete.' &&
    { setup-controller; echo 'System-level configuration changes (including wifi) will apply after reboot.'; }"
say "Running setup.sh on $CAR."
if car 'command -v tmux' >/dev/null; then
    ! car 'tmux has-session -t f1setup' 2>/dev/null ||
        die "A setup session is still open on $CAR. Run ssh $TARGET, then tmux attach -t f1setup to see it, or tmux kill-session -t f1setup to close it."
    printf 'Note that setup keeps going if the connection drops. Run ssh %s, then tmux attach -t f1setup.\n' "$TARGET"
    car -t "tmux new-session -A -s f1setup $(printf '%q' "$SETUP_CMD; read -r -p 'Press Enter to close. '")"
else
    car -t "$SETUP_CMD"
fi

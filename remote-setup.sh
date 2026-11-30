#!/usr/bin/env bash
#
# ######## Remote setup, run on the TA's laptop ########
#
#   ./remote-setup.sh CAR [--ip ADDRESS] [--offline]
#
# Builds and packs the car stack here, copies it and this repo to the car,
# and runs setup.sh there. Settings come from ./config (copy it from
# config.example first). Safe to re-run: that is also how a changed config
# reaches the car.
#
# Please keep this script idempotent.
#

set -euo pipefail

SCRIPT_DIR=$(dirname "$(realpath -s "${BASH_SOURCE[0]}")")
PIXI_INSTALL_URL="https://pixi.prefix.dev/latest/installation/"
# pixi-pack packs the stack here, and pixi-unpack (same version) unpacks it
# on the car.
PIXI_PACK_VERSION="0.7.12"
USB_ADDR="192.168.55.1"

die() { printf '!! %s\n' "$*" >&2; exit 1; }
say() { printf '==> %s\n' "$*"; }

usage() {
    printf 'usage: %s CAR [--ip ADDRESS] [--offline]\n' "$0" >&2
    printf '  CAR is the car hostname, as used in config (TEAMS).\n' >&2
    printf '  Without --ip, tries CAR, then CAR.local, then %s (USB-C).\n' "$USB_ADDR" >&2
    printf '  --offline skips apt on the car; without it, it is used when\n' >&2
    printf '  the car has no internet access.\n' >&2
    exit 2
}

# ---- Arguments ----------------------------------------------------------
CAR="" ADDR="" OFFLINE=0
while [ $# -gt 0 ]; do
    case "$1" in
        --ip)      [ $# -ge 2 ] || usage; ADDR=$2; shift 2 ;;
        --offline) OFFLINE=1; shift ;;
        -h|--help) usage ;;
        -*)        usage ;;
        *)         [ -z "$CAR" ] || usage; CAR=$1; shift ;;
    esac
done
[ -n "$CAR" ] || usage

# ---- Tools on this laptop -------------------------------------------------
if ! command -v pixi >/dev/null; then
    printf '!! pixi is not installed on this computer.\n' >&2
    printf '   remote-setup.sh needs it to build the car stack. Install it from:\n' >&2
    printf '     %s\n' "$PIXI_INSTALL_URL" >&2
    printf '   then open a new terminal and run this script again.\n' >&2
    exit 1
fi
for tool in git ssh ssh-copy-id rsync curl; do
    command -v "$tool" >/dev/null || die "$tool is not installed on this computer."
done

# ---- Config ---------------------------------------------------------------
CONFIG="$SCRIPT_DIR/config"
[ -f "$CONFIG" ] ||
    die "No config file. Copy config.example to config, edit it, and run this again."
# shellcheck source=config.example
source "$CONFIG"

[ -n "${CAR_ADMIN:-}" ] || die "CAR_ADMIN is not set in config."

# TEAMS: "car:user:id". Usernames and domain IDs are unique across all cars.
# Cars can share a network, and two teams with one ID would see each other's
# topics.
declare -A id_owner=() user_seen=()
car_teams=0
for entry in "${TEAMS[@]}"; do
    IFS=: read -r t_car t_user t_id t_extra <<<"$entry"
    [ -n "$t_car" ] && [ -n "$t_user" ] && [ -n "$t_id" ] && [ -z "$t_extra" ] ||
        die "TEAMS entry '$entry' is not car:username:ROS_DOMAIN_ID."
    [[ $t_id =~ ^[0-9]+$ ]] && [ "$((10#$t_id))" -le 100 ] ||
        die "TEAMS entry '$entry': ROS_DOMAIN_ID must be a number from 0 to 100."
    [[ $t_user =~ ^[a-z_][a-z0-9_-]*$ ]] ||
        die "TEAMS entry '$entry': '$t_user' is not a valid username (lowercase letters, digits, _ and -)."
    t_id=$((10#$t_id))
    [ -z "${id_owner[$t_id]:-}" ] ||
        die "ROS_DOMAIN_ID $t_id is used twice in TEAMS: '${id_owner[$t_id]}' and '$entry'."
    id_owner[$t_id]=$entry
    [ -z "${user_seen[$t_user]:-}" ] ||
        die "Username $t_user is used twice in TEAMS: '${user_seen[$t_user]}' and '$entry'."
    user_seen[$t_user]=$entry
    [ "$t_car" != "$CAR" ] || car_teams=$((car_teams + 1))
done
[ "$car_teams" -gt 0 ] ||
    say "Note: TEAMS has no accounts for $CAR. Is '$CAR' spelled as in config?"
[ "$car_teams" -eq 0 ] || [ -n "${TEAM_PASS:-}" ] || die "TEAM_PASS is not set in config."

# ---- Find the car -----------------------------------------------------------
# Every ssh call names the car's host key by CAR, so reaching the same car by
# hostname, .local, or USB-C checks one known_hosts entry.
SSH_OPTS=(-o "HostKeyAlias=$CAR" -o ConnectTimeout=10)

port_open() { timeout 3 bash -c 'exec 3<>"/dev/tcp/$1/22"' _ "$1" 2>/dev/null; }

if [ -z "$ADDR" ]; then
    for try in "$CAR" "$CAR.local" "$USB_ADDR"; do
        if port_open "$try"; then ADDR=$try; break; fi
        say "No SSH at $try"
    done
    [ -n "$ADDR" ] ||
        die "Can't reach $CAR. Check the USB-C cable or Wi-Fi, or pass --ip ADDRESS."
fi
say "Using $ADDR"

# ---- SSH access as root -------------------------------------------------------
# Everything after this runs as root over SSH with this laptop's key, so a
# re-run asks for no passwords. If root doesn't accept this laptop's key yet
# (a new car, or a new laptop), copy it there once: ssh-copy-id to the admin
# account (its password), then sudo copies the same key to root (the same
# password again). sshd's default, PermitRootLogin prohibit-password, allows
# root to log in with a key but never with a password.
TARGET="root@$ADDR"
ADMIN_TARGET="$CAR_ADMIN@$ADDR"

car() { ssh "${SSH_OPTS[@]}" "$TARGET" "$@"; }
root_key_works() { car -o BatchMode=yes true 2>/dev/null; }

# The keys ssh-copy-id copies by default: the agent's, or else the newest
# ~/.ssh/id*.pub.
laptop_keys() {
    local newest
    if ssh-add -L 2>/dev/null | grep -q '^ssh-\|^ecdsa-\|^sk-'; then
        ssh-add -L
    else
        newest=$(ls -t "$HOME"/.ssh/id*.pub 2>/dev/null | head -n 1) ||
            true
        [ -n "$newest" ] || die "No SSH key on this laptop. Make one with: ssh-keygen -t ed25519"
        cat "$newest"
    fi
}

if root_key_works; then
    say "Logged in as root with this laptop's key."
else
    say "This laptop's key isn't on the car's root account yet. Copying it once."
    say "ssh-copy-id may ask for $CAR_ADMIN's password on the car."
    ssh-copy-id "${SSH_OPTS[@]}" "$ADMIN_TARGET"

    laptop_keys | ssh "${SSH_OPTS[@]}" "$ADMIN_TARGET" 'umask 077; cat >"$HOME/.f1tenth-root-keys"'
    say "sudo on the car will ask for $CAR_ADMIN's password."
    # Adds each key that root doesn't already have; leaves the others alone.
    ssh -t "${SSH_OPTS[@]}" "$ADMIN_TARGET" 'sudo sh -c '\''
        set -e
        keys="$1"; ak=/root/.ssh/authorized_keys
        install -d -m 700 /root/.ssh
        touch "$ak"; chmod 600 "$ak"
        while IFS= read -r k; do
            [ -n "$k" ] || continue
            grep -qxF "$k" "$ak" || printf "%s\n" "$k" >>"$ak"
        done <"$keys"
        rm -f "$keys"
    '\'' _ "$HOME/.f1tenth-root-keys"'
    root_key_works ||
        die "Root still doesn't accept this laptop's key. Check PermitRootLogin in the car's /etc/ssh/sshd_config."
    say "Done. Later runs from this laptop won't ask for passwords."
fi

remote_host=$(car hostname)
if [ "$remote_host" != "$CAR" ]; then
    printf '!! %s says its hostname is "%s", not "%s".\n' "$ADDR" "$remote_host" "$CAR" >&2
    die "setup.sh picks the car's TEAMS lines by hostname. Check CAR, or rename the car."
fi

# ---- Build and pack the stack ---------------------------------------------
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
UNPACK_CACHE="${XDG_CACHE_HOME:-$HOME/.cache}/f1tenth_setup"
mkdir -p "$UNPACK_CACHE"

# Only committed work is packed. For a checkout on this laptop, set
# STACK_REPO to file:///path/to/f1tenth_system.
# The checkout is kept in the cache and reused, along with its .pixi build
# environments (many GB). A fresh clone in /tmp each run filled the disk.
[ -n "${STACK_REPO:-}" ] && [ -n "${STACK_BRANCH:-}" ] ||
    die "Set STACK_REPO and STACK_BRANCH in config."
STACK_SRC="$UNPACK_CACHE/f1tenth_system"
exec 9>"$UNPACK_CACHE/stack.lock"
flock -n 9 || die "Another remote-setup.sh is building the stack. Wait for it to finish."
if [ -d "$STACK_SRC/.git" ] &&
   [ "$(git -C "$STACK_SRC" remote get-url origin)" = "$STACK_REPO" ]; then
    say "Updating $STACK_SRC from $STACK_REPO ($STACK_BRANCH)"
    git -C "$STACK_SRC" fetch --quiet --depth 1 origin "$STACK_BRANCH"
    git -C "$STACK_SRC" checkout --quiet --force FETCH_HEAD
    git -C "$STACK_SRC" submodule update --quiet --init --recursive --force --depth 1
    # Remove anything left from the last run, but keep the .pixi/ build cache.
    git -C "$STACK_SRC" clean -ffdxq -e /.pixi/
    git -C "$STACK_SRC" submodule foreach --quiet --recursive git clean -ffdxq
else
    rm -rf "$STACK_SRC"
    say "Cloning $STACK_REPO ($STACK_BRANCH)"
    git clone --quiet --depth 1 --recurse-submodules --shallow-submodules \
        --branch "$STACK_BRANCH" "$STACK_REPO" "$STACK_SRC"
fi

# ---- WORKAROUND: pixi-pack can't pack the stack's path dependencies yet ----
# Once it can, replace this whole block with:
#   pixi exec --spec "pixi-pack==$PIXI_PACK_VERSION" pixi-pack \
#       --platform linux-aarch64 -o "$PACK_DIR/packed.tar" "$STACK_SRC"
# pixi-pack 0.7.12 fails on them because it
#  1. only builds a source package that has its own pixi.toml (ours have
#     package.xml), and
#  2. builds each source package alone, so packages that depend on each other
#     don't build.
# Check for both when pixi-pack is updated. Don't add --use-cache either way:
# the cache goes by file name, so it packs stale copies of rebuilt packages.
# Until then, publish the path dependencies into a local channel, and pack a
# copy of f1tenth_system's pixi.toml that takes them from there, for the car's
# platform only. The copy keeps the stack's pixi.lock, so the other packages
# stay at its versions.
PACK_DIR="$UNPACK_CACHE/pack"
rm -rf "$PACK_DIR" && mkdir -p "$PACK_DIR"
say "Building and packing the stack"
# shellcheck disable=SC2046 # the paths have no spaces
(cd "$STACK_SRC" && pixi publish -t linux-aarch64 --target-channel "$PACK_DIR/release" \
    --path $(grep -o '[^"]*/package.xml' pixi.toml))
sed -e 's/{ path = .* }/"*"/' -e 's/^platforms = .*/platforms = ["linux-aarch64"]/' \
    "$STACK_SRC/pixi.toml" >"$PACK_DIR/pixi.toml"
cp "$STACK_SRC/pixi.lock" "$PACK_DIR/"
(cd "$PACK_DIR" && pixi workspace channel add --no-install --prepend ./release &&
    pixi exec --spec "pixi-pack==$PIXI_PACK_VERSION" pixi-pack --platform linux-aarch64 -o packed.tar)
# ---- END WORKAROUND ----------------------------------------------------------

# pixi-unpack for the car, the same version as pixi-pack.
# Cached per version, so a re-run works when this laptop has no internet.
UNPACK_BIN="$UNPACK_CACHE/pixi-unpack-$PIXI_PACK_VERSION-aarch64"
if [ ! -x "$UNPACK_BIN" ]; then
    say "Downloading pixi-unpack $PIXI_PACK_VERSION for the car"
    curl -fsSL -o "$UNPACK_BIN.part" \
        "https://github.com/Quantco/pixi-pack/releases/download/v$PIXI_PACK_VERSION/pixi-unpack-aarch64-unknown-linux-musl"
    chmod +x "$UNPACK_BIN.part"
    mv "$UNPACK_BIN.part" "$UNPACK_BIN"
fi

# pixi for the car, the same version as this laptop's. The tarball is checked
# against its release checksum (the bare binary has none), then cached.
PIXI_LAPTOP_VERSION=$(pixi --version | awk '{print $2}')
PIXI_BIN="$UNPACK_CACHE/pixi-$PIXI_LAPTOP_VERSION-aarch64"
if [ ! -x "$PIXI_BIN" ]; then
    say "Downloading pixi $PIXI_LAPTOP_VERSION for the car"
    pixi_url="https://github.com/prefix-dev/pixi/releases/download/v$PIXI_LAPTOP_VERSION/pixi-aarch64-unknown-linux-musl.tar.gz"
    curl -fsSL -o "$WORK/pixi.tar.gz" "$pixi_url"
    pixi_sum=$(curl -fsSL "$pixi_url.sha256" | awk '{print $1}')
    echo "$pixi_sum  $WORK/pixi.tar.gz" | sha256sum -c --quiet ||
        die "The pixi download doesn't match its checksum."
    tar -xzf "$WORK/pixi.tar.gz" -O pixi >"$PIXI_BIN.part"
    chmod +x "$PIXI_BIN.part"
    mv "$PIXI_BIN.part" "$PIXI_BIN"
fi

# ---- Copy to the car and run setup.sh --------------------------------------
REMOTE_DIR=$(car 'mktemp -d /tmp/f1tenth_setup.XXXXXX')
say "Copying the setup repo and the stack to $CAR:$REMOTE_DIR"
rsync -a --exclude=/.git/ -e "ssh ${SSH_OPTS[*]}" \
    "$SCRIPT_DIR/" "$TARGET:$REMOTE_DIR/"
rsync -a --mkpath -e "ssh ${SSH_OPTS[*]}" \
    "$PACK_DIR/packed.tar" "$TARGET:$REMOTE_DIR/stack/packed.tar"
rsync -a -e "ssh ${SSH_OPTS[*]}" "$UNPACK_BIN" "$TARGET:$REMOTE_DIR/stack/pixi-unpack"
rsync -a -e "ssh ${SSH_OPTS[*]}" "$PIXI_BIN" "$TARGET:$REMOTE_DIR/pixi"

# tmux keeps setup.sh running if the SSH connection drops. A fresh car may not
# have it yet (setup.sh installs it), so fall back to a plain session.
# setup.sh needs the internet for apt. If the car
# can't reach the Ubuntu mirror (DNS and HTTP), it runs with --offline.
if [ "$OFFLINE" -eq 0 ] &&
   ! car 'timeout 5 bash -c ": </dev/tcp/ports.ubuntu.com/80"' 2>/dev/null; then
    say "$CAR has no internet access, so setup.sh skips apt (--offline)."
    OFFLINE=1
fi
SETUP_ARGS="--stack $REMOTE_DIR/stack --pixi $REMOTE_DIR/pixi"
[ "$OFFLINE" -eq 0 ] || SETUP_ARGS="--offline $SETUP_ARGS"
SETUP_CMD="$REMOTE_DIR/setup.sh $SETUP_ARGS && rm -rf $REMOTE_DIR"
say "Running setup.sh on $CAR."
if car 'command -v tmux' >/dev/null; then
    say "It runs in tmux. If the connection drops, run: ssh $TARGET, then tmux attach -t f1setup"
    car -t "tmux new-session -A -s f1setup $(printf '%q' "$SETUP_CMD; read -r -p 'Press Enter to close. '")"
else
    car -t "$SETUP_CMD"
fi

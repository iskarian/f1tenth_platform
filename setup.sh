#!/usr/bin/env bash
#
# ######## Jetson Setup ########
# 
# Please keep this script idempotent.
#

set -euo pipefail

usage() {
    echo "usage: $0 [--offline] --stack FILE --pixi FILE   (remote-setup.sh runs this on the car)" >&2
    echo "  --offline: skip the steps that need the internet (apt updates and installs)" >&2
    echo "  --pixi:    install FILE as /usr/local/bin/pixi" >&2
    echo "  --stack:   install the car stack from FILE, a pixi-pack executable" >&2
    exit 1
}

STACK_PACK=""
PIXI_FILE=""
OFFLINE=0
while [ $# -gt 0 ]; do
    case "$1" in
        --offline) OFFLINE=1; shift ;;
        --pixi)    [ $# -ge 2 ] || usage; PIXI_FILE=$(realpath "$2"); shift 2 ;;
        --stack)   [ $# -ge 2 ] || usage; STACK_PACK=$(realpath "$2"); shift 2 ;;
        *)       usage ;;
    esac
done

[ -n "$STACK_PACK" ] && [ -n "$PIXI_FILE" ] && [ "$(id -u)" -eq 0 ] || usage

# Any unhandled failure ends the script with an explanation 
on_err() {                       # $1 = line number of the failing command
    local rc=$? line=$1
    trap - ERR                   # don't recurse if this handler itself fails
    set +x                       # keep the message readable
    printf '\n' >&2
    printf '!! setup failed (exit %d) at line %s\n' "$rc" "$line" >&2
    printf '   command: %s\n\n' "$BASH_COMMAND" >&2
    printf 'Fix the cause above, then run remote-setup.sh again.\n' >&2
    exit "$rc"
}
trap 'on_err "$LINENO"' ERR

prompt() {           # prompt <question> <default y|n>
    local a
    # read runs in a subshell. When the caller traps Ctrl-C, bash would just
    # restart a plain read; the subshell dies instead, and that counts as "no".
    a=$(read -r -p "$1 " a && printf '%s' "$a") || return 1
    a=${a:-$2}
    [[ ${a:0:1} == [yY] ]]
}

purge_installed() {  # purge_installed <pkg|glob>...  — skips packages that aren't installed
    local pkgs
    pkgs=$(dpkg-query -W -f='${Package}\n' "$@" 2>/dev/null || true)
    [ -n "$pkgs" ] || return 0
    apt purge --auto-remove --show-progress -y $pkgs
}

# Directory this file is in
SCRIPT_DIR=$(dirname "$(realpath -s "${BASH_SOURCE[0]}")")

# Settings from config, which remote-setup.sh copies here.
# shellcheck source=config.example
source "${SCRIPT_DIR}/config"

# Prevent unnecessary cron tasks from causing lag spikes
chmod -x /etc/cron.*/man-db 2>/dev/null || true

# Add admin user to input group for joystick access
usermod -a -G dialout,input,users "$CAR_ADMIN"

# New accounts (adduser) join the same groups, plus student, which marks the
# team accounts. This replaces the stock file, which listed each setting twice.
groupadd -f student
install -m 644 "${SCRIPT_DIR}"/conf/adduser/adduser.conf /etc/adduser.conf

# ---- Team accounts -----------------------------------------------------
# The accounts in student match the TEAMS lines for this car (its hostname).
# New ones get DEFAULT_TEAM_PASS, expired so it must be changed at first login. Each
# gets ~/.ros_env (ROS_DOMAIN_ID), which login shells source via profile.d.
CAR=$(hostname)
install -m 644 -t /etc/profile.d "${SCRIPT_DIR}"/conf/profile.d/ros-env.sh
declare -A team_ids=()
for entry in ${TEAMS[@]+"${TEAMS[@]}"}; do
    [ -n "$entry" ] || continue
    IFS=: read -r t_car t_user t_id <<<"$entry"
    if [ "$t_car" = "$CAR" ]; then team_ids[$t_user]=$t_id; fi
done

for t_user in "${!team_ids[@]}"; do
    if ! id "$t_user" >/dev/null 2>&1; then
        adduser --disabled-password --comment "" "$t_user"
        printf '%s:%s\n' "$t_user" "${DEFAULT_TEAM_PASS:?DEFAULT_TEAM_PASS is not set in config}" | chpasswd
        passwd --expire "$t_user"
    fi
    usermod -a -G student "$t_user"
    home=$(getent passwd "$t_user" | cut -d: -f6)
    # Written as the user, so whatever ~/.ros_env points to, only files
    # they could write themselves are touched.
    runuser -u "$t_user" -- sh -c 'umask 022; printf "export ROS_DOMAIN_ID=%s\n" "$2" >"$1/.ros_env"' \
        _ "$home" "${team_ids[$t_user]}"
done

# Accounts in student that TEAMS doesn't list for this car
extra=()
IFS=, read -r -a members <<<"$(getent group student | cut -d: -f4)"
for m in "${members[@]}"; do
    if [ -n "$m" ] && [ -z "${team_ids[$m]+x}" ]; then extra+=("$m"); fi
done
if [ ${#extra[@]} -gt 0 ]; then
    printf '\nThese team accounts are not in TEAMS for %s:\n  %s\n' "$CAR" "${extra[*]}"
    printf 'Removing them deletes their home directories and everything in them.\n'
    if prompt 'Remove them? [y/N]' n; then
        for m in "${extra[@]}"; do
            deluser --remove-home "$m"
        done
    else
        printf "Kept them.\n"
    fi
fi

# Ethernet port setup for Hokuyo LIDAR
install -m 600 -t /etc/netplan "${SCRIPT_DIR}"/conf/netplan/05-hokuyo.yaml
# Device naming rules for VESC and controllers
install -m 644 -t /etc/udev/rules.d "${SCRIPT_DIR}"/conf/udev/*
# Disable wifi power saving
install -m 644 -t /etc/modprobe.d "${SCRIPT_DIR}"/conf/modprobe.d/*
# Install scripts, and the Wi-Fi template that wifi-connect fills in
install -m 744 -t /usr/local/bin "${SCRIPT_DIR}"/bin/setup-controller "${SCRIPT_DIR}"/bin/wifi-connect
WIFI_TEMPLATE=/usr/local/share/f1tenth_setup/10-wifi.yaml
install -D -m 644 "${SCRIPT_DIR}"/conf/netplan/10-wifi.yaml "$WIFI_TEMPLATE"

# ---- Wi-Fi -------------------------------------------------------------
# networkd, through netplan, manages all networking; NetworkManager is masked.
# The car joins exactly one network, from config: conf/netplan/10-wifi.yaml with
# $WIFI_SSID and $WIFI_PASS filled in. 01-netcfg.yaml (the first-boot
# wizard's Wi-Fi) is replaced with one that keeps only the renderer, so the
# wizard's network can't come back next to ours. NetworkManager's own copies
# (90-NM-*.yaml) are removed.
# Takes effect at the next reboot; nothing is applied live, so an SSH session
# over Wi-Fi isn't cut off mid-setup.
systemctl mask NetworkManager.service NetworkManager-wait-online.service
rm -f /etc/netplan/90-NM-*.yaml

# wifi-connect (the temporary change) fills in the same template.
if [ -n "${WIFI_SSID:-}" ]; then
    install -m 600 -t /etc/netplan "${SCRIPT_DIR}"/conf/netplan/01-netcfg.yaml
    # shellcheck disable=SC2016 # envsubst gets the variable names
    WIFI_SSID=$WIFI_SSID WIFI_PASS=${WIFI_PASS:-} envsubst '$WIFI_SSID $WIFI_PASS' <"$WIFI_TEMPLATE" |
        install -m 600 /dev/stdin /etc/netplan/10-wifi.yaml
    netplan generate
    printf "Wi-Fi set to %s. It takes effect after a reboot.\n" "$WIFI_SSID"
fi

# Set tty login as default (we're removing desktop environment)
systemctl set-default multi-user.target

# The dnsmasq and isc-dhcp-server packages stay installed (L4T USB device
# mode runs /usr/sbin/dhcpd itself), but their own services are unconfigured
# and fail when apt starts them. Mask them so they never start.
systemctl mask --now dnsmasq.service isc-dhcp-server.service isc-dhcp-server6.service

# Remove graphical environment (needs no internet)
purge_installed ubuntu-desktop gdm3 snapd \
                'gnome-*' 'nautilus*' 'firefox*' 'thunderbird*' 'libreoffice*'
# Package installs, and an upgrade to the latest minor release
if [ "$OFFLINE" -eq 0 ]; then
    apt-get update
    apt-get install --show-progress -y fwupd curl wget nano vim evtest tmux
    apt-get dist-upgrade --show-progress -y
fi
apt-get clean

# ---- pixi -------------------------------------------------------------
# Environments stay per-user in ~/.pixi (PIXI_HOME left unset); only the
# package cache is shared, via the `users` group.
PIXI_CACHE=/var/cache/pixi

# setgid -> new entries inherit group `users`; the default ACL -> they also
# inherit group *write*, which pixi would otherwise drop (it creates cache
# directories 0755 regardless of umask).
install -d -o root -g users -m 2770 "$PIXI_CACHE"
setfacl -d -m u::rwx,g::rwx,m::rwx,o::--- "$PIXI_CACHE"

export PIXI_CACHE_DIR="$PIXI_CACHE"     # inherited by setup-controller.sh

# remote-setup.sh brings pixi from the TA laptop (same version), so this
# works offline. Owned by root: team accounts must not own the shared binary.
install -o root -g root -m 755 "$PIXI_FILE" /usr/local/bin/pixi

# Per-user settings. Login shells only -- systemd units and cron need
# PIXI_CACHE_DIR set in the unit, and `sudo` drops it (sudoers env_keep).
install -m 644 -t /etc/profile.d "${SCRIPT_DIR}"/conf/profile.d/pixi.sh

# Ctrl-C here ends only the controller step, not the whole setup. With the
# trap set, bash goes on after setup-controller is interrupted, and a
# Ctrl-C at a prompt makes its read fail, which answers "no".
trap 'printf "\n"' INT
if prompt 'Setup controller now? [Y/n]' y; then
    until setup-controller; do
        prompt 'Controller setup failed. Retry? [Y/n]' y || break
    done
else
    printf "Skipping controller setup. To setup later, open a terminal and run:\n  setup-controller\n\n"
fi
trap - INT

# ---- Car stack ---------------------------------------------------------
# The stack is packed on the TA's laptop (remote-setup.sh). Unpack it into
# STACK_HOME; f1tenth-unlv sources its activate.sh and starts the stack.
# activate.sh holds absolute paths, so unpack in place, not elsewhere and move.
STACK_HOME=/opt/f1tenth-unlv
install -m 755 "${SCRIPT_DIR}"/bin/f1tenth-unlv /usr/local/bin/f1tenth-unlv
# Keep the old stack until the new one unpacks, and put it back if not.
rm -rf "$STACK_HOME.old"
[ ! -e "$STACK_HOME" ] || mv "$STACK_HOME" "$STACK_HOME.old"
install -d -m 755 "$STACK_HOME"
if bash "$STACK_PACK" --output-directory "$STACK_HOME" --shell bash; then
    rm -rf "$STACK_HOME.old"
else
    rm -rf "$STACK_HOME"
    [ ! -e "$STACK_HOME.old" ] || mv "$STACK_HOME.old" "$STACK_HOME"
    echo "!! The stack didn't unpack. The car keeps its previous stack." >&2
    exit 1
fi

printf "Setup complete. Please reboot the system (sudo reboot) to apply changes.\n"

# TODO:
#  - maxn super: cat /etc/nvpmodel.conf; sudo nvpmodel -m <mode>

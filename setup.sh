#!/usr/bin/env bash
#
# ######## Jetson Setup ########
# 
# Please keep this script idempotent.
#

set -euo pipefail

usage() {
    echo "usage: sudo $0 [--car CAR] [--stack PACK_DIR]   (setup-remote.sh runs this for you)" >&2
    echo "  --car:   this car's name in config's TEAMS; its team accounts are created" >&2
    echo "  --stack: install the car stack from PACK_DIR/packed.tar (setup-remote.sh passes this)" >&2
    exit 1
}

STACK_PACK=""
CAR=""
while [ $# -gt 0 ]; do
    case "$1" in
        --car)   [ $# -ge 2 ] || usage; CAR=$2; shift 2 ;;
        --stack) [ $# -ge 2 ] || usage; STACK_PACK=$(realpath "$2"); shift 2 ;;
        *)       usage ;;
    esac
done

if [ "$(id -u)" -ne 0 ]; then
    usage
fi

# Some ways of starting this script (systemd-run, a bare service) leave HOME
# unset, and the pixi installer needs it. Use root's home in that case.
export HOME="${HOME:-/root}"

# Any unhandled failure ends the script with an explanation 
on_err() {                       # $1 = line number of the failing command
    local rc=$? line=$1
    trap - ERR                   # don't recurse if this handler itself fails
    set +x                       # keep the message readable
    printf '\n' >&2
    printf '!! setup failed (exit %d) at line %s\n' "$rc" "$line" >&2
    printf '   command: %s\n\n' "$BASH_COMMAND" >&2
    printf 'Fix the cause above, then run:\n' >&2
    printf '    sudo %s\n' "$0" >&2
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

# Settings from config (setup-remote.sh copies it here). Without it, the
# steps that need it are skipped.
CONFIG="${SCRIPT_DIR}/config"
if [ -f "$CONFIG" ]; then
    # shellcheck source=config.example
    source "$CONFIG"
else
    printf "No config file next to setup.sh; Wi-Fi will not be configured.\n"
fi
# setup-remote.sh runs this as root, so SUDO_USER is unset; config names the admin.
ADMIN_USER="${CAR_ADMIN:-${SUDO_USER:-}}"

# Prevent unnecessary cron tasks from causing lag spikes
chmod -x /etc/cron.*/man-db 2>/dev/null || true

# Add admin user to input group for joystick access
if [ -n "$ADMIN_USER" ]; then
    usermod -a -G dialout,input,users "$ADMIN_USER"
fi

# New accounts (adduser) join the same groups, plus student, which marks the
# team accounts. This replaces the stock file, which listed each setting twice.
groupadd -f student
install -m 644 "${SCRIPT_DIR}"/conf/adduser/adduser.conf /etc/adduser.conf

# ---- Team accounts -----------------------------------------------------
# The car's accounts in student match its TEAMS lines in config. New ones get
# TEAM_PASS, expired so it must be changed at first login. Each account's
# ROS_DOMAIN_ID goes in DOMAIN_IDS (user:id lines), which profile.d reads.
DOMAIN_IDS=/etc/f1tenth-unlv/domain-ids
install -m 644 -t /etc/profile.d "${SCRIPT_DIR}"/conf/profile.d/f1tenth-ros-domain.sh
if [ -z "$CAR" ]; then
    printf "No --car given; team accounts were left as they are.\n"
elif ! declare -p TEAMS >/dev/null 2>&1; then
    printf "TEAMS is not set in config; team accounts were left as they are.\n"
else
    declare -A team_ids=()
    for entry in "${TEAMS[@]}"; do
        IFS=: read -r t_car t_user t_id <<<"$entry"
        if [ "$t_car" = "$CAR" ]; then team_ids[$t_user]=$t_id; fi
    done

    for t_user in "${!team_ids[@]}"; do
        if ! id "$t_user" >/dev/null 2>&1; then
            [ -n "${TEAM_PASS:-}" ] || { echo "!! TEAM_PASS is not set in config" >&2; exit 1; }
            adduser --disabled-password --comment "" "$t_user"
            printf '%s:%s\n' "$t_user" "$TEAM_PASS" | chpasswd
            passwd --expire "$t_user"
        fi
        usermod -a -G student "$t_user"
    done

    install -d -m 755 "$(dirname "$DOMAIN_IDS")"
    for t_user in "${!team_ids[@]}"; do
        printf '%s:%s\n' "$t_user" "${team_ids[$t_user]}"
    done | sort >"$DOMAIN_IDS"
    chmod 644 "$DOMAIN_IDS"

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
fi

# Ethernet port setup for Hokuyo LIDAR
install -m 600 -t /etc/netplan "${SCRIPT_DIR}"/conf/netplan/05-hokuyo.yaml
# Device naming rules for VESC and controllers
install -m 644 -t /etc/udev/rules.d "${SCRIPT_DIR}"/conf/udev/*
# Disable wifi power saving
install -m 644 -t /etc/modprobe.d "${SCRIPT_DIR}"/conf/modprobe.d/*
# Install scripts. wifi-connect gets the Wi-Fi template spliced in as a heredoc.
install -m 744 -t /usr/local/bin "${SCRIPT_DIR}"/bin/setup-controller
WIFI_TEMPLATE="${SCRIPT_DIR}"/conf/netplan/10-wifi.yaml
wifi_connect=$(<"${SCRIPT_DIR}"/bin/wifi-connect)
wifi_connect=${wifi_connect//'@WIFI_TEMPLATE@'/$(<"$WIFI_TEMPLATE")}
printf '%s\n' "$wifi_connect" >/usr/local/bin/wifi-connect
chmod 744 /usr/local/bin/wifi-connect

# ---- Wi-Fi -------------------------------------------------------------
# networkd, through netplan, manages all networking; NetworkManager is masked.
# The car joins exactly one network, from config: conf/netplan/10-wifi.yaml with
# $WIFI_SSID and $WIFI_PASS filled in. 01-netcfg.yaml (the first-boot
# wizard's Wi-Fi) is replaced with one that keeps only the renderer, so the
# wizard's network can't come back next to ours. NetworkManager's own copies
# (90-NM-*.yaml) are removed.
# Takes effect at the next reboot; nothing is applied live, so an SSH session
# over Wi-Fi isn't cut off mid-setup.
systemctl disable NetworkManager.service NetworkManager-wait-online.service 2>/dev/null || true
systemctl mask NetworkManager.service NetworkManager-wait-online.service
rm -f /etc/netplan/90-NM-*.yaml

# wifi-connect (the temporary change) fills in the same template.
if [ -n "${WIFI_SSID:-}" ]; then
    install -m 600 -t /etc/netplan "${SCRIPT_DIR}"/conf/netplan/01-netcfg.yaml
    tmpl=$(<"$WIFI_TEMPLATE")
    tmpl=${tmpl//'$WIFI_SSID'/$WIFI_SSID}
    tmpl=${tmpl//'$WIFI_PASS'/${WIFI_PASS:-}}
    (umask 077; printf '%s\n' "$tmpl" >/etc/netplan/10-wifi.yaml)
    chmod 600 /etc/netplan/10-wifi.yaml
    netplan generate
    printf "Wi-Fi set to %s. It takes effect after a reboot.\n" "$WIFI_SSID"
else
    printf "WIFI_SSID is not set; the Wi-Fi configuration was left as it is.\n"
fi

# Set tty login as default (we're removing desktop environment)
systemctl set-default multi-user.target

# The dnsmasq and isc-dhcp-server packages stay installed (L4T USB device
# mode runs /usr/sbin/dhcpd itself), but their own services are unconfigured
# and fail when apt starts them. Mask them so they never start.
systemctl mask --now dnsmasq.service isc-dhcp-server.service isc-dhcp-server6.service
systemctl reset-failed dnsmasq.service isc-dhcp-server.service isc-dhcp-server6.service 2>/dev/null || true

# Package updates
apt-get update
apt-get install --show-progress -y fwupd curl wget nano vim evtest tmux
# Remove graphical environment
purge_installed ubuntu-desktop gdm3 snapd \
                'gnome-*' 'nautilus*' 'firefox*' 'thunderbird*' 'libreoffice*'
# Upgrade to latest minor release
apt-get dist-upgrade --show-progress -y
apt-get clean

# ---- pixi -------------------------------------------------------------
# Environments stay per-user in ~/.pixi (PIXI_HOME left unset); only the
# package cache is shared, via the `users` group.
PIXI_CACHE=/var/cache/pixi
PIXI_VERSION=latest

# setgid -> new entries inherit group `users`; the default ACL -> they also
# inherit group *write*, which pixi would otherwise drop (it creates cache
# directories 0755 regardless of umask).
install -d -o root -g users -m 2770 "$PIXI_CACHE"
setfacl -d -m u::rwx,g::rwx,m::rwx,o::--- "$PIXI_CACHE"

export PIXI_CACHE_DIR="$PIXI_CACHE"     # inherited by setup-controller.sh

curl -fsSL https://pixi.sh/install.sh |
    env PIXI_BIN_DIR=/usr/local/bin PIXI_NO_PATH_UPDATE=1 PIXI_NO_TELEMETRY=1 bash
# The release tarball's owner (uid 1001) survives extraction. Team accounts
# get uids from 1001 up, so one of them would own the shared pixi binary.
chown root:root /usr/local/bin/pixi

# Per-user settings. Login shells only -- systemd units and cron need
# PIXI_CACHE_DIR set in the unit, and `sudo` drops it (sudoers env_keep).
cat >/etc/profile.d/pixi.sh <<'EOF'
# Shared pixi package cache; environments stay per-user in ~/.pixi
export PIXI_CACHE_DIR=/var/cache/pixi
export PATH="$HOME/.pixi/bin:$PATH"
EOF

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
# The stack is packed on the TA's laptop (setup-remote.sh). Unpack it into
# STACK_HOME; f1tenth-unlv sources its activate.sh and starts the stack.
# activate.sh holds absolute paths, so unpack in place, not elsewhere and move.
STACK_HOME=/opt/f1tenth-unlv
install -m 755 "${SCRIPT_DIR}"/bin/f1tenth-unlv /usr/local/bin/f1tenth-unlv
if [ -n "$STACK_PACK" ]; then
    [ -f "$STACK_PACK/packed.tar" ] && [ -x "$STACK_PACK/pixi-unpack" ] || {
        echo "!! $STACK_PACK needs packed.tar and pixi-unpack (setup-remote.sh copies both)" >&2
        exit 1
    }
    rm -rf "$STACK_HOME"
    install -d -m 755 "$STACK_HOME"
    "$STACK_PACK/pixi-unpack" --output-directory "$STACK_HOME" --shell bash "$STACK_PACK/packed.tar"
else
    printf "No --stack given; the car stack was not installed or updated.\n"
    printf "To install it, run setup-remote.sh from the TA laptop.\n\n"
fi


printf "Setup complete. Please reboot the system (sudo reboot) to apply changes.\n"

# TODO:
#  - maxn super: cat /etc/nvpmodel.conf; sudo nvpmodel -m <mode>

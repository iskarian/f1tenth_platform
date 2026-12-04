#!/usr/bin/env bash
#
# ######## Jetson Setup ########
#
# remote-setup.sh copies this repo to the car and runs this there with sudo.
# Please keep this script idempotent.
#

set -euo pipefail

usage() { echo "usage: $0 --stack FILE --unpack FILE" >&2; exit 1; }

STACK_PACK="" UNPACK_BIN=""
while [ $# -gt 0 ]; do
    case "$1" in
        --stack)   [ $# -ge 2 ] || usage; STACK_PACK=$(realpath "$2"); shift 2 ;;
        --unpack)  [ $# -ge 2 ] || usage; UNPACK_BIN=$(realpath "$2"); shift 2 ;;
        *)       usage ;;
    esac
done

[ -n "$STACK_PACK" ] && [ -n "$UNPACK_BIN" ] || usage

# Some failures print nothing, so name the failing command.
trap 'printf "!! setup.sh failed at line %s (exit %d) on %s. Fix that and run remote-setup.sh again.\n" "$LINENO" "$?" "$BASH_COMMAND" >&2' ERR

purge_installed() {  # purge_installed <pkg|glob>... (skips packages that aren't installed)
    local pkgs
    # This is ugly, but there's no clean way to remove packages by glob.
    pkgs=$(dpkg-query -W -f='${db:Status-Abbrev} ${Package}\n' "$@" 2>/dev/null |
           awk '$1 !~ /^.n/ { print $2 }' || true)
    [ -n "$pkgs" ] || return 0
    apt purge --auto-remove --show-progress -y $pkgs
}

SCRIPT_DIR=$(dirname "$(realpath -s "${BASH_SOURCE[0]}")")
WIFI_TEMPLATE=/usr/local/share/f1tenth_platform/10-wifi.yaml

# Read settings from config, which remote-setup.sh copies here.
# shellcheck source=config.example
source "${SCRIPT_DIR}/config"

# Prevent unnecessary cron tasks from causing lag spikes
chmod -x /etc/cron.*/man-db 2>/dev/null || true

# Add the admin to dialout (VESC) and input (joysticks).
usermod -a -G dialout,input "$CAR_ADMIN"

# Add admin to SUDOERS
echo "$CAR_ADMIN ALL=(ALL) NOPASSWD: ALL" | install -m 440 /dev/stdin /etc/sudoers.d/f1tenth-admin

# New accounts join the hardware groups, plus student (team accounts).
groupadd -f student
install -m 644 "${SCRIPT_DIR}"/conf/adduser/adduser.conf /etc/adduser.conf

# ---- Team accounts -----------------------------------------------------
# student holds this car's TEAMS accounts. New ones get an expired
# DEFAULT_TEAM_PASS. Each gets /etc/f1tenth/ros-env/USER with its ROS_DOMAIN_ID,
# owned by root so the team can't change it.
CAR=$(hostname)
install -m 644 -t /etc/profile.d "${SCRIPT_DIR}"/conf/profile.d/ros-env.sh
ROS_ENV_DIR=/etc/f1tenth/ros-env
rm -rf "$ROS_ENV_DIR"
install -d -m 755 "$ROS_ENV_DIR"
declare -A team_ids=()
for entry in ${TEAMS[@]+"${TEAMS[@]}"}; do
    [ -n "$entry" ] || continue
    IFS=: read -r t_car t_user t_id <<<"$entry"
    if [ "$t_car" = "$CAR" ]; then team_ids[$t_user]=$t_id; fi
done

for t_user in "${!team_ids[@]}"; do
    if ! id "$t_user" >/dev/null 2>&1; then
        adduser --disabled-password --comment "" "$t_user"
        printf '%s:%s\n' "$t_user" "$DEFAULT_TEAM_PASS" | chpasswd
        passwd --expire "$t_user"
    fi
    usermod -a -G student "$t_user"
    printf 'export ROS_DOMAIN_ID=%s\n' "${team_ids[$t_user]}" |
        install -m 644 /dev/stdin "$ROS_ENV_DIR/$t_user"
done

# ---- Sharing the car ---------------------------------------------------
# One team at a time. f1-run holds /run/lock/f1tenth.lock while a team
# drives. A dropped connection stops it within about a minute (the sshd
# drop-in). Anything left running is fixed by restarting the car.
install -m 644 -t /etc/tmpfiles.d "${SCRIPT_DIR}"/conf/tmpfiles.d/f1tenth.conf
systemd-tmpfiles --create /etc/tmpfiles.d/f1tenth.conf
install -D -m 644 -t /etc/ssh/sshd_config.d "${SCRIPT_DIR}"/conf/sshd_config.d/f1tenth.conf
sshd -t
systemctl reload ssh
# Remove the takeover and the shell gate from older setups. Restarting the
# car replaces the takeover.
rm -f /usr/local/sbin/f1tenth-takeover /etc/sudoers.d/f1tenth-takeover \
    /etc/systemd/logind.conf.d/f1tenth.conf /etc/profile.d/f1tenth-gate.sh
# f1-stack replaced the f1tenth-unlv launcher.
rm -f /usr/local/bin/f1tenth-unlv
# This repo was called f1tenth_setup before.
rm -rf /usr/local/share/f1tenth_setup
# pixi run deploy (and f1 ready) send a team's environment as a pixi-pack
# directory
install -m 755 "$UNPACK_BIN" /usr/local/bin/pixi-unpack

# Remove unused student accounts (deletes home directories)
IFS=, read -r -a members <<<"$(getent group student | cut -d: -f4)"
for m in "${members[@]}"; do
    if [ -n "$m" ] && [ -z "${team_ids[$m]+x}" ]; then deluser --remove-home "$m"; fi
done

install -m 600 -t /etc/netplan "${SCRIPT_DIR}"/conf/netplan/05-hokuyo.yaml
install -m 644 -t /etc/udev/rules.d "${SCRIPT_DIR}"/conf/udev/*
install -m 644 -t /etc/modprobe.d "${SCRIPT_DIR}"/conf/modprobe.d/*
install -m 755 -t /usr/local/bin "${SCRIPT_DIR}"/bin/setup-controller "${SCRIPT_DIR}"/bin/wifi-connect
install -D -m 644 "${SCRIPT_DIR}"/conf/netplan/10-wifi.yaml "$WIFI_TEMPLATE"

# ---- Wi-Fi -------------------------------------------------------------
# networkd only, with the one network from config. It applies at the next
# reboot, so an SSH session over Wi-Fi stays up.
systemctl mask NetworkManager.service NetworkManager-wait-online.service
rm -f /etc/netplan/90-NM-*.yaml

if [ -n "${WIFI_SSID:-}" ]; then
    install -m 600 -t /etc/netplan "${SCRIPT_DIR}"/conf/netplan/01-netcfg.yaml
    # shellcheck disable=SC2016 # envsubst gets the variable names
    WIFI_SSID=$WIFI_SSID WIFI_PASS=${WIFI_PASS:-} envsubst '$WIFI_SSID $WIFI_PASS' <"$WIFI_TEMPLATE" |
        install -m 600 /dev/stdin /etc/netplan/10-wifi.yaml
    netplan generate
fi

# Set tty login as default (we're removing desktop environment)
systemctl set-default multi-user.target

# Mask these unconfigured services. L4T USB mode runs dhcpd itself.
systemctl mask --now dnsmasq.service isc-dhcp-server.service isc-dhcp-server6.service

# Remove graphical environment (needs no internet)
purge_installed ubuntu-desktop gdm3 snapd \
                'gnome-*' 'nautilus*' 'firefox*' 'thunderbird*' 'libreoffice*'
# Package installs, and an upgrade to the latest minor release
if timeout 5 bash -c ': </dev/tcp/ports.ubuntu.com/80' 2>/dev/null; then
    apt-get update
    apt-get install --show-progress -y fwupd curl wget nano vim evtest tmux
    apt-get dist-upgrade --show-progress -y
else
    echo "No internet, so apt is skipped."
fi
apt-get clean

# ---- Car stack ---------------------------------------------------------
# Unpack in place, since activate.sh (which f1-stack sources) holds absolute paths.
STACK_HOME=/opt/f1tenth-unlv
# Remove pixi from older setups, since the car no longer uses it.
rm -rf /usr/local/bin/pixi /var/cache/pixi /etc/profile.d/pixi.sh
install -m 755 -t /usr/local/bin "${SCRIPT_DIR}"/bin/f1-stack "${SCRIPT_DIR}"/bin/f1-run
rm -rf "$STACK_HOME"
install -d -m 755 "$STACK_HOME"
bash "$STACK_PACK" --output-directory "$STACK_HOME" --shell bash

# TODO:
#  - maxn super: cat /etc/nvpmodel.conf; sudo nvpmodel -m <mode>

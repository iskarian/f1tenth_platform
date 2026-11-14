#!/bin/bash
#
# ######## Jetson Setup ########
# 
# Please keep this script idempotent.
#

set -euo pipefail

if [ "$(id -u)" -ne 0 ]; then
    echo "usage: sudo $0" >&2
    exit 1
fi

# Show all commands that run from this point on
set -x

# Prevent unnecessary cron tasks from causing lag spikes
chmod -x /etc/cron.*/mandb*

apt update
apt install -y iwd fwupd curl wget nano vim evtest

# Ethernet port setup
install -m 644 -t /etc/systemd/network conf/network/*
# Wifi
install -m 600 -t /var/lib/iwd conf/iwd/*.psk
install -m 644 conf/iwd/main.conf /etc/iwd/main.conf
# Device naming rules
install -m 644 -t /etc/udev/rules.d conf/udev/*

# TODO: Install stack

# Switch to iwd
systemctl stop network-manager & systemctl mask network-manager
systemctl stop wpa_supplicant & systemctl mask wpa_supplicant
systemctl enable --now iwd
systemctl enable --now systemd-networkd
systemctl enable --now systemd-timesyncd

# Set tty login as default
systemctl set-default multi-user

# Remove graphical environment
apt purge --auto-remove -y ubuntu-desktop gdm3 gnome-* nautilus* firefox* thunderbird* snapd libreoffice*

# Remove networkmanager-based networking auto-installed by graphical environment
apt purge --auto-remove -y dnsmasq network-manager wpasupplicant isc-dhcp-client isc-dhcp-server

# Upgrade
apt upgrade -y

# Set up pixi
#   To install a specific version:
#     PIXI_VERSION=v0.90.0
# TODO: make this idempotent
curl -fsSL https://pixi.sh/install.sh | PIXI_BIN_DIR=/usr/local/bin PIXI_NO_PATH_UPDATE=1 bash

usermod -a -G dialout -G plugdev "$SUDO_USER"

# TODO:
#  - automatically assign ip to Hokuyo
#  - maxn super: cat /etc/nvpmodel.conf; sudo nvpmodel -m <mode>

# Automatically installed by f1tenth_setup
# shellcheck shell=sh

# Each team account's ROS_DOMAIN_ID, from TEAMS in f1tenth_setup's config.
_f1_id=$(awk -F: -v u="$(id -un)" '$1 == u { print $2 }' /etc/f1tenth-unlv/domain-ids 2>/dev/null)
[ -z "$_f1_id" ] || export ROS_DOMAIN_ID="$_f1_id"
unset _f1_id

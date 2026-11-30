# Automatically installed by f1tenth_setup

# Team accounts don't get an interactive shell. They run everything through f1
# on their laptop, which keeps to one team on the car at a time. Commands run
# over ssh, like f1 and rsync, don't read this file.
case $- in
*i*)
    if id -nG | grep -qw student; then
        printf '!! Team accounts cannot open a shell on the car. Use f1 on your laptop instead.\n' >&2
        exit 1
    fi
    ;;
esac

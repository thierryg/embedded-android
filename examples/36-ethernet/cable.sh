#!/system/bin/sh
# cable.sh - a virtual Ethernet port with a machine at the other end of the cable. Runs as root.
#
#   cable.sh plug IFACE ADDRESS/PREFIX    create IFACE; its peer lives in another network
#                                         namespace, where it has ADDRESS and a small server
#   cable.sh link up|down                 state of the link at the other end
#   cable.sh unplug IFACE                 remove everything
state=/data/local/tmp/cable.pid
case $1 in
plug)
    ip link add "$2" type veth peer name far0 || exit 1
    # a process that does nothing keeps the namespace of the other machine
    setsid unshare -n sleep 300 </dev/null >/dev/null 2>&1 &
    echo $! >$state
    sleep 0.3
    read -r pid <$state
    ip link set far0 netns "$pid"
    nsenter -t "$pid" -n ip addr add "$3" dev far0
    nsenter -t "$pid" -n ip link set far0 up
    setsid nsenter -t "$pid" -n -- nc -L -p 7777 echo "hello from the other end" \
        </dev/null >/dev/null 2>&1 &
    echo $! >>$state
    ;;
link)
    read -r pid <$state
    nsenter -t "$pid" -n ip link set far0 "$2"
    ;;
unplug)
    while read -r pid; do kill "$pid" 2>/dev/null; done <$state
    rm $state
    ip link del "$2" 2>/dev/null
    ;;
*)  echo "usage: cable.sh plug IFACE ADDRESS/PREFIX | link up|down | unplug IFACE" >&2; exit 2 ;;
esac

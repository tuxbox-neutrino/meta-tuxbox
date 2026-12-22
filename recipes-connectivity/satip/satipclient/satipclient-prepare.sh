#!/bin/sh
# Runs before satipclient and lets it start or not. Neutrino assigns the
# entries of the file to the frontends satipclient makes of them, so it has to
# read the file as it was at this start, also when it is changed before the
# next one. After a crash satipclient comes back only with that same file, as
# Neutrino still knows those tuners. The number of frontends there are now
# tells satipclient-wait how many have come.

dir=${RUNTIME_DIRECTORY:-/run/satipclient}

if [ -e "$dir/vtuner.conf" ] && ! cmp -s /etc/vtuner.conf "$dir/vtuner.conf"; then
	echo "satipclient: not started again, /etc/vtuner.conf is not the one Neutrino knows" >&2
	exit 1
fi

umask 077
cp /etc/vtuner.conf "$dir/vtuner.conf" || exit 1

set -- /dev/dvb/adapter0/frontend*
[ -e "$1" ] || shift
echo $# > "$dir/frontends"

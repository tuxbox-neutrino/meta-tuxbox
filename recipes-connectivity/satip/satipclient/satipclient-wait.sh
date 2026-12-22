#!/bin/sh
# Runs after the start of satipclient, which counts as started when this has
# ended: Neutrino looks for its tuners once, so the frontends have to be there
# before. A frontend that does not come must not keep Neutrino from starting.

dir=${RUNTIME_DIRECTORY:-/run/satipclient}

# The entries satipclient makes a tuner of, read by its rules: a line has two
# fields, an empty last one being none; its number is read by atoi(); lines of
# one number add up; a tuner needs the client, an address and a type.
entries=$(awk -F= '
	{ n = $NF == "" ? NF - 1 : NF }
	n == 2 {
		i = $1
		sub(/^[[:space:]]+/, "", i)
		sign = i ~ /^-/ ? "-" : ""
		sub(/^[-+]/, "", i)
		sub(/[^0-9].*/, "", i)
		sub(/^0+/, "", i)
		i = i == "" ? "0" : sign i
		fields = split($2, field, ",")
		for (f = 1; f <= fields; f++) {
			parts = split(field[f], part, ":")
			if (parts > 2 || (parts == 2 && part[2] != "")) {
				value[part[1], i] = part[2]
				seen[i] = 1
			}
		}
	}
	END {
		for (i in seen)
			if (value["vtuner_type", i] == "satip_client" && value["ipaddr", i] != "" && ("tuner_type", i) in value)
				c++
		print c + 0
	}
' "$dir/vtuner.conf")
read -r before < "$dir/frontends"

# For five to six seconds, by the clock: while the box starts, a look can take
# long itself, and systemd ends the client where a start takes ten seconds.
read -r now rest < /proc/uptime
end=$((${now%%.*} + 6))
while :; do
	set -- /dev/dvb/adapter0/frontend*
	[ -e "$1" ] || shift
	come=$(($# - before))
	# One that comes meanwhile may be a tuner of the box itself: no more
	# count than satipclient holds virtual tuners open.
	held=$(ls -l "/proc/$MAINPID/fd" 2> /dev/null | grep -c '/vtuner[0-9]')
	[ "$come" -le "$held" ] || come=$held
	[ "$come" -lt "$entries" ] || exit 0
	read -r now rest < /proc/uptime
	[ "${now%%.*}" -lt "$end" ] && kill -0 "$MAINPID" 2> /dev/null || break
	sleep 0.1
done

echo "satipclient: $come of $entries network tuners are there" >&2
exit 0

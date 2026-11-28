#!/bin/sh
# CM3Y auto day/night (no photoresistor). Uses ISP analog gain (1024 = 1x).
# GPIO16 drives IR-cut AND the IR LEDs together (factory isp.config: ir_cut_gpio=ir_led_gpio=16).
# Day -> night: gain >= NIGHT_GAIN for NIGHT_COUNT consecutive checks.
# Night -> day: IR LEDs light the scene, so gain alone is misleading. Every PROBE_INTERVAL s,
#   briefly turn IR off (GPIO16=0), let AE settle, measure; go day only if gain < DAY_GAIN.
NIGHT_GAIN=${NIGHT_GAIN:-6144}     # ~6x
DAY_GAIN=${DAY_GAIN:-2048}         # ~2x (hysteresis 3x)
NIGHT_COUNT=${NIGHT_COUNT:-3}
CHECK_INTERVAL=${CHECK_INTERVAL:-5}
PROBE_INTERVAL=${PROBE_INTERVAL:-300}
PROBE_SETTLE=${PROBE_SETTLE:-4}
URL="localhost/metrics/isp?value=isp_again"
G=/sys/class/gpio/gpio16/value
log() { logger -t daynight "$*"; }
gain() { wget -q -T2 "$URL" -O - 2>/dev/null; }
day() { wget -q -T2 localhost/night/off -O /dev/null; mode=day; log "day (gain $1)"; }
night() { wget -q -T2 localhost/night/on -O /dev/null; mode=night; log "night (gain $1)"; }

sleep 20
mode=unknown; n=0; t=0
g=$(gain); [ -n "$g" ] && [ "$g" -ge "$NIGHT_GAIN" ] && night "$g" || day "${g:-?}"
while true; do
	sleep $CHECK_INTERVAL
	g=$(gain); [ -z "$g" ] && continue
	if [ "$mode" = day ]; then
		if [ "$g" -ge "$NIGHT_GAIN" ]; then n=$((n+1)); else n=0; fi
		[ $n -ge $NIGHT_COUNT ] && { night "$g"; n=0; t=0; }
	else
		t=$((t+CHECK_INTERVAL))
		if [ $t -ge $PROBE_INTERVAL ]; then
			t=0
			echo 0 > $G; sleep $PROBE_SETTLE; p=$(gain)
			if [ -n "$p" ] && [ "$p" -lt "$DAY_GAIN" ]; then day "$p"; else echo 1 > $G; log "probe stays night (gain ${p:-?})"; fi
		fi
	fi
done

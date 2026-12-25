#!/bin/bash
# Front-LED control for the Beepy. Run as the normal user; writes go through
# sudo only when /sys/firmware/beepy is not writable.

SYSPATH=/sys/firmware/beepy

usage() {
	echo "Usage: led.sh {on|off|red|pulse|random} [brightness]"
	echo "Brightness is 1-255. The default is 32."
}

beepy_write() {
	local path="$SYSPATH/$1"
	if [[ -w "$path" ]]; then
		printf '%s\n' "$2" >"$path"
	else
		printf '%s\n' "$2" | sudo tee "$path" >/dev/null
	fi
}

# Write color channels first, then the mode that applies them.
led_control() {
	local mode=$1
	if [[ $# -gt 1 ]]; then
		beepy_write led_red "$2"
		beepy_write led_green "$3"
		beepy_write led_blue "$4"
	fi
	beepy_write led "$mode"
}

if [[ $# -lt 1 ]]; then
	usage
	exit 1
fi

value=32
if [[ -n ${2:-} ]]; then
	if [[ "$2" =~ ^[0-9]+$ ]] && ((10#$2 >= 1 && 10#$2 <= 255)); then
		value=$2
	else
		echo "Brightness must be 1-255" >&2
		usage
		exit 1
	fi
fi

case $1 in
on)
	led_control 1 "$value" "$value" "$value"
	;;
red)
	led_control 1 "$value" 0 0
	;;
pulse)
	while true; do
		for pulse in {0..32}; do
			led_control 1 "$pulse" "$pulse" "$pulse"
			sleep 0.02
		done
		for pulse in {32..0}; do
			led_control 1 "$pulse" "$pulse" "$pulse"
			sleep 0.02
		done
		sleep 1.5
	done
	;;
random)
	while true; do
		red=$(shuf -i 0-"$value" -n 1)
		green=$(shuf -i 0-"$value" -n 1)
		blue=$(shuf -i 0-"$value" -n 1)
		led_control 1 "$red" "$green" "$blue"
		sleep 0.5
	done
	;;
off)
	led_control 0 0 0 0
	;;
*)
	usage
	exit 1
	;;
esac

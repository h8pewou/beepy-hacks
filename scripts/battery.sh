#!/bin/bash
# Print a battery percentage and, when the cached reading is stale, log it
# and color the front LED. Safe to call often: readings are reused for CACHEAGE
# seconds. The log line keeps a two-field timestamp so field 3 stays the
# percentage, which is what battery_tail.sh and GNU screen display.

CACHEFILE="${BEEPY_BATTERY_LOG:-$HOME/battery.log}"
CACHEAGE=60
# Raw ADC endpoints. RAWMAX is treated as 100%, RAWMIN as 0%.
RAWMAX=2450
RAWMIN=1930
RAWSPAN=$((RAWMAX - RAWMIN))
SYSPATH=/sys/firmware/beepy

beepy_write() {
	local path="$SYSPATH/$1"
	if [[ -w "$path" ]]; then
		printf '%s\n' "$2" >"$path"
	else
		printf '%s\n' "$2" | sudo tee "$path" >/dev/null
	fi
}

# Colors are written before the mode register so the new color is what the
# firmware applies. Channels are 0-255, and anything near the top is glaring
# on the front LED, so the indicator stays in a dim range.
led_control() {
	local mode=$1 red=${2:-0} green=${3:-0} blue=${4:-0}
	beepy_write led_red "$red"
	beepy_write led_green "$green"
	beepy_write led_blue "$blue"
	beepy_write led "$mode"
}

battery_led() {
	local value=${1%\%}
	local red green mode=1
	[[ "$value" =~ ^[0-9]+$ ]] || return 0
	# Original meter was 0-10. Multiply by 4 so it is visible without lighting
	# the whole device. 100% is green 40; a low battery flashes red 32.
	red=$(((100 - value) / 10 * 4))
	if ((value > 30)); then
		green=$(((10 - (100 - value) / 10) * 4))
	elif ((value > 10)); then
		green=4
	else
		red=32
		green=0
		mode=2
	fi
	led_control "$mode" "$red" "$green" 0
}

read_cached_percent() {
	local line
	line=$(tail -1 "$CACHEFILE") || return 1
	# Timestamp is "HH:MM DD.MM", so the percentage is the third field.
	awk '{print $3}' <<<"$line"
}

cache_is_fresh() {
	local modified now
	[[ -f "$CACHEFILE" ]] || return 1
	modified=$(stat --format=%Y "$CACHEFILE" 2>/dev/null) || return 1
	now=$(date +%s)
	((modified + CACHEAGE > now))
}

if cache_is_fresh; then
	percent=$(read_cached_percent) || exit 1
	printf '%s\n' "$percent"
	battery_led "$percent"
	exit 0
fi

percent_fw=$(cat "$SYSPATH/battery_percent")
voltage=$(cat "$SYSPATH/battery_volts")
# Discard one sample, then average the next five.
cat "$SYSPATH/battery_raw" >/dev/null
raw_sum=0
raw_values=()
for _ in 1 2 3 4 5; do
	raw=$(cat "$SYSPATH/battery_raw")
	raw_values+=("$raw")
	raw_sum=$((raw_sum + raw))
done
raw=$((raw_sum / ${#raw_values[@]}))
percent_calc=$(((raw - RAWMIN) * 100 / RAWSPAN))
if ((percent_calc > 100)); then
	percent_calc=100
elif ((percent_calc < 0)); then
	percent_calc=0
fi

printf '%s %s%% %s%% %sv %s %s %s\n' \
	"$(date +'%H:%M %d.%m')" \
	"$percent_calc" \
	"$percent_fw" \
	"$voltage" \
	"$((raw - RAWMIN))" \
	"$raw" \
	"${raw_values[*]}" >>"$CACHEFILE"

printf '%s%%\n' "$percent_calc"
battery_led "${percent_calc}%"

#!/bin/bash
# One-line battery percentage for the GNU screen status line.
# battery.sh caches readings, so calling this every minute is cheap.

dir=$(dirname "$(readlink -f "$0")")
exec "$dir/battery.sh"

#!/bin/bash
# Runs playtest scenarios side by side, off-screen. usage: tools/play.sh "<scenario>[:extra args]" ... (max 3 at once)
cd "$(dirname "$0")/.."
for s in "$@"; do n=${s%%:*}; x=""; [[ $s == *:* ]] && x=${s#*:}; rm -f shots/tmp/${n}_*.png; tools/g.sh ${T:-75} -- --test --play=$n --out=shots/tmp/$n $x > .cache/play_$n.log 2>&1 & done; wait
for s in "$@"; do n=${s%%:*}; echo "== $n"; grep -E "^  \[|^  reached|^     unit|^PLAY|^MEASURE" .cache/play_$n.log | cut -c1-200; grep -E "ERROR|WARNING" -A3 .cache/play_$n.log | grep -vE "RID|leaked|BUG|unref|still in use|resource.cpp|object.cpp|^--|backtrace" | cut -c1-210 | sort | uniq -c | sort -rn | head -${L:-14}; done

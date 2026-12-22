#!/bin/bash
# Captures the 8 fixed viewpoints in two parallel off-screen runs and builds a contact sheet. usage: tools/shots.sh [quality] [out prefix]
cd "$(dirname "$0")/.."; Q=${1:-2}; O=${2:-shots/tmp/v}
tools/g.sh 100 -- --test --quality=$Q --out=$O --views=diner_corner,main_street,alley,yard > .cache/v1.log & tools/g.sh 100 -- --test --quality=$Q --out=$O --views=subway,scaffold,avenue,rooftop > .cache/v2.log & wait
grep -hE "ERROR|gpu|built|Parse" -A2 .cache/v1.log .cache/v2.log | grep -vE "RID|leaked|^--" | cut -c1-220 | sort | uniq -c | sort -rn | head -${LINES_MAX:-16}
node tools/sheet.mjs .cache/s.jpg 960 2 ${O}_diner_corner.png ${O}_main_street.png ${O}_alley.png ${O}_yard.png ${O}_subway.png ${O}_scaffold.png ${O}_avenue.png ${O}_rooftop.png

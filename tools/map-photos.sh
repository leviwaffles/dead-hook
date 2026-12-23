#!/bin/bash
# Photographs the city from above, off-screen, and lays the pictures out as the map's one texture. Run again whenever blocks change.
cd "$(dirname "$0")/.."; mkdir -p .cache/map; rm -f .cache/map/m_*.png
RES=1320x800 tools/g.sh 110 -- --test --quality=2 --play=mapphotos --out=.cache/map/m > .cache/map.log; grep -E "photographed|ERROR" .cache/map.log | head
node tools/map-sheet.mjs

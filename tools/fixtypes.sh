#!/bin/bash
# Repeatedly parse-checks and loosens untyped inferences that GDScript cannot resolve.
cd "$(dirname "$0")/.."
for i in 1 2 3 4 5 6; do
  tools/check.sh 100 200 > .cache/chk.txt
  grep -A1 "Cannot infer the type" .cache/chk.txt | tr '\n' ' ' | sed 's/SCRIPT ERROR/\n&/g' | sed -nE 's/.*type of "([^"]+)".*res:\/\/([^:]+):([0-9]+).*/\1 \2 \3/p' | sort -u > .cache/fx.txt
  [ -s .cache/fx.txt ] || break
  while read v f l; do sed -i -E "${l}s/var $v :=/var $v =/" "$f"; echo "$f:$l $v"; done < .cache/fx.txt
done
grep -v "Compile Error\|:0)" .cache/chk.txt | head -40

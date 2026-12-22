#!/bin/sh
# Builds every look, a few at a time. Usage: all.sh PYTHON [name ...]
py=$1; shift
cd "$(dirname "$0")"
names=${*:-$($py -c 'from looks import LOOKS; print(*LOOKS)')}
echo $names | tr ' ' '\n' | xargs -P 3 -I{} sh -c "$py build.py {} > \${MARROW_BUILD:-../../build}/people/{}.log 2>&1 || echo FAILED {}"
grep -h '^BUILT' ${MARROW_BUILD:-../../build}/people/*.log

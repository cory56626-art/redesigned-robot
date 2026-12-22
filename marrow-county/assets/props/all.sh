#!/bin/sh
# all.sh PYTHON [names]: three at a time
cd "$(dirname "$0")" || exit 1
PY=$1; shift
[ $# -eq 0 ] && set -- $($PY -c 'from catalogue import PROPS; print(" ".join(PROPS))')
printf '%s\n' "$@" | xargs -P 3 -n 4 $PY props.py 2>&1 | grep -E '^(BUILT|FAILED)|Error'

#!/bin/bash
set -euo pipefail
pid=${1:?Pass the host PID}
state=${2:?Pass a state name}
samples=${3:-25}
[[ $pid =~ ^[0-9]+$ && $samples =~ ^[1-9][0-9]*$ && $state =~ ^[a-zA-Z0-9_-]+$ ]] || exit 2
identity=$(ps -p "$pid" -o lstart=,comm=)
[[ $identity == */CoveDock ]] || { echo "Expected CoveDock process" >&2; exit 1; }
echo 'utc,state,cpu_percent,rss_kib,cpu_time'
for ((i=0; i<samples; i++)); do
    if ((i)); then sleep 5; fi
    [[ $(ps -p "$pid" -o lstart=,comm=) == "$identity" ]] || exit 1
    LC_ALL=C ps -p "$pid" -o %cpu=,rss=,time= | awk -v stamp="$(date -u +%FT%TZ)" -v state="$state" 'BEGIN {OFS=","} {print stamp,state,$1,$2,$3}'
done

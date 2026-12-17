#!/bin/sh
# Copy the final LibreLane results of sram_addr_path into pnr/.
# Usage (from the repository root):
#   sh scripts/collect_pnr.sh            # newest run
#   sh scripts/collect_pnr.sh <tag>      # a specific run, e.g. RUN_2026-12-17_10-00-00
set -e

RUNS=librelane/sram_addr_path/runs

if [ -n "$1" ]; then
    TAG="$1"
else
    TAG=$(ls -1t "$RUNS" 2>/dev/null | head -n 1)
fi

if [ -z "$TAG" ] || [ ! -d "$RUNS/$TAG/final" ]; then
    echo "No finished LibreLane run found in $RUNS (tag: '${TAG}')" >&2
    exit 1
fi

FINAL="$RUNS/$TAG/final"
mkdir -p pnr
cp "$FINAL/metrics.json"              pnr/
cp "$FINAL/gds/sram_addr_path.gds"    pnr/
echo "Copied results of run $TAG into pnr/"

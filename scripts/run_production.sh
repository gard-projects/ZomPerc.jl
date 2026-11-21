#!/usr/bin/env bash
# Production sweeps (decisions D50–D53), one after another on 8 threads. Start with
#   nohup scripts/run_production.sh > results/setup/<date>-production.log 2>&1 &
# so they keep running after disconnecting. An interrupted sweep continues with
#   julia --project=. --threads 8 run.jl --resume results/batch/<folder>
cd "$(dirname "$0")/.." || exit 1
for cfg in fine_N50 fine_N100 wide_N100 fine_N250 wide_N250; do
    echo "=== $(date '+%F %T') start $cfg"
    julia --project=. --threads 8 run.jl --config "configs/sweeps/$cfg.toml"
    echo "=== $(date '+%F %T') end $cfg (exit $?)"
done
echo "=== $(date '+%F %T') all production sweeps finished"

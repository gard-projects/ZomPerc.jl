# Usage:
#   julia --project=. run.jl --config configs/explore.toml
#   julia --project=. --threads 8 run.jl --config configs/sweep.toml
using ZomPerc

exit(ZomPerc.main(ARGS))

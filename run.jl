# Purpose: command-line entry point of the model. It hands the arguments to
# ZomPerc.main, which reads a TOML config and runs one exploratory or presentation run,
# or a batch sweep (see README.md for all options).
#
# Usage:
#   julia --project=. run.jl --config configs/explore.toml
#   julia --project=. --threads 8 run.jl --config configs/sweep.toml
using ZomPerc

exit(ZomPerc.main(ARGS))

# ZomPerc

Zombie Percolation Threshold: estimating the critical threshold $\alpha_c$ of a stochastic
SEZR lattice model (with an exposed state and zombie movement), implemented in Julia with Agents.jl
(IKT467, University of Agder).

## Setup

    git clone git@github.com:gard-projects/ZomPerc.jl.git
    cd ZomPerc.jl
    julia --project=. -e 'using Pkg; Pkg.instantiate()'

The exact package versions are pinned in `Manifest.toml`, and the Julia version
is recorded there as `julia_version`.

## Usage

    julia --project=. run.jl --config configs/explore.toml
    julia --project=. --threads 8 run.jl --config configs/sweep.toml
    julia --project=. run.jl --config configs/presentation/N5/critical_span.toml --fps 4
    julia --project=. run.jl --config configs/sweeps/fine_N250.toml --dry-run
    julia --project=. scripts/demo.jl [--presentation]

`mode` in a config is `explore` (one run, snapshots every τ), `presentation` (one run
on a small lattice, one frame per event) or `sweep` (batch). `--dry-run` prints the
replications a config entails without running them. `docs/RESULTS.md` lists the
command behind every figure.

Each run writes to its own folder under `results/`, together with a copy of its
configuration, so any run can be reproduced from that folder alone.

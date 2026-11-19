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

Each run writes to its own folder under `results/`, together with a copy of its
configuration, so any run can be reproduced from that folder alone.

module ZomPerc

using Agents, Random, TOML, Dates
using ArgParse
using DataFrames, CSV
using Statistics, StatsBase, GLM, Interpolations, Bootstrap
using CairoMakie

export CellState, Susceptible, Removed, Occupied, Mode, Exposed, Zombie
export Params, Individual, InvariantViolation, ConfigError
export RunOptions, ExploreConfig, SweepConfig, load_config, parse_config
export n_gridpoints, grid_index, replication_seed, gridpoint_params, results_category

include("types.jl")
include("config.jl")
include("cli.jl")
include("io.jl")
include("model.jl")
include("events.jl")
include("observables.jl")
include("explore.jl")
include("batch.jl")
include("analysis.jl")

end # module

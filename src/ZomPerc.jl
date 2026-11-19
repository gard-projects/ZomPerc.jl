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
export Lattice, new_model, model_from_state, neighbour_table
export Regime, EngagedMobile, Engaged, Roaming, Blocked, regime
export zombie_rate, agent_rate, total_rate, count_neighbours, nth_neighbour
export set_cell!, bite!, kill!, move!, convert!, check_consistency, check_counters
export is_spanning, is_contained
export EventKind, BiteEvent, KillEvent, MoveEvent, ConversionEvent, EventRecord
export ReplicationResult, run_replication, run_model!, start_clocks!, n_events
export recent_events, check_rates

include("types.jl")
include("config.jl")
include("cli.jl")
include("io.jl")
include("model.jl")
include("events.jl")
include("scheduler.jl")
include("replication.jl")
include("observables.jl")
include("explore.jl")
include("batch.jl")
include("analysis.jl")

end # module

# Purpose: the package module. It loads the dependencies, lists what the package
# exports and includes the source files in dependency order (types first, analysis last).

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
export entailed_replications, is_presentation, write_animation
export Lattice, new_model, model_from_state, neighbour_table
export Regime, EngagedMobile, Engaged, Roaming, Blocked, regime
export zombie_rate, agent_rate, total_rate, count_neighbours, nth_neighbour
export set_cell!, bite!, kill!, move!, convert!, check_consistency, check_counters
export is_spanning, is_contained
export EventKind, BiteEvent, KillEvent, MoveEvent, ConversionEvent, EventRecord
export ReplicationResult, run_replication, run_model!, start_clocks!, n_events
export recent_events, check_rates
export cluster_sizes, Series, frame
export run_explore, results_root, new_run_dir, result_row, plot_span_probability
export reference_replication, CheckResult, zvalue, apply_pass_rule
export check_confrontation, check_latent, check_rate_scaling, check_msd, msd_displacements
export check_against_reference
export run_sweep, sweep_summary, run_one
export analyse_sweep, estimate_alpha_c, logistic_estimate, linear_estimate
export interpolation_estimate, correlation_table, estimator_behaviour, finite_size_table
export plot_sweep_feasibility, plot_finite_size

include("types.jl")
include("config.jl")
include("cli.jl")
include("model.jl")
include("events.jl")
include("scheduler.jl")
include("clusters.jl")
include("replication.jl")
include("observables.jl")
include("io.jl")
include("plots.jl")
include("explore.jl")
include("reference.jl")
include("verification.jl")
include("batch.jl")
include("analysis.jl")

end # module

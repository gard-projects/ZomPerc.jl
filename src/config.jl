# Purpose: turns a TOML configuration file into a checked, typed configuration
# (explore, presentation or sweep). Every field is validated here, with an error message
# that names the field, and the seeds of a sweep are derived here.
#
# Configuration files: TOML → validated, typed config (spec §7 Level 1, §10; A3 §2.1,
# §3.2; decisions D2, D3, D8, D16). Nothing past this file sees a raw Dict.

"""
    RunOptions

Settings of a replication that are not model parameters (A4 Table 4): cut-offs
(absent ⇒ `Inf` / `typemax(Int)`; at least one is required), snapshot interval τ
(explore mode; `Inf` in sweeps), cluster sampling interval K in real events
(sweeps, D3; default N²), and the output and checking flags. `snapshot_every_event`
(presentation mode, D65) takes a snapshot after every real event instead of every τ.
"""
struct RunOptions
    cutoff_time::Float64
    cutoff_events::Int
    snapshot_interval::Float64
    cluster_interval::Int
    capture_snapshots::Bool
    record_diagnostics::Bool
    debug_checks::Bool
    snapshot_every_event::Bool
end

"""
    ExploreConfig

A validated single-run configuration: `mode = "explore"` (A2 §2 situation 1, snapshots
every τ) or `mode = "presentation"` (D65, one snapshot per event, small lattice).
`category` is `:explore`, `:setup` (D8) or `:presentation` and selects the output
folder; `frames_per_second` is the playback speed of the animations (D64).
"""
struct ExploreConfig
    params::Params
    seed::Int
    options::RunOptions
    category::Symbol
    frames_per_second::Int
end

# True for a presentation-mode run (one snapshot per event).
is_presentation(cfg::ExploreConfig) = cfg.options.snapshot_every_event

"""
    SweepConfig

A validated batch sweep configuration (`mode = "sweep"`, A2 §2 situation 2): every
combination of `betas` and `alphas` (κ = α·β, D16) is a grid point with `M`
replications. `category` is `:batch` or `:setup` (D8).
"""
struct SweepConfig
    betas::Vector{Float64}
    alphas::Vector{Float64}
    μ::Float64
    ν::Float64
    N::Int
    M::Int
    base_seed::Int
    options::RunOptions
    category::Symbol
end

# Fields each mode must have (REQUIRED) and may have (OPTIONAL); anything else is rejected.
const EXPLORE_REQUIRED = ("mode", "beta", "alpha", "mu", "nu", "N", "seed",
                          "snapshot_interval", "capture_snapshots")
const EXPLORE_OPTIONAL = ("cutoff_time", "cutoff_events", "record_diagnostics",
                          "debug_checks", "category", "frames_per_second")
const PRESENTATION_REQUIRED = ("mode", "beta", "alpha", "mu", "nu", "N", "seed")
const PRESENTATION_OPTIONAL = ("cutoff_time", "cutoff_events", "record_diagnostics",
                               "debug_checks", "frames_per_second")
const DEFAULT_FPS = (explore = 15, presentation = 8)     # D64
const SWEEP_REQUIRED = ("mode", "betas", "alphas", "mu", "nu", "N", "M", "base_seed")
const SWEEP_OPTIONAL = ("cutoff_time", "cutoff_events", "capture_snapshots",
                        "record_diagnostics", "debug_checks", "cluster_interval",
                        "category")

"""
    load_config(path) -> Union{ExploreConfig, SweepConfig}

Read and validate a TOML configuration file. Throws `ConfigError` naming the file and
the offending field if anything is missing, unknown or invalid.
"""
function load_config(path::AbstractString)
    isfile(path) || throw(ConfigError("config file not found: $path"))
    raw = try
        TOML.parsefile(path)
    catch err
        err isa TOML.ParserError || rethrow()
        throw(ConfigError("$path is not valid TOML: $(sprint(showerror, err))"))
    end
    try
        return parse_config(raw)
    catch err
        err isa ConfigError || rethrow()
        throw(ConfigError("$path: $(err.msg)"))
    end
end

"""
    parse_config(d::AbstractDict) -> Union{ExploreConfig, SweepConfig}

Validate a parsed TOML table field by field and build the typed config.
"""
function parse_config(d::AbstractDict)
    haskey(d, "kappa") && throw(ConfigError(
        "give `alpha` instead of `kappa`; κ = α·β is derived (decision D16)"))
    mode = get_string(d, "mode")
    if mode == "explore"
        check_keys(d, EXPLORE_REQUIRED, EXPLORE_OPTIONAL)
        return parse_explore(d)
    elseif mode == "presentation"
        check_keys(d, PRESENTATION_REQUIRED, PRESENTATION_OPTIONAL)
        return parse_presentation(d)
    elseif mode == "sweep"
        check_keys(d, SWEEP_REQUIRED, SWEEP_OPTIONAL)
        return parse_sweep(d)
    else
        throw(ConfigError(
            "mode must be \"explore\", \"presentation\" or \"sweep\", got \"$mode\""))
    end
end

# Builds an ExploreConfig from a validated explore-mode table.
function parse_explore(d)
    params = Params(get_rate(d, "beta"), get_rate(d, "alpha"), get_rate(d, "mu"),
                    get_rate(d, "nu"), get_N(d))
    options = parse_options(d; N = params.N, snapshots = true)
    return ExploreConfig(params, get_int(d, "seed"), options,
                         get_category(d, :explore), get_fps(d, DEFAULT_FPS.explore))
end

# D65: an exploratory run with one snapshot per real event (always captured).
function parse_presentation(d)
    params = Params(get_rate(d, "beta"), get_rate(d, "alpha"), get_rate(d, "mu"),
                    get_rate(d, "nu"), get_N(d))
    o = parse_options(d; N = params.N, snapshots = false)
    options = RunOptions(o.cutoff_time, o.cutoff_events, Inf, typemax(Int), true,
                         o.record_diagnostics, o.debug_checks, true)
    return ExploreConfig(params, get_int(d, "seed"), options, :presentation,
                         get_fps(d, DEFAULT_FPS.presentation))
end

# Playback speed from the config, or the mode's default.
get_fps(d, default) = haskey(d, "frames_per_second") ?
    get_positive_int(d, "frames_per_second") : default

# Builds a SweepConfig and checks every grid point and the seed range before anything runs.
function parse_sweep(d)
    betas = get_grid(d, "betas")
    alphas = get_grid(d, "alphas")
    μ, ν, N = get_rate(d, "mu"), get_rate(d, "nu"), get_N(d)
    M = get_int(d, "M")
    M >= 1 || throw(ConfigError("M must be an integer ≥ 1, got $M"))
    base_seed = get_int(d, "base_seed")
    # The largest seed is base_seed + n_points·M (D2); it must fit in an Int.
    n_seeds = widen(length(betas)) * length(alphas) * M
    widen(base_seed) + n_seeds <= typemax(Int) || throw(ConfigError(
        "base_seed + (number of grid points)·M exceeds the Int range"))
    # Validates the domain of every grid point (e.g. α > 0) before anything runs.
    for β in betas, α in alphas
        Params(β, α, μ, ν, N)
    end
    options = parse_options(d; N, snapshots = false)
    return SweepConfig(betas, alphas, μ, ν, N, M, base_seed, options,
                       get_category(d, :batch))
end

# Reads the run options shared by all modes: cut-offs, snapshots, cluster sampling and flags.
function parse_options(d; N::Int, snapshots::Bool)
    has_time, has_events = haskey(d, "cutoff_time"), haskey(d, "cutoff_events")
    (has_time || has_events) || throw(ConfigError(
        "give at least one cut-off: cutoff_time and/or cutoff_events (A3 §1.4)"))
    cutoff_time = has_time ? get_positive_real(d, "cutoff_time") : Inf
    cutoff_events = has_events ? get_positive_int(d, "cutoff_events") : typemax(Int)
    if snapshots
        τ = get_positive_real(d, "snapshot_interval")
        capture = get_bool(d, "capture_snapshots")
        K = typemax(Int)   # explore mode measures clusters at every snapshot (D3)
    else
        τ = Inf
        capture = get_bool(d, "capture_snapshots", false)
        capture && throw(ConfigError(
            "capture_snapshots must be false in a sweep (A2 §2: batch usage)"))
        K = haskey(d, "cluster_interval") ? get_positive_int(d, "cluster_interval") :
            N * N
    end
    return RunOptions(cutoff_time, cutoff_events, τ, K, capture,
                      get_bool(d, "record_diagnostics", false),
                      get_bool(d, "debug_checks", false), false)
end

# --- field readers: each throws a ConfigError that names the field ---------------

# Rejects a table with a missing required field or an unknown field.
function check_keys(d, required, optional)
    for k in required
        haskey(d, k) || throw(ConfigError("missing required field `$k`"))
    end
    allowed = union(required, optional)
    for k in keys(d)
        k in allowed || throw(ConfigError(
            "unknown field `$k`; allowed fields: $(join(sort(collect(allowed)), ", "))"))
    end
    return nothing
end

# Reads a required string field.
function get_string(d, k)
    haskey(d, k) || throw(ConfigError("missing required field `$k`"))
    v = d[k]
    v isa AbstractString || throw(ConfigError("`$k` must be a string, got $(repr(v))"))
    return String(v)
end

# Bool <: Integer in Julia, so `true` would otherwise pass as the number 1.
is_number(v) = v isa Real && !(v isa Bool)

# Reads a number field (Bool is not accepted).
function get_rate(d, k)
    v = d[k]
    is_number(v) || throw(ConfigError("`$k` must be a number, got $(repr(v))"))
    return Float64(v)
end

# Reads a finite number > 0.
function get_positive_real(d, k)
    v = get_rate(d, k)
    (isfinite(v) && v > 0) ||
        throw(ConfigError("`$k` must be a finite number > 0, got $v"))
    return v
end

# Reads an integer field (Bool is not accepted).
function get_int(d, k)
    v = d[k]
    (v isa Integer && !(v isa Bool)) ||
        throw(ConfigError("`$k` must be an integer, got $(repr(v))"))
    return Int(v)
end

# Reads an integer ≥ 1.
function get_positive_int(d, k)
    v = get_int(d, k)
    v >= 1 || throw(ConfigError("`$k` must be an integer ≥ 1, got $v"))
    return v
end

# Reads the lattice size N (at least 3, so the four neighbours are distinct).
function get_N(d)
    N = get_int(d, "N")
    N >= 3 || throw(ConfigError("`N` must be an integer ≥ 3, got $N (spec §2)"))
    return N
end

# Reads a true/false field; without a default the field is required.
function get_bool(d, k, default = nothing)
    haskey(d, k) || return default === nothing ?
        throw(ConfigError("missing required field `$k`")) : default
    v = d[k]
    v isa Bool || throw(ConfigError("`$k` must be true or false, got $(repr(v))"))
    return v
end

# Reads the optional output category; only "setup" may be given.
function get_category(d, default::Symbol)
    haskey(d, "category") || return default
    c = get_string(d, "category")
    c == "setup" || throw(ConfigError(
        "`category` must be \"setup\" (or omitted), got \"$c\" (decision D8)"))
    return :setup
end

"""
    get_grid(d, key) -> Vector{Float64}

A grid of positive values given as an explicit list (`[0.3, 0.4]`) or, for `alphas`,
as a range table `{ start, stop, step }`. Values must be strictly increasing, so that
the grid index j (D2) follows the order written in the file.
"""
function get_grid(d, k)
    v = d[k]
    values = if v isa AbstractVector
        isempty(v) && throw(ConfigError("`$k` must not be empty"))
        all(is_number, v) ||
            throw(ConfigError("`$k` must be a list of numbers, got $(repr(v))"))
        Float64.(v)
    elseif v isa AbstractDict && k == "alphas"
        expand_range(v, k)
    else
        throw(ConfigError("`$k` must be a list of numbers" *
                          (k == "alphas" ? " or a table { start, stop, step }" : "")))
    end
    all(x -> isfinite(x) && x > 0, values) ||
        throw(ConfigError("all values of `$k` must be finite and > 0"))
    all(>(0), diff(values)) ||
        throw(ConfigError("`$k` must be strictly increasing, got $values"))
    return values
end

# Expands a { start, stop, step } table into the list of α values.
function expand_range(t, k)
    check_keys(t, ("start", "stop", "step"), ())
    start, stop, step = (get_rate(t, f) for f in ("start", "stop", "step"))
    step > 0 || throw(ConfigError("`$k.step` must be > 0, got $step"))
    stop >= start || throw(ConfigError("`$k.stop` must be ≥ `$k.start`"))
    n_steps = (stop - start) / step
    abs(n_steps - round(n_steps)) <= 1e-9 * max(1, n_steps) || throw(ConfigError(
        "`$k`: (stop − start)/step = $n_steps is not a whole number of steps"))
    # Rounding removes binary noise such as 0.30000000000000004.
    return [round(start + i * step; digits = 12) for i in 0:round(Int, n_steps)]
end

# --- grid points and seeds (D2) ----------------------------------------------------

"""
    n_gridpoints(cfg::SweepConfig)

Number of (β, α) grid points, `length(cfg.betas) * length(cfg.alphas)`.
"""
n_gridpoints(cfg::SweepConfig) = length(cfg.betas) * length(cfg.alphas)

"""
    grid_index(cfg::SweepConfig, b, a) -> j

Joint grid index of the b-th β and the a-th α, j = (b−1)·n_α + (a−1), so j runs over
0 … n_β·n_α − 1 in the order the values appear in the config (D2).
"""
function grid_index(cfg::SweepConfig, b::Integer, a::Integer)
    nα = length(cfg.alphas)
    (1 <= b <= length(cfg.betas) && 1 <= a <= nα) ||
        throw(BoundsError(cfg, (b, a)))
    return (b - 1) * nα + (a - 1)
end

"""
    replication_seed(cfg::SweepConfig, b, a, k) -> Int

Seed of replication k (1 … M) at grid point (b, a): s = s0 + j·M + k with the joint
index j from [`grid_index`](@ref) (A3 §1.3, D2). Every seed in a sweep is unique.
"""
function replication_seed(cfg::SweepConfig, b::Integer, a::Integer, k::Integer)
    1 <= k <= cfg.M || throw(BoundsError(1:cfg.M, k))
    return cfg.base_seed + grid_index(cfg, b, a) * cfg.M + k
end

"""
    gridpoint_params(cfg::SweepConfig, b, a) -> Params

Model parameters at grid point (b, a): β = betas[b], α = alphas[a], κ = α·β.
"""
gridpoint_params(cfg::SweepConfig, b::Integer, a::Integer) =
    Params(cfg.betas[b], cfg.alphas[a], cfg.μ, cfg.ν, cfg.N)

"""
    results_category(cfg) -> String

Top-level folder under `results/` for this run: "explore", "presentation", "batch" or
"setup" (A3 §3.1, D5, D8, D65).
"""
results_category(cfg::Union{ExploreConfig, SweepConfig}) = String(cfg.category)

# --- the experiment a config entails (D67) ------------------------------------------

"""
    entailed_replications(cfg) -> DataFrame

The replications a valid config entails (the meaning of the config, D67), one row each:
grid index j, β index b, α index a, replication k, β, α, κ = α·β (D16), µ, ν, N and
seed. A sweep entails every (b, a, k) with seed s0 + j·M + k (D2), sorted by (j, k); an
explore or presentation config entails one replication (j = 0, k = 1). Nothing runs.
"""
function entailed_replications(cfg::SweepConfig)
    rows = [(j = grid_index(cfg, b, a), b = b, a = a, k = k, beta = cfg.betas[b],
             alpha = cfg.alphas[a], kappa = gridpoint_params(cfg, b, a).κ, mu = cfg.μ,
             nu = cfg.ν, N = cfg.N, seed = replication_seed(cfg, b, a, k))
            for b in eachindex(cfg.betas) for a in eachindex(cfg.alphas) for k in 1:cfg.M]
    return DataFrame(rows)
end

# A single run entails exactly one replication.
function entailed_replications(cfg::ExploreConfig)
    p = cfg.params
    return DataFrame([(j = 0, b = 1, a = 1, k = 1, beta = p.β, alpha = p.α, kappa = p.κ,
                       mu = p.μ, nu = p.ν, N = p.N, seed = cfg.seed)])
end

# --- human-readable summary (printed by run.jl) -------------------------------------

# Summary of a single-run config, printed by run.jl before it starts.
function Base.show(io::IO, ::MIME"text/plain", cfg::ExploreConfig)
    p, o = cfg.params, cfg.options
    println(io, is_presentation(cfg) ? "Presentation run" : "Explore run",
            " → results/", results_category(cfg))
    println(io, "  β = $(p.β), α = $(p.α) (κ = $(p.κ)), μ = $(p.μ), ν = $(p.ν), N = $(p.N)")
    println(io, "  seed = $(cfg.seed), snapshots ",
            is_presentation(cfg) ? "after every event" : "every τ = $(o.snapshot_interval)",
            ", animation at $(cfg.frames_per_second) frames/s")
    print_options(io, o)
end

# Summary of a sweep config, printed by run.jl before it starts.
function Base.show(io::IO, ::MIME"text/plain", cfg::SweepConfig)
    o = cfg.options
    n_runs = n_gridpoints(cfg) * cfg.M
    println(io, "Sweep → results/", results_category(cfg))
    println(io, "  β ∈ $(cfg.betas)")
    println(io, "  α: $(length(cfg.alphas)) values from $(first(cfg.alphas)) to ",
            "$(last(cfg.alphas)), κ = α·β")
    println(io, "  μ = $(cfg.μ), ν = $(cfg.ν), N = $(cfg.N), M = $(cfg.M)")
    println(io, "  $(n_gridpoints(cfg)) grid points, $n_runs replications, seeds ",
            "$(cfg.base_seed + 1) … $(cfg.base_seed + n_runs)")
    println(io, "  cluster sampling every K = $(o.cluster_interval) real events")
    print_options(io, o)
end

# Prints the cut-offs and flags shared by both summaries.
function print_options(io, o::RunOptions)
    ct = isfinite(o.cutoff_time) ? string(o.cutoff_time) : "none"
    ce = o.cutoff_events == typemax(Int) ? "none" : string(o.cutoff_events)
    println(io, "  cut-offs: time $ct, events $ce")
    print(io, "  capture_snapshots = $(o.capture_snapshots), record_diagnostics = ",
          "$(o.record_diagnostics), debug_checks = $(o.debug_checks)")
end

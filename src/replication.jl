# Purpose: runs one replication from start to finish: the event loop, the
# spanning/contained/cut-off checks, and the recording of snapshots, cluster sizes and
# frames for plots.
#
# One replication: the event loop (D14), terminal checks (spec §6), cut-offs (D20),
# snapshots and cluster sampling (D3, D18).

"""
    RunOptions(; cutoff_time = Inf, cutoff_events = typemax(Int), snapshot_interval = Inf,
               cluster_interval = typemax(Int), capture_snapshots = false,
               record_diagnostics = false, debug_checks = false,
               snapshot_every_event = false)

Keyword constructor, mainly for tests and scripts; configs are built by `load_config`.
"""
RunOptions(; cutoff_time = Inf, cutoff_events = typemax(Int), snapshot_interval = Inf,
           cluster_interval = typemax(Int), capture_snapshots = false,
           record_diagnostics = false, debug_checks = false,
           snapshot_every_event = false) =
    RunOptions(cutoff_time, cutoff_events, snapshot_interval, cluster_interval,
               capture_snapshots, record_diagnostics, debug_checks, snapshot_every_event)

"""
    Series

Time series of an exploratory run (A3 Table 1, spec §11): one row per snapshot (every τ
of simulated time, plus the final state; in presentation mode the initial state and
the state after every real event, D65) with the counts, the largest cluster and the
number of clusters; all cluster sizes in long format; and, when snapshots are
captured, one frame per snapshot (cell codes 0 = S, 1 = E, 2 = Z, 3 = R).
"""
struct Series
    t::Vector{Float64}
    S::Vector{Int}
    E::Vector{Int}
    Z::Vector{Int}
    R::Vector{Int}
    max_cluster::Vector{Int}
    n_clusters::Vector{Int}
    cluster_t::Vector{Float64}
    cluster_size::Vector{Int}
    frames::Vector{Matrix{UInt8}}
end
# An empty time series, filled during the run.
Series() = Series(Float64[], Int[], Int[], Int[], Int[], Int[], Int[], Float64[], Int[],
                  Matrix{UInt8}[])

"""
    ReplicationResult

Outcome and statistics of one replication (A3 Table 1, A4 §1, spec §11): `outcome` is
`:span`, `:contained` or `:cutoff` (D20); `t_end` the time to termination (or the
time the run stopped); the final counts; the event counters; `max_cluster`, the largest
cluster size over all samples (D3; a lower bound on the true maximum); the number of
skipped out-of-date queue entries; the wall-clock time; and, when requested, the event
trace, the time series and the latent periods; and the cell of the initial zombie.
"""
struct ReplicationResult
    params::Params
    seed::Int
    outcome::Symbol
    t_end::Float64
    S::Int
    E::Int
    Z::Int
    R::Int
    n_bites::Int
    n_kills::Int
    n_moves::Int
    n_conversions::Int
    max_cluster::Int
    n_stale::Int
    wall_seconds::Float64
    trace::Vector{EventRecord}
    series::Series
    latent::Vector{NTuple{2, Float64}}
    origin::NTuple{2, Int}              # cell of the initial zombie (D31: picture centre)
end

# Total number of real events (bites + kills + moves + conversions).
n_events(r::ReplicationResult) = r.n_bites + r.n_kills + r.n_moves + r.n_conversions
n_events(lat::Lattice) = lat.n_bites + lat.n_kills + lat.n_moves + lat.n_conversions

"""
    start_clocks!(model)

Give every agent a fresh clock at its current rate (in id order, so the random draws are
reproducible). Called once at the start of a run.
"""
function start_clocks!(model)
    for id in sort!(collect(allids(model)))
        a = model[id]
        schedule_fresh!(model, a, agent_rate(model, a))
    end
    return nothing
end

"""
    run_replication(params, seed, options; trace = false, series = false) -> ReplicationResult

Simulate one replication from the initial state (one zombie at a cell drawn with
`Xoshiro(seed)`) until it spans (S = 0), is contained (Z = 0 ∧ E = 0) or reaches a
cut-off (D20). Every event is an exact sample of the continuous-time Markov chain (D1).
`trace = true` returns the full event trace; `series = true` the time series of an
exploratory run (with frames if `options.capture_snapshots`). Latent periods are
recorded when `options.record_diagnostics`.
"""
function run_replication(params::Params, seed::Integer, options::RunOptions;
                         trace::Bool = false, series::Bool = false)
    model = new_model(params, seed; debug_checks = options.debug_checks,
                      record_trace = trace,
                      record_latent = options.record_diagnostics)
    return run_model!(model, seed, options; series)
end

"""
    run_model!(model, seed, options; series = false) -> ReplicationResult

The event loop (D14) on an already constructed model, e.g. from `model_from_state` in
tests. Each iteration first reads the next event time from `abmqueue(model)`, takes the
snapshots due before it (exact multiples of τ: the state left by the last event before
that time, A4 §3.1), stops if it lies past `cutoff_time` (D20), and otherwise processes
exactly one queue entry with `step!(model)`. Clusters are sampled at every snapshot
(explore, D3/D18), every `cluster_interval` real events (sweeps, D3), and at the end.
"""
function run_model!(model, seed::Integer, options::RunOptions; series::Bool = false)
    wall_start = time_ns()
    lat = abmproperties(model)
    rec = Recorder(series, series && options.capture_snapshots, options)
    origin = isempty(allids(model)) ? (1, 1) : model[minimum(allids(model))].pos
    start_clocks!(model)
    rec.per_event && record_snapshot!(rec, model, abmtime(model))   # initial state (D65)
    outcome = terminal_outcome(model)
    queue = abmqueue(model)
    while outcome === :running
        isempty(queue) && throw(InvariantViolation(
            "no pending event, but the run is neither spanning nor contained"))
        t_next = last(first(queue))
        take_snapshots!(rec, model, min(t_next, options.cutoff_time))
        if t_next > options.cutoff_time
            step!(model, options.cutoff_time - abmtime(model))  # clock → cutoff_time
            outcome = :cutoff
            break
        end
        events_before = n_events(lat)
        step!(model)                    # exactly one queue entry (maybe out of date)
        n_events(lat) == events_before && continue
        rec.per_event && record_snapshot!(rec, model, abmtime(model))
        if n_events(lat) >= rec.next_cluster_sample
            sample_clusters!(rec, model)
            rec.next_cluster_sample = next_sample_after(n_events(lat), options.cluster_interval)
        end
        outcome = terminal_outcome(model)
        if outcome === :running && n_events(lat) >= options.cutoff_events
            outcome = :cutoff
        end
    end
    final_sample!(rec, model)           # the end state is always sampled (D3)
    check_consistency(model)            # full check at the end of a replication (D4)
    check_rates(model)
    return ReplicationResult(lat.params, seed, outcome, abmtime(model),
                             lat.S, lat.E, lat.Z, lat.R,
                             lat.n_bites, lat.n_kills, lat.n_moves, lat.n_conversions,
                             rec.max_cluster, lat.n_stale,
                             (time_ns() - wall_start) / 1e9,
                             copy(lat.trace), rec.series, copy(lat.latent), origin)
end

# :span, :contained or :running for the current state.
terminal_outcome(model) =
    is_spanning(model) ? :span : is_contained(model) ? :contained : :running

# --- recording (D3, D18) ---------------------------------------------------------------

# Bookkeeping of what to record during a run and when (snapshots, cluster samples).
mutable struct Recorder
    const keep_series::Bool
    const capture::Bool
    const τ::Float64
    const per_event::Bool               # presentation mode: a snapshot after every event
    next_snapshot::Int                  # index k of the next snapshot time k·τ
    next_cluster_sample::Int            # real-event count of the next cluster sample
    max_cluster::Int
    const series::Series
end

# Sets up the recorder from the run options.
function Recorder(keep_series::Bool, capture::Bool, o::RunOptions)
    K = o.cluster_interval
    return Recorder(keep_series, capture, o.snapshot_interval,
                    keep_series && o.snapshot_every_event, 0,
                    K == typemax(Int) ? typemax(Int) : K, 0, Series())
end

# Event count of the next cluster sample (never, if K is "infinite").
next_sample_after(n, K) = K == typemax(Int) ? typemax(Int) : n + K

# Snapshots at k·τ (computed as k·τ, not by repeated addition, so the times are exact
# multiples) for every k·τ ≤ t_limit; the state has not changed since the last event.
function take_snapshots!(rec::Recorder, model, t_limit::Float64)
    isfinite(rec.τ) || return nothing
    while rec.next_snapshot * rec.τ <= t_limit
        record_snapshot!(rec, model, rec.next_snapshot * rec.τ)
        rec.next_snapshot += 1
    end
    return nothing
end

# Records one snapshot: counts, cluster sizes and (if captured) the frame.
function record_snapshot!(rec::Recorder, model, t::Float64)
    sizes = cluster_sizes(model)
    rec.max_cluster = max(rec.max_cluster, isempty(sizes) ? 0 : first(sizes))
    rec.keep_series || return nothing
    l, s = abmproperties(model), rec.series
    push!(s.t, t); push!(s.S, l.S); push!(s.E, l.E); push!(s.Z, l.Z); push!(s.R, l.R)
    push!(s.max_cluster, isempty(sizes) ? 0 : first(sizes))
    push!(s.n_clusters, length(sizes))
    append!(s.cluster_t, fill(t, length(sizes)))
    append!(s.cluster_size, sizes)
    rec.capture && push!(s.frames, frame(model))
    return nothing
end

# Measures the clusters only to update the largest cluster seen.
function sample_clusters!(rec::Recorder, model)
    sizes = cluster_sizes(model)
    rec.max_cluster = max(rec.max_cluster, isempty(sizes) ? 0 : first(sizes))
    return nothing
end

# The end state: a time-series row at t_end (unless a snapshot was just taken at that
# exact time) and in every case a cluster sample.
function final_sample!(rec::Recorder, model)
    t = abmtime(model)
    already_recorded = !isempty(rec.series.t) && last(rec.series.t) == t
    if rec.keep_series && (isfinite(rec.τ) || rec.per_event) && !already_recorded
        record_snapshot!(rec, model, t)
    else
        sample_clusters!(rec, model)
    end
    return nothing
end

"""
    frame(model) -> Matrix{UInt8}

The lattice as cell codes for plotting: 0 = susceptible, 1 = exposed, 2 = zombie,
3 = removed. S and R come from the state matrix, E and Z from the agents.
"""
function frame(model)
    lat = abmproperties(model)
    f = map(c -> c == Susceptible ? 0x00 : c == Removed ? 0x03 : 0xff, lat.state)
    for a in allagents(model)
        f[a.pos...] = a.mode == Exposed ? 0x01 : 0x02
    end
    any(==(0xff), f) && throw(InvariantViolation("occupied cell without agent in frame"))
    return f
end

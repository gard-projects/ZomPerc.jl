# One replication: the event loop (D14), terminal checks (spec §6) and cut-offs (D20).

"""
    RunOptions(; cutoff_time = Inf, cutoff_events = typemax(Int), snapshot_interval = Inf,
               cluster_interval = typemax(Int), capture_snapshots = false,
               record_diagnostics = false, debug_checks = false)

Keyword constructor, mainly for tests and scripts; configs are built by `load_config`.
"""
RunOptions(; cutoff_time = Inf, cutoff_events = typemax(Int), snapshot_interval = Inf,
           cluster_interval = typemax(Int), capture_snapshots = false,
           record_diagnostics = false, debug_checks = false) =
    RunOptions(cutoff_time, cutoff_events, snapshot_interval, cluster_interval,
               capture_snapshots, record_diagnostics, debug_checks)

"""
    ReplicationResult

Outcome and statistics of one replication (A3 Table 1, A4 §1, spec §11): `outcome` is
`:span`, `:contained` or `:cutoff` (D20); `t_end` the time to termination (or the
time the run stopped); the final counts, the event counters, the number of skipped
out-of-date queue entries, the wall-clock time, and the event trace if requested.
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
    n_stale::Int
    wall_seconds::Float64
    trace::Vector{EventRecord}
end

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
    run_replication(params, seed, options; trace = false) -> ReplicationResult

Simulate one replication from the initial state (one zombie at a cell drawn with
`Xoshiro(seed)`) until it spans (S = 0), is contained (Z = 0 ∧ E = 0) or reaches a
cut-off (D20). Every event is an exact sample of the continuous-time Markov chain
(D1). With `trace = true` the full event trace is returned (reproducibility tests).
"""
function run_replication(params::Params, seed::Integer, options::RunOptions;
                         trace::Bool = false)
    model = new_model(params, seed; debug_checks = options.debug_checks,
                      record_trace = trace)
    return run_model!(model, seed, options)
end

"""
    run_model!(model, seed, options) -> ReplicationResult

The event loop (D14) on an already constructed model, e.g. from `model_from_state` in
tests. One queue entry per iteration via `step!(model)`; the next event time is read
from `abmqueue(model)` first, so the time cut-off stops before an event past it (D20).
"""
function run_model!(model, seed::Integer, options::RunOptions)
    wall_start = time_ns()
    lat = abmproperties(model)
    start_clocks!(model)
    outcome = terminal_outcome(model)
    queue = abmqueue(model)
    while outcome === :running
        isempty(queue) && throw(InvariantViolation(
            "no pending event, but the run is neither spanning nor contained"))
        t_next = last(first(queue))
        if t_next > options.cutoff_time
            step!(model, options.cutoff_time - abmtime(model))  # clock → cutoff_time
            outcome = :cutoff
            break
        end
        events_before = n_events(lat)
        step!(model)                    # exactly one queue entry (maybe out of date)
        n_events(lat) == events_before && continue
        outcome = terminal_outcome(model)
        if outcome === :running && n_events(lat) >= options.cutoff_events
            outcome = :cutoff
        end
    end
    check_consistency(model)            # full check at the end of a replication (D4)
    check_rates(model)
    return ReplicationResult(lat.params, seed, outcome, abmtime(model),
                             lat.S, lat.E, lat.Z, lat.R,
                             lat.n_bites, lat.n_kills, lat.n_moves, lat.n_conversions,
                             lat.n_stale, (time_ns() - wall_start) / 1e9,
                             copy(lat.trace))
end

terminal_outcome(model) =
    is_spanning(model) ? :span : is_contained(model) ? :contained : :running

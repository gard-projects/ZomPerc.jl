# Exploratory single run (A2 §2 situation 1, A3 §2.1, spec §11; decisions D3, D18, D22).

"""
    run_explore(cfg::ExploreConfig, config_path; root = results_root(), io = stdout)
        -> (result, run_dir)

Run one replication with snapshots every τ, write its run folder and print the span
outcome and time to termination (A3 §2.1). Always written: `config.toml`,
`Manifest.toml`, `versions.txt`, `summary.toml` (and `latent_periods.csv` with
`record_diagnostics`). With `capture_snapshots = true` (D18) also `timeseries.csv`,
`cluster_sizes.csv`, `lattice.gif`, the three stills and `state_counts` (PNG + PDF).
"""
function run_explore(cfg::ExploreConfig, config_path::AbstractString;
                     root::AbstractString = results_root(), io::IO = stdout)
    r = run_replication(cfg.params, cfg.seed, cfg.options; series = true)
    name = splitext(basename(config_path))[1] * "-seed$(cfg.seed)"   # D33
    dir = new_run_dir(root, results_category(cfg), name)
    write_run_metadata(dir, config_path)
    write_summary(dir, r)
    cfg.options.record_diagnostics && write_latent(dir, r.latent)
    if cfg.options.capture_snapshots
        s = r.series
        label = run_label(r)
        write_series(dir, s)
        write_gif(joinpath(dir, "lattice.gif"), s.frames, s.t, label, r.origin)
        write_stills(dir, s.frames, s.t, label, r.origin)
        plot_state_counts(dir, s, label)
    end
    print_outcome(io, r, dir)
    return r, dir
end

run_label(r::ReplicationResult) =
    "α = $(r.params.α), β = $(r.params.β), µ = $(r.params.μ), ν = $(r.params.ν), " *
    "N = $(r.params.N), seed = $(r.seed)"

function print_outcome(io::IO, r::ReplicationResult, dir)
    text = r.outcome == :span ? "SPANNING (S = 0)" :
           r.outcome == :contained ? "CONTAINED (Z = 0 and E = 0)" : "CUT-OFF (undecided)"
    println(io, "Outcome: ", text)
    println(io, "  time to termination t = ", round(r.t_end; digits = 3),
            ", events = ", n_events(r), " (bites ", r.n_bites, ", kills ", r.n_kills,
            ", moves ", r.n_moves, ", conversions ", r.n_conversions, ")")
    println(io, "  final S, E, Z, R = ", (r.S, r.E, r.Z, r.R),
            ", largest cluster = ", r.max_cluster,
            ", wall time = ", round(r.wall_seconds; digits = 2), " s")
    println(io, "  output: ", dir)
end

# Purpose: runs a single exploratory or presentation run and writes everything
# about it into its run folder: summary, time series, GIF, animation, stills and plots.
#
# Exploratory single run (A2 §2 situation 1, A3 §2.1, spec §11; decisions D3, D18, D22)
# and its presentation-mode variant (D63–D65).

"""
    run_explore(cfg::ExploreConfig, config_path; root = results_root(), io = stdout,
                fps = cfg.frames_per_second) -> (result, run_dir)

Run one replication with snapshots every τ, write its run folder and print the span
outcome and time to termination (A3 §2.1). Always written: `config.toml`,
`Manifest.toml`, `versions.txt`, `summary.toml` (and `latent_periods.csv` with
`record_diagnostics`). With `capture_snapshots = true` (D18) also `timeseries.csv`,
`cluster_sizes.csv`, `lattice.gif`, the three stills and `state_counts` (PNG + PDF),
and the synchronised lattice + counts animation `animation.mp4` / `animation.gif` at
`fps` frames per second (D63, D64; `fps` overrides the config, e.g. from `--fps`).
In presentation mode (D65) every real event is one frame and is named in its title;
the event trace is also written (`events.csv`).
"""
function run_explore(cfg::ExploreConfig, config_path::AbstractString;
                     root::AbstractString = results_root(), io::IO = stdout,
                     fps::Integer = cfg.frames_per_second)
    fps >= 1 || throw(ArgumentError("frames per second must be ≥ 1, got $fps"))
    presentation = is_presentation(cfg)
    r = run_replication(cfg.params, cfg.seed, cfg.options; series = true,
                        trace = presentation)
    # D33; presentation folders also name N, since the N = 5 and 7 sets share names.
    name = splitext(basename(config_path))[1] *
           (presentation ? "-N$(cfg.params.N)" : "") * "-seed$(cfg.seed)"
    dir = new_run_dir(root, results_category(cfg), name)
    write_run_metadata(dir, config_path)
    write_summary(dir, r)
    cfg.options.capture_snapshots &&
        open(f -> println(f, "frames_per_second = ", fps),
             joinpath(dir, "summary.toml"), "a")
    cfg.options.record_diagnostics && write_latent(dir, r.latent)
    if cfg.options.capture_snapshots
        s = r.series
        label = run_label(r)
        write_series(dir, s)
        # Presentation runs keep every frame (one per event, D65).
        max_frames = presentation ? typemax(Int) : 300
        write_gif(joinpath(dir, "lattice.gif"), s.frames, s.t, label, r.origin;
                  framerate = fps, max_frames)
        write_animation(joinpath.(dir, ("animation.mp4", "animation.gif")), s, label,
                        r.origin; framerate = fps, max_frames,
                        events = presentation ? r.trace : nothing)
        presentation && write_events(dir, r.trace)
        write_stills(dir, s.frames, s.t, label, r.origin)
        plot_state_counts(dir, s, label)
    end
    print_outcome(io, r, dir)
    return r, dir
end

# Full parameter label used in the titles of GIFs, animations and stills.
run_label(r::ReplicationResult) =
    "α = $(r.params.α), β = $(r.params.β), µ = $(r.params.μ), ν = $(r.params.ν), " *
    "N = $(r.params.N), seed = $(r.seed)"

# Prints the outcome, time to termination and event counts of the run.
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

# Writes events.csv: one row per real event (presentation mode).
function write_events(dir, trace::Vector{EventRecord})
    df = DataFrame(event = 1:length(trace), t = [e.t for e in trace],
                   kind = [EVENT_NAMES[e.kind] for e in trace],
                   agent = [e.agent for e in trace],
                   x_row = [e.x[1] for e in trace], x_col = [e.x[2] for e in trace],
                   y_row = [e.y[1] for e in trace], y_col = [e.y[2] for e in trace])
    CSV.write(joinpath(dir, "events.csv"), df)
    return nothing
end

# Purpose: runs a sweep: many replications over a grid of β and α, in parallel
# on all threads, one CSV row per finished replication. A sweep can be interrupted and
# resumed, stops on the first error, and ends with a per-grid-point summary and analysis.
#
# Batch sweeps (A2 §2 situation 2, A3 §3.2; decisions D2, D3, D6, D19, D20, D33,
# D40–D42).

# Column order of replications.csv.
const REPLICATION_COLUMNS = [:j, :b, :a, :k, :seed, :beta, :alpha, :kappa, :mu, :nu, :N,
                             :outcome, :t_end, :n_bites, :n_kills, :n_moves,
                             :n_conversions, :max_cluster, :wall_seconds]

"""
    run_one(cfg, b, a, k) -> ReplicationResult

One replication of a sweep: grid point (b, a), replication k, seed from D2. If it fails,
the error is wrapped with the seed and the model's last events, for `errors.log` (D6).
"""
function run_one(cfg::SweepConfig, b, a, k)
    seed = replication_seed(cfg, b, a, k)
    model = new_model(gridpoint_params(cfg, b, a), seed;
                      debug_checks = cfg.options.debug_checks)
    try
        return run_model!(model, seed, cfg.options)
    catch err
        throw(ReplicationFailure(err, seed, recent_events(model)))
    end
end

# An error in one replication, with its seed and last events for errors.log.
struct ReplicationFailure <: Exception
    err::Exception
    seed::Int
    recent::Vector{EventRecord}
end

# Text of one CSV value.
csv_value(x::AbstractFloat) = string(x)              # shortest exact representation
csv_value(x) = string(x)

# One line of replications.csv for a finished replication.
function csv_row(cfg::SweepConfig, b, a, k, r::ReplicationResult)
    p = r.params
    vals = (grid_index(cfg, b, a), b, a, k, r.seed, p.β, p.α, p.κ, p.μ, p.ν, p.N,
            r.outcome, r.t_end, r.n_bites, r.n_kills, r.n_moves, r.n_conversions,
            r.max_cluster, r.wall_seconds)
    return join(map(csv_value, vals), ",")
end

"""
    completed_pairs!(path) -> Set{Tuple{Int,Int}}

The (j, k) pairs already in `replications.csv` (D40). A half-written last line (no
newline at the end, e.g. after a crash) is cut off the file before resuming.
"""
function completed_pairs!(path)
    done = Set{Tuple{Int, Int}}()
    isfile(path) || return done
    bytes = read(path)
    last_nl = findlast(==(UInt8('\n')), bytes)
    if last_nl === nothing
        rm(path)                                     # not even a complete header
        return done
    elseif last_nl < length(bytes)
        open(io -> write(io, bytes[1:last_nl]), path, "w")
    end
    for line in Iterators.drop(eachline(path), 1)
        fields = split(line, ',')
        push!(done, (parse(Int, fields[1]), parse(Int, fields[4])))
    end
    return done
end

"""
    sweep_tasks(cfg, done) -> Vector{Tuple{Int,Int,Int}}

The (b, a, k) still to run, in round-robin order (D41): k = 1 for every grid point, then
k = 2, …, skipping the (j, k) pairs in `done`.
"""
function sweep_tasks(cfg::SweepConfig, done)
    nβ, nα = length(cfg.betas), length(cfg.alphas)
    return [(b, a, k) for k in 1:cfg.M for b in 1:nβ for a in 1:nα
            if (grid_index(cfg, b, a), k) ∉ done]
end

"""
    run_sweep(cfg, config_path; root = results_root(), io = stdout, resume_dir = nothing,
              runner = run_one) -> run_dir

Run all replications of a sweep on all threads (D41: round-robin order k-major),
appending one CSV row per finished replication (A3 §3.2). With `resume_dir` the
replications already in that folder's `replications.csv` are skipped (D40). An
`InvariantViolation` (or any error) in a replication stops the sweep and writes
`errors.log` (D6). Ctrl-C stops cleanly after the running replications. At the end the
per-grid-point summary is written (D42).
"""
function run_sweep(cfg::SweepConfig, config_path::AbstractString;
                   root::AbstractString = results_root(), io::IO = stdout,
                   resume_dir::Union{Nothing, AbstractString} = nothing,
                   runner = run_one)
    Base.exit_on_sigint(false)          # Ctrl-C → InterruptException, handled below
    if resume_dir === nothing
        dir = new_run_dir(root, results_category(cfg), splitext(basename(config_path))[1])
        write_run_metadata(dir, config_path)
    else
        dir = resume_dir
    end
    csv = joinpath(dir, "replications.csv")
    done = completed_pairs!(csv)
    isfile(csv) || write(csv, join(String.(REPLICATION_COLUMNS), ",") * "\n")
    tasks = sweep_tasks(cfg, done)
    total = n_gridpoints(cfg) * cfg.M
    println(io, "Sweep folder: ", dir)
    println(io, "  ", length(done), " of ", total, " replications already done; ",
            length(tasks), " to run on ", Threads.nthreads(), " threads")

    file = open(csv, "a")
    file_lock = ReentrantLock()
    next = Threads.Atomic{Int}(1)
    finished = Threads.Atomic{Int}(0)
    stop = Threads.Atomic{Bool}(false)
    failure = Ref{Any}(nothing)
    # Each thread takes the next task until none are left or the sweep is stopped.
    worker() = while !stop[]
        i = Threads.atomic_add!(next, 1)
        i > length(tasks) && break
        b, a, k = tasks[i]
        try
            r = runner(cfg, b, a, k)
            line = csv_row(cfg, b, a, k, r)
            lock(file_lock) do
                println(file, line)
                flush(file)
            end
            Threads.atomic_add!(finished, 1)
        catch err
            lock(file_lock) do
                failure[] === nothing && (failure[] = (b, a, k, err))
            end
            stop[] = true
        end
    end
    workers = [Threads.@spawn(worker()) for _ in 1:Threads.nthreads()]
    t0, last_report = time(), time()
    interrupted = false
    try
        while !all(istaskdone, workers)
            sleep(0.2)
            if time() - last_report >= 30
                last_report = time()
                report_progress(io, finished[] + length(done), total, finished[], time() - t0)
            end
        end
    catch err
        err isa InterruptException || rethrow()
        interrupted = true
        stop[] = true
        println(io, "\nInterrupted: finishing the running replications …")
        foreach(wait, workers)
    end
    close(file)

    if failure[] !== nothing
        write_error_log(dir, cfg, failure[]...)
        println(io, "Sweep STOPPED by an error (D6); see ", joinpath(dir, "errors.log"))
        return dir
    end
    if interrupted
        println(io, "Resume with: julia --project=. --threads ", Threads.nthreads(),
                " run.jl --resume ", dir)
        return dir
    end
    report_progress(io, total, total, finished[], time() - t0)
    summary = sweep_summary(CSV.read(csv, DataFrame))
    CSV.write(joinpath(dir, "summary.csv"), summary)
    println(io, "Summary per grid point: ", joinpath(dir, "summary.csv"))
    analyse_sweep(dir; io)              # D8: the analysis runs at the end of every sweep
    return dir
end

# Prints progress, speed and the estimated time left.
function report_progress(io, done, total, new, seconds)
    rate = new / max(seconds, 1e-9)
    eta = rate > 0 ? (total - done) / rate : Inf
    println(io, "  ", done, " / ", total, " replications (",
            round(100 * done / total; digits = 1), " %), ",
            round(rate; digits = 1), " per s, about ",
            isfinite(eta) ? string(round(eta / 60; digits = 1), " min") : "?", " left")
end

# Writes errors.log for a stopped sweep: where it failed, the seed and the last events.
function write_error_log(dir, cfg, b, a, k, err)
    open(joinpath(dir, "errors.log"), "w") do io
        println(io, "Sweep stopped at ", now(), " (decision D6)")
        println(io, "grid point j = ", grid_index(cfg, b, a), " (b = ", b, ", a = ", a,
                "), replication k = ", k)
        println(io, "β = ", cfg.betas[b], ", α = ", cfg.alphas[a])
        if err isa ReplicationFailure
            println(io, "seed = ", err.seed)
            println(io, "error: ", sprint(showerror, err.err))
            println(io, "\nLast ", length(err.recent), " events (t, kind, agent, x, y):")
            for e in err.recent
                println(io, "  ", e.t, "  ", e.kind, "  ", e.agent, "  ", e.x, " → ", e.y)
            end
        else
            println(io, "seed = ", replication_seed(cfg, b, a, k))
            println(io, "error: ", sprint(showerror, err))
        end
        println(io, "\nReplay: run_replication(gridpoint_params(cfg, $b, $a), seed, options; trace = true)")
    end
end

"""
    sweep_summary(df) -> DataFrame

Per grid point (D42): n, n terminated, n spanning, p̂ = spanning/terminated with
SE = √(p̂(1−p̂)/n_terminated), n cut off, mean time to termination and mean max cluster
size of terminated runs, mean outbreak size (bites), mean outbreak size of contained
runs, and the fraction of terminated runs contained within 5 confrontations.
"""
function sweep_summary(df::DataFrame)
    g = groupby(df, [:j, :beta, :alpha])
    out = combine(g) do d
        term = d[d.outcome .!= "cutoff", :]
        n_t = nrow(term)
        n_s = count(==("span"), term.outcome)
        p = n_t > 0 ? n_s / n_t : NaN
        cont = term[term.outcome .== "contained", :]
        mean_or_nan(x) = isempty(x) ? NaN : sum(x) / length(x)
        (n = nrow(d), n_terminated = n_t, n_span = n_s, p_hat = p,
         se = n_t > 0 ? sqrt(p * (1 - p) / n_t) : NaN,
         n_cutoff = nrow(d) - n_t,
         mean_t_end = mean_or_nan(term.t_end),
         mean_max_cluster = mean_or_nan(term.max_cluster),
         mean_outbreak_size = mean_or_nan(term.n_bites),
         mean_outbreak_size_contained = mean_or_nan(cont.n_bites),
         frac_contained_within_5 = n_t > 0 ?
             count((cont.n_bites .+ cont.n_kills) .<= 5) / n_t : NaN)
    end
    return sort!(out, :j)
end

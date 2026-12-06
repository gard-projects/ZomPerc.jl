# Purpose: measures how the run time grows with the lattice size N, to choose
# the largest N whose sweeps still fit the time budget.
#
# N mini-experiment (spec §14, decision D48):
#
#   julia --project=. --threads 8 scripts/mini_N.jl
#
# At the most expensive sweep setting (D47: µ = ν = 1, β = 0.04, so µ/β = 25) and α = 0.5,
# runs 50 replications per lattice size N = 25, 50, 100, 250, 500, 750, 1000, 1500, … and
# records wall time per replication, events, model memory and cut-offs. Stops before an N
# whose measurement is predicted (∝ N³) to take longer than 10 minutes.
# Output: results/setup/<date>-mini_N/.
using ZomPerc, CSV, DataFrames, Printf, Statistics, CairoMakie

# Lattice sizes tried, smallest first.
const NS = [25, 50, 100, 250, 500, 750, 1000, 1500, 2000, 3000, 4000, 5000]
# Replications per lattice size.
const REPS = 50
# Stop before a size predicted to take longer than this.
const STOP_SECONDS = 600
# Replications per β of the planned production sweeps (D50): wide 21 α × 400, fine 11 α × 1000.
const SWEEPS = ["wide" => 21 * 400, "fine" => 11 * 1000]
# Parameters of the most expensive sweep setting at lattice size N.
params_at(N) = Params(0.04, 0.5, 1.0, 1.0, N)

# Measures each N in turn, then writes the table and the two figures.
function main()
    dir = new_run_dir(results_root(), "setup", "mini_N")
    rows = DataFrame()
    println("N mini-experiment: µ/β = 25, α = 0.5, $REPS replications per N, ",
            Threads.nthreads(), " threads")
    for N in NS
        t0 = time()
        rs = Vector{ReplicationResult}(undef, REPS)
        Threads.@threads for k in 1:REPS
            rs[k] = run_replication(params_at(N), 31_000_000 + 1000N + k,
                                    RunOptions(cutoff_events = 10^10))
        end
        elapsed = time() - t0
        span = filter(r -> r.outcome == :span, rs)
        w = [r.wall_seconds for r in rs]
        ws = isempty(span) ? [NaN] : [r.wall_seconds for r in span]
        mem = Base.summarysize(new_model(params_at(N), 1)) / 2^20
        push!(rows, (N = N, reps = REPS, n_span = length(span),
                     n_cutoff = count(r -> r.outcome == :cutoff, rs),
                     mean_wall = mean(w), max_wall = maximum(w), mean_wall_span = mean(ws),
                     mean_events_span = isempty(span) ? NaN : mean(n_events.(span)),
                     mean_t_end_span = isempty(span) ? NaN : mean(r.t_end for r in span),
                     model_MiB = mem, measuring_seconds = elapsed))
        @printf("N = %5d: mean %.3f s/rep (spanning %.3f s, max %.3f s), %.3g events per spanning run, model %.1f MiB, %d cut-offs  [%.0f s]\n",
                N, mean(w), mean(ws), maximum(w), rows.mean_events_span[end], mem,
                rows.n_cutoff[end], elapsed)
        CSV.write(joinpath(dir, "mini_N.csv"), rows)
        # A spanning run's cost grows roughly like N³ (N² zombies moving for a time that
        # grows like N), so the next size is predicted before it is started.
        i = findfirst(==(N), NS)
        if i == length(NS)
            break
        end
        predicted = elapsed * (NS[i+1] / N)^3
        if elapsed > STOP_SECONDS || predicted > STOP_SECONDS
            @printf("Stopping before N = %d: predicted %.0f s > %d s (D48)\n",
                    NS[i+1], predicted, STOP_SECONDS)
            break
        end
    end
    fig = Figure(size = (640, 420), fontsize = 14)
    ax = Axis(fig[1, 1]; xscale = log10, yscale = log10, xlabel = "lattice size N",
              ylabel = "wall time per replication (s)",
              title = "µ/β = 25, α = 0.5, one core per replication")
    scatterlines!(ax, rows.N, rows.mean_wall; label = "mean over all runs")
    scatterlines!(ax, rows.N, rows.mean_wall_span; label = "mean over spanning runs")
    axislegend(ax; position = :lt)
    save(joinpath(dir, "mini_N.png"), fig)
    save(joinpath(dir, "mini_N.pdf"), fig)
    N_max = plot_sweep_feasibility(joinpath(dir, "feasibility"), rows.N, rows.mean_wall;
                                   sweeps = SWEEPS)
    @printf("Largest N whose sweeps fit 24 h on 8 cores: ≈ %.0f (D54)\n", N_max)
    cp(joinpath(pkgdir(ZomPerc), "Manifest.toml"), joinpath(dir, "Manifest.toml"))
    println("Written ", dir)
end

main()

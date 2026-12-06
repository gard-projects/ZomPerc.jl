# Purpose: redraw the run-time feasibility figure from an existing
# mini_N result folder, without re-running the measurement.
#
# Re-draw the feasibility plot (D54) from an existing mini-experiment folder, without
# re-running it:
#
#   julia --project=. scripts/plot_feasibility.jl results/setup/<date>-mini_N
using ZomPerc, CSV, DataFrames, Printf

dir = ARGS[1]
rows = CSV.read(joinpath(dir, "mini_N.csv"), DataFrame)
N_max = plot_sweep_feasibility(joinpath(dir, "feasibility"), rows.N, rows.mean_wall;
                               sweeps = ["wide" => 21 * 400, "fine" => 11 * 1000],
                               chosen = 250)
@printf("Largest feasible N ≈ %.0f; written %s\n", N_max, joinpath(dir, "feasibility.png"))

# Purpose: shows how the largest cluster of infected cells collapses
# near α ≈ 0.4, from the existing sweep results (figure for the report).
#
# Collapse of the largest cluster (S4, decision D70):
#
#   julia --project=. scripts/cluster_collapse.jl
#
# Reads replications.csv of the production sweeps (fine N = 50, 100, 250 and wide
# N = 100, 250), keeps the spanning runs, and per (N, α) writes the median and quartiles of
# the largest cluster as a share of N², next to the final share of agent cells
# 1 − R/N² (R = kills). Figure: largest-cluster share vs α per N, with the final agent
# share 1 − α and the site-percolation line α = 1 − p_c (p_c = 0.592746, square lattice).
# Output: results/analysis/<date>-cluster_collapse/ (cluster_collapse.csv, PNG + PDF).
using ZomPerc, CSV, DataFrames, Statistics, CairoMakie, Printf

# Sweep folders used per lattice size N.
const SWEEPS = Dict(50 => ["20261121-fine_N50"],
                    100 => ["20261121-fine_N100", "20261121-wide_N100"],
                    250 => ["20261121-fine_N250", "20261121-wide_N250"])
# Site-percolation threshold of the square lattice.
const P_C = 0.592746                       # site percolation, square lattice (Newman–Ziff)
# Line colour per lattice size.
const N_COLOURS = Dict(50 => colorant"#6BAED6", 100 => colorant"#3182BD",
                       250 => colorant"#08519C")    # one hue, light → dark with N

# The spanning runs of all sweeps at lattice size N.
function load_spanning(N)
    df = reduce(vcat, [CSV.read(joinpath(results_root(), "batch", s, "replications.csv"),
                                DataFrame; select = [:alpha, :outcome, :n_kills, :max_cluster])
                       for s in SWEEPS[N]])
    return df[df.outcome .== "span", :]
end

table = DataFrame()
for N in sort(collect(keys(SWEEPS)))
    g = combine(groupby(load_spanning(N), :alpha),
                nrow => :n_span,
                :max_cluster => (x -> median(x) / N^2) => :cluster_median,
                :max_cluster => (x -> quantile(x, 0.25) / N^2) => :cluster_q25,
                :max_cluster => (x -> quantile(x, 0.75) / N^2) => :cluster_q75,
                :n_kills => (x -> 1 - mean(x) / N^2) => :agent_share)
    g.N .= N
    append!(table, sort!(g, :alpha))
end
select!(table, :N, :alpha, :n_span, :agent_share, :cluster_median, :cluster_q25, :cluster_q75)

out = new_run_dir(results_root(), "analysis", "cluster_collapse")
CSV.write(joinpath(out, "cluster_collapse.csv"), table)

# Same size and font as early_extinction (D75), so the two sit side by side in the report.
fig = Figure(size = (600, 540), fontsize = 16)
ax = Axis(fig[1, 1]; xlabel = "inverse virulence α = κ/β",
          ylabel = "share of the lattice (spanning runs)",
          title = "Largest cluster of exposed and zombie cells",
          limits = ((0, 1.05), (-0.02, 1.02)))
lines!(ax, [0, 1], [1, 0]; color = :grey45, linestyle = :dash, linewidth = 2,
       label = "final share of agent cells, 1 − α")
vlines!(ax, [1 - P_C]; color = :grey25, linestyle = :dot, linewidth = 2,
        label = @sprintf("site percolation, α = 1 − p_c ≈ %.3f", 1 - P_C))
for N in sort(collect(keys(SWEEPS)))
    t = table[table.N .== N, :]
    band!(ax, t.alpha, t.cluster_q25, t.cluster_q75; color = (N_COLOURS[N], 0.25))
    scatterlines!(ax, t.alpha, t.cluster_median; color = N_COLOURS[N], linewidth = 2,
                  markersize = 8, label = "largest cluster, N = $N (median, IQR band)")
end
axislegend(ax; position = :rt, framevisible = false, labelsize = 13)
for ext in ("png", "pdf")
    save(joinpath(out, "cluster_collapse.$ext"), fig)
end

for N in sort(collect(keys(SWEEPS))), α in (0.35, 0.4, 0.42, 0.44, 0.46, 0.5)
    r = table[(table.N .== N) .& (table.alpha .≈ α), :]
    nrow(r) == 1 || continue
    @printf("N = %3d  α = %.2f  agent share = %.3f  largest cluster median = %.3f\n",
            N, α, r.agent_share[1], r.cluster_median[1])
end
println("Written ", out)

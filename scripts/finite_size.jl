# Purpose: checks whether the estimated α_c depends on the lattice size N,
# by comparing sweeps that differ only in N.
#
# Finite-size check (decisions D51, D56):
#
#   julia --project=. scripts/finite_size.jl [sweep folder ...]
#
# Collects α_c per β from sweep folders that differ only in N (default: the three fine
# production sweeps), writes finite_size.csv and the figure alpha_c_vs_N (PNG + PDF), and
# prints the weighted trend of α_c in log10(N). Run analyse.jl on the folders first.
# Output: results/analysis/<date>-finite_size/.
using ZomPerc, CSV, Printf

# Sweep folders compared when none are given.
const DEFAULT = ["20261121-fine_N50", "20261121-fine_N100", "20261121-fine_N250"]
dirs = isempty(ARGS) ? joinpath.(results_root(), "batch", DEFAULT) : ARGS
for d in dirs
    isfile(joinpath(d, "analysis", "estimates.csv")) ||
        (println(stderr, "error: no analysis/estimates.csv in ", d); exit(1))
end
table, trend = finite_size_table(dirs)
out = new_run_dir(results_root(), "analysis", "finite_size")
CSV.write(joinpath(out, "finite_size.csv"), table)
CSV.write(joinpath(out, "trend.csv"), [trend])
plot_finite_size(joinpath(out, "alpha_c_vs_N"), table)
for r in eachrow(table)
    @printf("N = %4d, µ/β = %5.2f: α_c = %.4f ± %.4f (z vs 0.5: %+.2f)\n",
            r.N, r.mu_over_beta, r.alpha_c, r.se, r.z_vs_half)
end
@printf("Trend: dα_c/dlog10(N) = %+.4f ± %.4f (z = %+.2f); pooled α_c = %.4f ± %.4f\n",
        trend.slope_per_decade, trend.se_slope, trend.z_slope, trend.pooled_alpha_c,
        trend.pooled_se)
println("Written ", out)

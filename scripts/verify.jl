# Purpose: runs all statistical correctness checks with a fixed pass rule and
# writes the evidence table for the report.
#
# Statistical verification (Phase 5; spec §9.2; decisions D13, D35, D36, D38).
#
#   julia --project=. --threads 8 scripts/verify.jl
#
# Runs every statistical check with the pass rule of D38 (|z| < 2 pass; 2 ≤ |z| < 3
# re-run once with 4× samples and new seeds; |z| ≥ 3 fail) and writes the evidence table
# to results/setup/<yyyymmdd>-verify/checks.csv (one row per result, re-runs included).
using ZomPerc, CSV, DataFrames, Printf

# The checks, each with its sample size and its own seed range.
const CHECKS = [
    # name => run(scale, seed_offset) returning a CheckResult or a vector of them
    "confrontation α = 0.3" => (s, o) -> check_confrontation(0.3, 200s; seed0 = 1_000_000 + o),
    "confrontation α = 1.0" => (s, o) -> check_confrontation(1.0, 2000s; seed0 = 2_000_000 + o),
    "latent period, contained runs (A4)" => (s, o) -> check_latent(1.0, 4000s; seed0 = 3_000_000 + o),
    "latent rate, all runs with censoring" => (s, o) -> check_latent(1.0, 1000s; seed0 = 4_000_000 + o, method = :censored),
    "rate scaling ×2" => (s, o) -> collect(check_rate_scaling(2.0, 2000s; seed0 = 5_000_000 + o)),
    "rate scaling ×4" => (s, o) -> collect(check_rate_scaling(4.0, 2000s; seed0 = 6_000_000 + o)),
    "MSD µ = 1, t = 20" => (s, o) -> check_msd(1.0, 20.0, 20_000s; seed0 = 7_000_000 + o),
    "MSD µ = 5, t = 10" => (s, o) -> check_msd(5.0, 10.0, 20_000s; seed0 = 7_500_000 + o),
    "reference α = 0.3, µ = 1" => (s, o) -> check_against_reference(Params(1.0, 0.3, 1.0, 1.0, 8), 4000s; seed0 = 8_000_000 + o),
    "reference α = 0.6, µ = 5" => (s, o) -> check_against_reference(Params(1.0, 0.6, 5.0, 1.0, 8), 4000s; seed0 = 8_500_000 + o),
    "reference α = 1.0, µ = 1" => (s, o) -> check_against_reference(Params(1.0, 1.0, 1.0, 2.0, 8), 4000s; seed0 = 9_000_000 + o),
]

# Runs every check, prints the verdicts and writes checks.csv.
function main()
    t0 = time()
    rows = DataFrame(check = String[], attempt = String[], result = String[],
                     expected = Float64[], observed = Float64[], se = Float64[],
                     z = Float64[], n = Int[], verdict = String[])
    for (name, run) in CHECKS
        t = time()
        out = apply_pass_rule(run)
        for (attempt, list) in (("first", out.results), ("re-run (4×)", out.rerun)), c in list
            push!(rows, (name, attempt, c.name, c.expected, c.observed, c.se, zvalue(c),
                         c.n, out.verdict))
        end
        zs = join((@sprintf("%.2f", zvalue(c)) for c in out.results), ", ")
        rz = isempty(out.rerun) ? "" : "  re-run z: " *
             join((@sprintf("%.2f", zvalue(c)) for c in out.rerun), ", ")
        @printf("%-40s %-26s z: %s%s  (%.0f s)\n", name, out.verdict, zs, rz, time() - t)
    end
    dir = new_run_dir(results_root(), "setup", "verify")
    CSV.write(joinpath(dir, "checks.csv"), rows)
    cp(joinpath(pkgdir(ZomPerc), "Manifest.toml"), joinpath(dir, "Manifest.toml"))
    @printf("Written %s  (%.0f s, %d threads)\n", joinpath(dir, "checks.csv"), time() - t0,
            Threads.nthreads())
end

main()

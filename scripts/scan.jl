# Purpose: a quick scan over α at the demo parameters. It finds roughly where
# α_c lies and picks the seeds of the scenario configs with rules fixed in advance.
#
# Fast α scan at the demo parameters (decision D27).
#
#   julia --project=. --threads 8 scripts/scan.jl [--mu 1] [--M 400] [--N 50]
#                                               [--write-configs configs/scenarios]
#   julia --project=. --threads 8 scripts/scan.jl --presentation --N 5   (D66)
#
# 1. Runs M replications at α = 0.05, 0.10, …, 0.95, 1.0, 1.2 (N = 50 by default,
#    β = 1, ν = 1).
# 2. Estimates α_c (p̂ = 0.5) by linear interpolation; rounds it to 2 decimals and runs M
#    more replications there (evidence for the critical scenario, D7).
# 3. Picks the scenario seeds with the rules fixed in advance (D15, D24, D28): the first
#    seed in scan order whose run matches the scenario, and writes the scenario configs
#    with the rule, the number of skipped seeds and the probabilities in their header.
# With --presentation the configs are presentation-mode configs (D65) written to
# configs/presentation/N<N>/, without the α = 1 illustration.
# Output: results/setup/<yyyymmdd>-scan-M<M>/ (or scan-N<N>-M<M> when N ≠ 50) (runs.csv, summary.csv, scenarios.csv,
# span_probability.png/.pdf, scan_settings.toml, Manifest.toml, versions.txt).
using ZomPerc, ArgParse, CSV, DataFrames, Dates, Printf, TOML
using Base.Threads: @threads, nthreads

# Fixed demo parameters.
const β, ν, τ = 1.0, 1.0, 0.5                  # demo parameters (D25); N from --N
# α values of the scan.
const ALPHAS = [round.(0.05:0.05:0.95; digits = 2); 1.0; 1.2]
# Run options of the scan: a generous event cut-off only.
const OPTIONS = RunOptions(cutoff_events = 10^8)
# Extra seeds tried if no scan run matches a scenario.
const EXTRA_SEEDS = 5000                       # extra seeds tried if no scan run matches

# Command-line options of the scan.
function parse_cli()
    s = ArgParseSettings(description = "α scan at the demo parameters (D27)")
    @add_arg_table! s begin
        "--mu";  arg_type = Float64; default = 1.0; help = "movement rate µ (D30)"
        "--M";   arg_type = Int; default = 400; help = "replications per α (D32)"
        "--N";   arg_type = Int; default = 50; help = "lattice size (D25; 5 or 7 for D66)"
        "--presentation"; action = :store_true
            help = "write presentation-mode configs (D65, D66) to configs/presentation/N<N>"
        "--write-configs"; default = nothing
            help = "folder for the generated scenario configs (default configs/scenarios)"
    end
    return parse_args(s)
end

# Seeds follow the D2 pattern for a single β: seed = j·M + k (j = α index from 0).
seed_of(j, k, M) = j * M + k

# Runs M replications at one α in parallel.
function run_batch(N, μ, α, j, M)
    rs = Vector{ReplicationResult}(undef, M)
    @threads for k in 1:M
        rs[k] = run_replication(Params(β, α, μ, ν, N), seed_of(j, k, M), OPTIONS)
    end
    return rs
end

# Proportion and its standard error.
p_and_se(n_yes, n) = (p = n_yes / n; (p, sqrt(p * (1 - p) / n)))

# First crossing of p̂ = 0.5 from above, by linear interpolation between grid points.
function crossing(αs, p)
    for i in 1:length(αs)-1
        if p[i] >= 0.5 && p[i+1] < 0.5
            return αs[i] + (p[i] - 0.5) / (p[i] - p[i+1]) * (αs[i+1] - αs[i])
        end
    end
    error("p̂ never crosses 0.5 on the scan grid")
end

"""
First seed (in scan order, then continuing with fresh seeds) whose run satisfies `ok`;
returns (seed, skipped, n_tried_scan, n_ok_scan).
"""
function first_matching(rs, ok, N, μ, α, j_extra)
    idx = findfirst(ok, rs)
    n_ok = count(ok, rs)
    idx !== nothing && return (rs[idx].seed, idx - 1, length(rs), n_ok)
    for k in 1:EXTRA_SEEDS
        seed = seed_of(j_extra, k, EXTRA_SEEDS)
        r = run_replication(Params(β, α, μ, ν, N), seed, OPTIONS)
        ok(r) && return (seed, length(rs) + k - 1, length(rs), n_ok)
    end
    error("no seed matching the scenario among $(length(rs) + EXTRA_SEEDS) tried at α = $α")
end

# Writes one scenario config, with the selection rule in its header comment.
function write_scenario(dir, name, N, α, μ, seed, header; presentation = false)
    open(joinpath(dir, "$name.toml"), "w") do io
        for line in header
            println(io, "# ", line)
        end
        presentation && return println(io, """
        mode = "presentation"
        beta = $β
        alpha = $α
        mu = $μ
        nu = $ν
        N = $N
        seed = $seed
        cutoff_events = 100_000_000""")
        println(io, """
        mode = "explore"
        beta = $β
        alpha = $α
        mu = $μ
        nu = $ν
        N = $N
        seed = $seed
        snapshot_interval = $τ
        cutoff_events = 100_000_000
        capture_snapshots = true
        record_diagnostics = false""")
    end
end

# Scan, estimate α_c, run at the critical α, pick the seeds and write the configs.
function main()
    args = parse_cli()
    μ, M, N, presentation = args["mu"], args["M"], args["N"], args["presentation"]
    config_dir = something(args["write-configs"], presentation ?
        joinpath(pkgdir(ZomPerc), "configs", "presentation", "N$N") :
        joinpath(pkgdir(ZomPerc), "configs", "scenarios"))
    branching_min_bites = ceil(Int, 0.05 * N^2)                          # D29: 5 % of N²
    println("Scan: N = $N, β = $β, µ = $μ, ν = $ν, M = $M per α, $(nthreads()) threads")
    t0 = time()
    results = Dict{Float64, Vector{ReplicationResult}}()
    rows = DataFrame()
    summary = DataFrame(alpha = Float64[], n = Int[], n_span = Int[], p_hat = Float64[],
                        se = Float64[], one_minus_alpha = Float64[])
    for (a, α) in enumerate(ALPHAS)
        rs = run_batch(N, μ, α, a - 1, M)
        results[α] = rs
        append!(rows, [result_row(r; alpha_index = a - 1, k = k) for (k, r) in enumerate(rs)])
        p, se = p_and_se(count(r -> r.outcome == :span, rs), M)
        push!(summary, (α, M, count(r -> r.outcome == :span, rs), p, se, max(0, 1 - α)))
        @printf("  α = %.2f  p̂ = %.2f ± %.2f   (1 − α = %.2f)\n", α, p, se, max(0, 1 - α))
    end
    α_c = crossing(summary.alpha, summary.p_hat)
    α_crit = round(α_c; digits = 2)
    j_crit = length(ALPHAS)
    crit = run_batch(N, μ, α_crit, j_crit, M)
    append!(rows, [result_row(r; alpha_index = j_crit, k = k) for (k, r) in enumerate(crit)])
    p_crit, se_crit = p_and_se(count(r -> r.outcome == :span, crit), M)
    @printf("α_c ≈ %.3f (interpolated); at α = %.2f: p̂ = %.2f ± %.2f over %d runs\n",
            α_c, α_crit, p_crit, se_crit, M)

    dir = new_run_dir(results_root(), "setup", N == 50 ? "scan-M$M" : "scan-N$N-M$M")
    CSV.write(joinpath(dir, "runs.csv"), rows)
    CSV.write(joinpath(dir, "summary.csv"), summary)
    plot_span_probability(joinpath(dir, "span_probability"), summary.alpha,
                          summary.p_hat, summary.se; α_c,
                          title = "Scan: N = $N, β = $β, µ = $μ, ν = $ν, M = $M per α")
    open(io -> TOML.print(io, Dict("N" => N, "beta" => β, "mu" => μ, "nu" => ν,
                                   "M" => M, "alphas" => ALPHAS, "alpha_c" => α_c,
                                   "alpha_crit" => α_crit, "p_crit" => p_crit,
                                   "se_crit" => se_crit, "date" => string(now()))),
         joinpath(dir, "scan_settings.toml"), "w")
    cp(joinpath(pkgdir(ZomPerc), "Manifest.toml"), joinpath(dir, "Manifest.toml"))

    # Scenario seeds (D15, D24, D28).
    spans(r) = r.outcome == :span
    contained_with_conversion(r) = r.outcome == :contained && r.n_conversions >= 1
    contained(r) = r.outcome == :contained
    long_contained(r) = r.outcome == :contained && r.n_bites >= branching_min_bites
    picks = [
        ("spanning", 0.2, spans, "spans (A2 §3.2)", length(ALPHAS) + 1),
        ("contained", 0.8, contained_with_conversion,
         "is contained with ≥ 1 conversion (A2 §3.1)", length(ALPHAS) + 2),
        ("critical_span", α_crit, spans, "spans, at α ≈ α_c (A2 §3.3)", length(ALPHAS) + 3),
        ("critical_contained", α_crit, contained,
         "is contained, at α ≈ α_c (A2 §3.3)", length(ALPHAS) + 4),
        ("critical_branching", 1.0, long_contained,
         "is contained after a large outbreak (≥ $branching_min_bites bites = 5 % of N²), " *
         "α = 1 (D28, D29; an illustration, not a scenario)", length(ALPHAS) + 5)]
    presentation && pop!(picks)          # D66: the four A2 scenarios only
    scen = DataFrame(scenario = String[], alpha = Float64[], seed = Int[],
                     seeds_skipped = Int[], p_span = Float64[], se_span = Float64[],
                     p_rule = Float64[], rule = String[])
    mkpath(config_dir)
    for (name, α, ok, rule, j_extra) in picks
        rs = α == α_crit ? crit : results[α]
        seed, skipped, n_scan, n_ok = first_matching(rs, ok, N, μ, α, j_extra)
        p_span, se_span = p_and_se(count(spans, rs), length(rs))
        p_rule = n_ok / n_scan
        push!(scen, (name, α, seed, skipped, p_span, se_span, p_rule, rule))
        header = [
            "Scenario '$name' — generated by scripts/scan.jl on $(Dates.format(now(), "yyyy-mm-dd HH:MM"))",
            "(scan folder $(basename(dir))).",
            "Seed rule (D15, fixed in advance): first seed in scan order whose run $rule.",
            "Seeds skipped before this one: $skipped.",
            @sprintf("At α = %.2f the scan gave p̂(span) = %.2f ± %.2f (%d runs); ", α, p_span, se_span, n_scan) *
            @sprintf("share of runs matching this rule = %.2f.", p_rule),
            @sprintf("Estimated α_c ≈ %.3f (p̂ = 0.5 crossing), so this α is %s α_c.", α_c,
                     α < α_crit ? "below" : α > α_crit ? "above" : "at")]
        write_scenario(config_dir, name, N, α, μ, seed, header; presentation)
        @printf("  %-19s α = %.2f  seed = %-6d skipped %4d  p̂(span) = %.2f ± %.2f  P(rule) = %.2f\n",
                name, α, seed, skipped, p_span, se_span, p_rule)
    end
    CSV.write(joinpath(dir, "scenarios.csv"), scen)
    println("Scenario configs written to $config_dir")
    println("Scan output: $dir  ($(round(time() - t0; digits = 1)) s)")
end

main()

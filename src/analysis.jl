# Analysis of a sweep (spec §12; decisions D20, D21, D26, D44–D46).

"""
    logistic_estimate(α, y) -> NamedTuple

Primary estimate (A3 §1.3, D44): logistic regression logit p = b0 + b1·α on all terminated
replications (y = 1 for spanning), α_c = −b0/b1 with its SE from the delta method,
95 % CI = ±1.96 SE, and the sharpness k = −b1 with its SE.
"""
function logistic_estimate(α::AbstractVector, y::AbstractVector)
    m = glm(hcat(ones(length(α)), α), y, Binomial(), LogitLink())
    b0, b1 = coef(m)
    V = vcov(m)
    αc = -b0 / b1
    g = [-1 / b1, b0 / b1^2]                       # ∂α_c/∂(b0, b1)
    se = sqrt(g' * V * g)
    return (alpha_c = αc, se = se, ci_lo = αc - 1.96se, ci_hi = αc + 1.96se,
            k = -b1, se_k = sqrt(V[2, 2]), b0 = b0, b1 = b1)
end

"""
    linear_estimate(α, y) -> NamedTuple

Cross-check (D45): least-squares line p = c0 + c1·α, α_c = (0.5 − c0)/c1 with its SE
from the delta method, and z-values of the slope against −1 and of the intercept
against 1, i.e. against the early-extinction prediction p = 1 − α (D21, D36).
"""
function linear_estimate(α::AbstractVector, y::AbstractVector)
    m = lm(hcat(ones(length(α)), α), y)
    c0, c1 = coef(m)
    V = vcov(m)
    αc = (0.5 - c0) / c1
    g = [-1 / c1, -(0.5 - c0) / c1^2]
    se_c0, se_c1 = sqrt(V[1, 1]), sqrt(V[2, 2])
    return (alpha_c = αc, se = sqrt(g' * V * g), intercept = c0, se_intercept = se_c0,
            slope = c1, se_slope = se_c1,
            z_slope = (c1 + 1) / se_c1, z_intercept = (c0 - 1) / se_c0)
end

# First crossing of 0.5 from above between neighbouring grid points; NaN if none.
function first_crossing(αs, p)
    for i in 1:length(αs)-1
        if p[i] >= 0.5 && p[i+1] < 0.5
            return αs[i] + (p[i] - 0.5) / (p[i] - p[i+1]) * (αs[i+1] - αs[i])
        end
    end
    return NaN
end

"""
    interpolation_estimate(α, y; B = 1000, seed = 2026) -> NamedTuple

A3's original method (D45): linear interpolation of p̂(α) between the two grid points
that bracket 0.5 (first crossing), with a percentile bootstrap CI from resampling the
replications within each grid point (fixed seed). Also returns how many times p̂ crosses
0.5 on the grid, which shows when the method is ill-defined.
"""
function interpolation_estimate(α::AbstractVector, y::AbstractVector; B = 1000, seed = 2026)
    αs = sort(unique(α))
    groups = [y[α .== a] for a in αs]
    p = [sum(g) / length(g) for g in groups]
    est = first_crossing(αs, p)
    crossings = count(i -> (p[i] - 0.5) * (p[i+1] - 0.5) < 0, 1:length(αs)-1)
    rng = Xoshiro(seed)
    boots = Float64[]
    for _ in 1:B
        pb = [sum(g[rand(rng, 1:length(g), length(g))]) / length(g) for g in groups]
        c = first_crossing(αs, pb)
        isnan(c) || push!(boots, c)
    end
    lo, hi = isempty(boots) ? (NaN, NaN) : (quantile(boots, 0.025), quantile(boots, 0.975))
    return (alpha_c = est, boot_lo = lo, boot_hi = hi, n_crossings = crossings,
            boot_share_defined = length(boots) / B)
end

"""
    estimate_alpha_c(df) -> DataFrame

One row per β with all three estimates (D44, D45), µ/β, ν/β and the numbers of terminated
and cut-off runs. Cut-off runs are excluded from every fit (D20).
"""
function estimate_alpha_c(df::DataFrame)
    rows = []
    for β in sort(unique(df.beta))
        d = df[df.beta .== β, :]
        term = d[d.outcome .!= "cutoff", :]
        α = Float64.(term.alpha)
        y = Float64.(term.outcome .== "span")
        lg = logistic_estimate(α, y)
        ln = linear_estimate(α, y)
        ip = interpolation_estimate(α, y)
        push!(rows, (beta = β, mu_over_beta = first(d.mu) / β, nu_over_beta = first(d.nu) / β,
                     n_terminated = nrow(term), n_cutoff = nrow(d) - nrow(term),
                     alpha_c = lg.alpha_c, se = lg.se, ci_lo = lg.ci_lo, ci_hi = lg.ci_hi,
                     k = lg.k, se_k = lg.se_k,
                     alpha_c_linear = ln.alpha_c, se_linear = ln.se,
                     slope = ln.slope, se_slope = ln.se_slope, z_slope_vs_minus1 = ln.z_slope,
                     intercept = ln.intercept, se_intercept = ln.se_intercept,
                     z_intercept_vs_1 = ln.z_intercept,
                     alpha_c_interp = ip.alpha_c, interp_boot_lo = ip.boot_lo,
                     interp_boot_hi = ip.boot_hi, interp_crossings = ip.n_crossings,
                     interp_boot_defined = ip.boot_share_defined))
    end
    return DataFrame(rows)
end

"""
    correlation_table(df) -> DataFrame

Pearson correlations of per-replication outcomes (time to termination, max cluster
size, outbreak size, spanning indicator) with α and β over all terminated replications
(spec §12, D46 figure 4).
"""
function correlation_table(df::DataFrame)
    term = df[df.outcome .!= "cutoff", :]
    vars = (t_end = Float64.(term.t_end), max_cluster = Float64.(term.max_cluster),
            outbreak_size = Float64.(term.n_bites),
            span = Float64.(term.outcome .== "span"))
    rows = [(variable = String(name), r_alpha = cor(v, term.alpha),
             r_beta = length(unique(term.beta)) > 1 ? cor(v, term.beta) : NaN)
            for (name, v) in pairs(vars)]
    return DataFrame(rows)
end

"""
    estimator_behaviour(df) -> DataFrame

Criterion 5 (A2 §5.2, spec §9.2 item 6): for each β, α_c is re-estimated from the first
M/4, M/2 and all M replications of every grid point (k ≤ fraction·M). The width of the
95 % CI should shrink roughly like 1/√M, and the number of local "wrong-way" steps of
p̂(α) (p̂ rising between neighbouring α, against the expected trend) should fall.
"""
function estimator_behaviour(df::DataFrame)
    M = maximum(df.k)
    rows = []
    for β in sort(unique(df.beta)), f in (0.25, 0.5, 1.0)
        m = max(1, round(Int, f * M))
        d = df[(df.beta .== β) .& (df.k .<= m) .& (df.outcome .!= "cutoff"), :]
        α = Float64.(d.alpha)
        y = Float64.(d.outcome .== "span")
        lg = logistic_estimate(α, y)
        αs = sort(unique(α))
        p = [sum(y[α .== a]) / count(==(a), α) for a in αs]
        push!(rows, (beta = β, M_used = m, alpha_c = lg.alpha_c, se = lg.se,
                     ci_width = lg.ci_hi - lg.ci_lo,
                     wrong_way_steps = count(i -> p[i+1] > p[i], 1:length(p)-1),
                     n_steps = length(p) - 1))
    end
    return DataFrame(rows)
end

"""
    analyse_sweep(dir; io = stdout) -> DataFrame

Analysis of a finished sweep folder (D8, D44–D46): reads `replications.csv` and
`summary.csv`, writes `analysis/estimates.csv`, `analysis/correlations.csv`,
`analysis/estimator_behaviour.csv` (Criterion 5) and the five figures (PDF + PNG) into `dir/analysis/`, and prints the estimates. Used automatically at
the end of a sweep and by `scripts/analyse.jl`.
"""
function analyse_sweep(dir::AbstractString; io::IO = stdout)
    df = CSV.read(joinpath(dir, "replications.csv"), DataFrame)
    summary = isfile(joinpath(dir, "summary.csv")) ?
              CSV.read(joinpath(dir, "summary.csv"), DataFrame) : sweep_summary(df)
    out = mkpath(joinpath(dir, "analysis"))
    if length(unique(df.alpha)) < 2
        println(io, "Analysis skipped: α_c needs at least two α values.")
        return DataFrame()
    end
    est = estimate_alpha_c(df)
    CSV.write(joinpath(out, "estimates.csv"), est)
    CSV.write(joinpath(out, "correlations.csv"), correlation_table(df))
    maximum(df.k) >= 4 &&
        CSV.write(joinpath(out, "estimator_behaviour.csv"), estimator_behaviour(df))
    plot_analysis(out, df, summary, est)
    println(io, "α_c per β (logistic fit, D44; cross-checks D45):")
    for r in eachrow(est)
        println(io, "  β = ", r.beta, " (µ/β = ", round(r.mu_over_beta; sigdigits = 3), "): α_c = ",
                round(r.alpha_c; digits = 4), " ± ", round(r.se; digits = 4),
                ", k = ", round(r.k; digits = 2),
                " | line: ", round(r.alpha_c_linear; digits = 4),
                ", slope ", round(r.slope; digits = 3), " (z vs −1: ",
                round(r.z_slope_vs_minus1; digits = 2), ")",
                " | interpolation: ", round(r.alpha_c_interp; digits = 4),
                " (", r.interp_crossings, " crossing", r.interp_crossings == 1 ? "" : "s", ")")
    end
    println(io, "Analysis written to ", out)
    return est
end

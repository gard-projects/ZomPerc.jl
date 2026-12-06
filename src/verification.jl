# Purpose: statistical checks that the simulation is correct. Each check
# compares a measured quantity with an exact prediction (e.g. bite fraction, latent period,
# random-walk spread) and reports a z-value; scripts/verify.jl runs them all.
#
# Statistical checks (spec §9.2, A4 §3.3, A5 §2.2; decisions D13, D35, D36, D38).
# Each check compares a measured quantity with an exact prediction and returns its
# z-value, z = (observed − expected)/SE. The pass rule (D38) is applied by
# `apply_pass_rule`.

"""
    CheckResult(name, expected, observed, se, n)

One statistical check: what was expected, what was observed, its standard error, the
sample size, and z = (observed − expected)/SE.
"""
struct CheckResult
    name::String
    expected::Float64
    observed::Float64
    se::Float64
    n::Int
end
# z = (observed − expected)/SE of a check.
zvalue(c::CheckResult) = c.se > 0 ? (c.observed - c.expected) / c.se :
                         (c.observed == c.expected ? 0.0 : Inf)

# Mean and standard error of the mean.
mean_se(x) = (m = sum(x) / length(x);
              (m, sqrt(sum(abs2, x .- m) / (length(x) - 1) / length(x))))

# Run `n` replications with seeds seed0 + 1 … seed0 + n, in parallel.
function replications(p::Params, n::Int, seed0::Int, options::RunOptions)
    rs = Vector{ReplicationResult}(undef, n)
    Threads.@threads for k in 1:n
        rs[k] = run_replication(p, seed0 + k, options)
    end
    return rs
end

# Run options of the checks: a generous event cut-off only.
const VERIFY_OPTIONS = RunOptions(cutoff_events = 10^8)

"""
    check_confrontation(α, n; seed0)

Confrontation outcome (spec §9.2 item 1, A4 §3.3): among all bite and kill events, the
fraction of bites is β/(β+κ) = 1/(1+α). Each confrontation is resolved independently
with exactly these probabilities, so the pooled count is binomial.
"""
function check_confrontation(α, n; seed0, N = 20, μ = 1.0)
    rs = replications(Params(1.0, α, μ, 1.0, N), n, seed0, VERIFY_OPTIONS)
    b, k = sum(r -> r.n_bites, rs), sum(r -> r.n_kills, rs)
    p = 1 / (1 + α)
    return CheckResult("confrontation outcome P(bite) at α = $α", p, b / (b + k),
                       sqrt(p * (1 - p) / (b + k)), b + k)
end

"""
    check_latent(ν, n; seed0, method = :contained)

Latent period (spec §9.2 item 2, A4 §3.3): Exp(ν). `:contained` (as A4 specifies) uses
the conversions of runs that ended contained, where every exposed agent has converted:
mean latent period vs 1/ν. `:censored` uses all runs: in spanning runs the exposed
agents left at the end are right-censored, and the maximum-likelihood estimate of the
rate, ν̂ = (#conversions)/(total time spent exposed), is compared with ν. The second
method also avoids any bias from selecting runs by their outcome.
"""
function check_latent(ν, n; seed0, method::Symbol = :contained, α = 0.6, N = 20)
    p = Params(1.0, α, 1.0, ν, N)
    opts = RunOptions(cutoff_events = 10^8, record_diagnostics = true)
    if method == :contained
        rs = replications(p, n, seed0, opts)
        lat = [b - a for r in rs if r.outcome == :contained for (a, b) in r.latent]
        m, se = mean_se(lat)
        return CheckResult("latent period mean (contained runs) at ν = $ν", 1 / ν, m, se,
                           length(lat))
    else
        conversions = Threads.Atomic{Int}(0)
        exposure = zeros(n)
        Threads.@threads for k in 1:n
            model = new_model(p, seed0 + k; record_latent = true)
            r = run_model!(model, seed0 + k, opts)
            Threads.atomic_add!(conversions, length(r.latent))
            censored = sum((r.t_end - a.t_created for a in allagents(model)
                            if a.mode == Exposed); init = 0.0)
            exposure[k] = sum(b - a for (a, b) in r.latent; init = 0.0) + censored
        end
        c, T = conversions[], sum(exposure)
        return CheckResult("latent rate ν̂ (all runs, censoring) at ν = $ν", ν, c / T,
                           sqrt(c) / T, c)
    end
end

"""
    check_rate_scaling(c, n; seed0) -> (p_check, time_check)

Rate scaling with different seeds (spec §9.2 item 3, D13b): multiplying β, κ, µ, ν by c
leaves p̂ unchanged and divides the mean time to termination by c. Two-sample
comparisons of p̂ and of c·mean(t_end) between independent seed sets.
"""
function check_rate_scaling(c, n; seed0, α = 0.5, N = 20)
    base = replications(Params(1.0, α, 1.0, 1.0, N), n, seed0, VERIFY_OPTIONS)
    scaled = replications(Params(c, α, c, c, N), n, seed0 + n, VERIFY_OPTIONS)
    p1 = count(r -> r.outcome == :span, base) / n
    pc = count(r -> r.outcome == :span, scaled) / n
    pooled = (p1 + pc) / 2
    p_check = CheckResult("rate scaling ×$c: p̂ unchanged (difference)", 0.0, pc - p1,
                          sqrt(2 * pooled * (1 - pooled) / n), 2n)
    m1, s1 = mean_se([r.t_end for r in base])
    mc, sc = mean_se([r.t_end for r in scaled])
    t_check = CheckResult("rate scaling ×$c: c·mean(t_end) − mean(t_end)", 0.0,
                          c * mc - m1, sqrt((c * sc)^2 + s1^2), 2n)
    return p_check, t_check
end

"""
    msd_displacements(μ, T, n; seed0, N = 51) -> Vector{Float64}

Squared displacement |x(T) − x(0)|² of a single zombie on an otherwise vacant lattice
(all other cells R, a test-only state) after time T, for n independent walks. Moves are
unwrapped (a step across the periodic boundary counts as one cell), so the result is
the free random walk of A5 §1.2. No terminal check is used (S = 0 from the start).
"""
function msd_displacements(μ, T, n; seed0, N = 51)
    c = N ÷ 2 + 1
    state = fill(Removed, N, N)
    state[c, c] = Occupied
    d2 = zeros(n)
    Threads.@threads for k in 1:n
        model = model_from_state(Params(1.0, 0.5, μ, 1.0, N), state, [((c, c), Zombie)];
                                 seed = seed0 + k, record_trace = true)
        start_clocks!(model)
        queue = abmqueue(model)
        while !isempty(queue) && last(first(queue)) <= T
            step!(model)
        end
        di = dj = 0
        for e in abmproperties(model).trace
            δi, δj = e.y[1] - e.x[1], e.y[2] - e.x[2]
            di += abs(δi) > 1 ? -sign(δi) : δi          # a wrap step is ±1, not ∓(N−1)
            dj += abs(δj) > 1 ? -sign(δj) : δj
        end
        d2[k] = di^2 + dj^2
    end
    return d2
end

"""
    check_msd(μ, T, n; seed0)

Mean squared displacement (spec §9.2 item 4, A5 §2.2): a zombie hopping at rate µ by
one cell has MSD(t) = µ·t (diffusion coefficient D = µ/4 in two dimensions).
"""
function check_msd(μ, T, n; seed0)
    m, se = mean_se(msd_displacements(μ, T, n; seed0))
    return CheckResult("mean squared displacement at µ = $μ, t = $T", μ * T, m, se, n)
end

"""
    check_against_reference(p, n; seed0) -> Vector{CheckResult}

Cross-check with the independent Gillespie simulator (D35): two-sample comparisons of
P(span), mean time to termination, mean bites and mean kills between the engine and
`reference_replication`, with independent seed sets.
"""
function check_against_reference(p::Params, n; seed0)
    eng = replications(p, n, seed0, VERIFY_OPTIONS)
    ref = Vector{Any}(undef, n)
    Threads.@threads for k in 1:n
        ref[k] = reference_replication(p, seed0 + n + k)
    end
    label = "engine vs reference (α = $(p.α), µ = $(p.μ), N = $(p.N))"
    pe = count(r -> r.outcome == :span, eng) / n
    pr = count(r -> r.outcome == :span, ref) / n
    pooled = (pe + pr) / 2
    out = [CheckResult("$label: P(span) difference", 0.0, pe - pr,
                       sqrt(2 * pooled * (1 - pooled) / n), 2n)]
    for (field, name) in ((:t_end, "mean t_end"), (:n_bites, "mean bites"),
                          (:n_kills, "mean kills"))
        me, se_e = mean_se([Float64(getfield(r, field)) for r in eng])
        mr, se_r = mean_se([Float64(getproperty(r, field)) for r in ref])
        push!(out, CheckResult("$label: $name difference", 0.0, me - mr,
                               sqrt(se_e^2 + se_r^2), 2n))
    end
    return out
end

"""
    apply_pass_rule(run) -> NamedTuple

Decision D38, fixed in advance: `run(scale, seed_offset)` performs a check (or a group
of checks returned as a vector). If any |z| < 2: pass. If the largest |z| is in [2, 3),
the check is re-run once with 4× the samples and new seeds, and the re-run decides.
If |z| ≥ 3: fail. All results, including the first one of a re-run, are returned.
"""
function apply_pass_rule(run)
    first_try = vcat(run(1, 0))
    zmax = maximum(abs ∘ zvalue, first_try)
    zmax < 2 && return (verdict = "pass", results = first_try, rerun = CheckResult[])
    zmax >= 3 && return (verdict = "FAIL", results = first_try, rerun = CheckResult[])
    second = vcat(run(4, 10_000_000))
    z2 = maximum(abs ∘ zvalue, second)
    return (verdict = z2 < 2 ? "pass after re-run" : z2 < 3 ? "inconclusive after re-run" : "FAIL",
            results = first_try, rerun = second)
end

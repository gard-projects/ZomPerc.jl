@testset "analysis (Phase 7; D44–D46)" begin
    # Plan acceptance: on synthetic data from a known logistic curve the fit recovers
    # α_c and k within their standard errors (here: within 3 SE, fixed seed).
    rng = Xoshiro(7)
    α_true, k_true = 0.45, 8.0
    αs = repeat(0.30:0.02:0.60; inner = 400)
    y = Float64.(rand(rng, length(αs)) .< 1 ./ (1 .+ exp.(k_true .* (αs .- α_true))))
    lg = logistic_estimate(collect(αs), y)
    @test abs(lg.alpha_c - α_true) < 3lg.se
    @test abs(lg.k - k_true) < 3lg.se_k
    @test lg.ci_lo < lg.alpha_c < lg.ci_hi
    # Straight line on data from p = 1 − α: slope −1 and intercept 1 recovered.
    αl = repeat(0.30:0.05:0.70; inner = 2000)
    yl = Float64.(rand(rng, length(αl)) .< 1 .- αl)
    ln = linear_estimate(collect(αl), yl)
    @test abs(ln.z_slope) < 3 && abs(ln.z_intercept) < 3
    @test abs(ln.alpha_c - 0.5) < 3ln.se
    # Interpolation: exact on a clean curve, NaN without a crossing.
    clean = [0.8, 0.6, 0.4, 0.2]
    @test ZomPerc.first_crossing([0.2, 0.4, 0.6, 0.8], clean) ≈ 0.5
    @test isnan(ZomPerc.first_crossing([0.2, 0.4], [0.9, 0.7]))
    ip = interpolation_estimate(collect(αl), yl; B = 200)
    @test ip.n_crossings >= 1 && ip.boot_lo <= ip.alpha_c <= ip.boot_hi

    # End to end: a sweep runs its analysis automatically (D8) and analyse.jl's
    # function regenerates the same estimates.
    mktempdir() do root
        path = joinpath(root, "ana.toml")
        write(path, """
        mode = "sweep"
        betas = [1.0, 4.0]
        alphas = { start = 0.3, stop = 0.7, step = 0.1 }
        mu = 1.0
        nu = 1.0
        N = 10
        M = 40
        base_seed = 900
        cutoff_events = 1_000_000
        """)
        dir = withenv(() -> run_sweep(load_config(path), path; io = devnull),
                      "ZOMPERC_RESULTS" => root)
        out = joinpath(dir, "analysis")
        for f in ("estimates.csv", "correlations.csv", "estimator_behaviour.csv",
                  "p_hat_beta1p0.png", "p_hat_beta4p0.pdf", "alpha_c_vs_mu_over_beta.pdf",
                  "slope_k_vs_mu_over_beta.png", "correlates_vs_alpha.pdf",
                  "early_extinction.png")
            @test isfile(joinpath(out, f))
        end
        est = CSV.read(joinpath(out, "estimates.csv"), DataFrame)
        @test nrow(est) == 2 && est.mu_over_beta == [1.0, 0.25]
        @test all(est.ci_lo .< est.alpha_c .< est.ci_hi)
        again = analyse_sweep(dir; io = devnull)
        @test again.alpha_c ≈ est.alpha_c && again.k ≈ est.k
        eb = CSV.read(joinpath(out, "estimator_behaviour.csv"), DataFrame)
        @test nrow(eb) == 6 && all(eb.M_used .∈ Ref([10, 20, 40]))
    end
end

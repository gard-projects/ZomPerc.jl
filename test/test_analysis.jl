# Purpose: tests of the α_c estimators on synthetic data with a known answer,
# and of the analysis output files.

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
    # D55: points at α ≥ 1 (p = 0) are left out of the line in estimate_alpha_c.
    αw = vcat(αl, fill(1.0, 2000), fill(1.2, 2000))
    yw = vcat(yl, zeros(4000))
    dfw = DataFrame(beta = 1.0, mu = 1.0, nu = 1.0, alpha = αw,
                    outcome = ifelse.(yw .== 1, "span", "contained"))
    ew = ZomPerc.estimate_alpha_c(dfw)
    @test abs(ew.z_slope_vs_minus1[1]) < 3 && abs(ew.z_intercept_vs_1[1]) < 3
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

    # Finite-size table (D56): rows from several folders, and a flat trend in N.
    mktempdir() do root
        dirs = String[]
        for (N, a) in ((50, 0.501), (100, 0.499), (250, 0.500))
            d = mkpath(joinpath(root, "N$N", "analysis"))
            write(joinpath(root, "N$N", "config.toml"), "N = $N\n")
            CSV.write(joinpath(d, "estimates.csv"),
                      DataFrame(beta = [1.0, 4.0], mu_over_beta = [1.0, 0.25],
                                alpha_c = [a, 1 - a], se = [0.005, 0.005]))
            push!(dirs, joinpath(root, "N$N"))
        end
        table, trend = finite_size_table(dirs)
        @test nrow(table) == 6 && sort(unique(table.N)) == [50, 100, 250]
        @test table.z_vs_half[1] ≈ (table.alpha_c[1] - 0.5) / 0.005
        @test abs(trend.slope_per_decade) < 1e-12 && abs(trend.pooled_alpha_c - 0.5) < 1e-12
        plot_finite_size(joinpath(root, "fs"), table)
        @test isfile(joinpath(root, "fs.pdf")) && isfile(joinpath(root, "fs.png"))
    end
end

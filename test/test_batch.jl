# Purpose: tests of batch sweeps: output, thread-independence, resume after an
# interruption and stopping on an error.

@testset "batch mode (Phase 6; D2, D6, D40–D42)" begin
    mktempdir() do root
        path = joinpath(root, "tiny.toml")
        write(path, """
        mode = "sweep"
        betas = [1.0, 4.0]
        alphas = [0.3, 0.5, 0.7]
        mu = 1.0
        nu = 1.0
        N = 10
        M = 8
        base_seed = 500
        cutoff_events = 1_000_000
        """)
        cfg = load_config(path)
        withenv("ZOMPERC_RESULTS" => root) do
            # Complete sweep.
            dir = run_sweep(cfg, path; io = devnull)
            @test basename(dir) == Dates.format(today(), "yyyymmdd") * "-tiny"   # D33
            df = CSV.read(joinpath(dir, "replications.csv"), DataFrame)
            @test nrow(df) == 6 * 8
            @test allunique(zip(df.j, df.k))
            @test sort(df.seed) == collect(501:548)                    # D2: s0 + j·M + k
            # Every row equals a single replication with the same seed (thread-independent).
            for row in eachrow(df)[1:6]
                r = run_replication(gridpoint_params(cfg, row.b, row.a), row.seed, cfg.options)
                @test (String(r.outcome), r.t_end, r.n_bites) == (row.outcome, row.t_end, row.n_bites)
            end
            s = CSV.read(joinpath(dir, "summary.csv"), DataFrame)
            @test nrow(s) == 6 && all(s.n .== 8) && all(s.n_cutoff .== 0)
            @test s.p_hat ≈ [count(==("span"), df.outcome[df.j .== j]) / 8 for j in 0:5]
            @test all(0 .<= s.frac_contained_within_5 .<= 1)

            # Resume after a crash: keep the header + 13 rows + half a line (D40).
            dir2 = run_sweep(cfg, path; io = devnull)                  # second folder: -2
            @test endswith(dir2, "-tiny-2")
            csv2 = joinpath(dir2, "replications.csv")
            lines = readlines(csv2)
            write(csv2, join(lines[1:14], "\n") * "\n" * lines[15][1:10])  # no newline at end
            rm(joinpath(dir2, "summary.csv"))
            run_sweep(cfg, joinpath(dir2, "config.toml"); io = devnull, resume_dir = dir2)
            df2 = CSV.read(csv2, DataFrame)
            @test nrow(df2) == 48 && allunique(zip(df2.j, df2.k))
            # The results of a sweep in a fixed order, for comparison.
            key(d) = sort(collect(zip(d.j, d.k, d.outcome, d.t_end, d.n_bites)))
            @test key(df2) == key(df)                                   # same results

            # Round-robin order (D41): k = 1 at every grid point first, then k = 2, …
            order = ZomPerc.sweep_tasks(cfg, Set{Tuple{Int,Int}}())
            @test [t[3] for t in order] == repeat(1:8; inner = 6)
            @test sort([grid_index(cfg, b, a) for (b, a, _) in order[1:6]]) == 0:5
            @test length(ZomPerc.sweep_tasks(cfg, Set([(0, 1), (5, 8)]))) == 46

            # An error in one replication stops the sweep and writes errors.log (D6).
            failing(cfg, b, a, k) = (b, a, k) == (2, 2, 3) ?
                throw(ReplicationFailure(InvariantViolation("injected"), 4242,
                                         EventRecord[])) : run_one(cfg, b, a, k)
            dir3 = run_sweep(cfg, path; io = devnull, runner = failing)
            log = read(joinpath(dir3, "errors.log"), String)
            @test occursin("injected", log) && occursin("seed = 4242", log)
            @test occursin("j = 4", log) && occursin("k = 3", log)
            @test !isfile(joinpath(dir3, "summary.csv"))
            @test nrow(CSV.read(joinpath(dir3, "replications.csv"), DataFrame)) < 48
        end
    end
end

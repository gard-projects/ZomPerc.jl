# Purpose: tests of presentation mode (one frame per event), the
# animations, --fps and --dry-run.

# A valid presentation config used as the base of the tests.
const PRESENTATION_BASE = Dict{String, Any}(
    "mode" => "presentation", "beta" => 1.0, "alpha" => 0.3, "mu" => 1.0, "nu" => 1.0,
    "N" => 5, "seed" => 1, "cutoff_events" => 100_000)

@testset "presentation mode, animation, --fps, --dry-run (D63–D67)" begin
    @testset "presentation config" begin
        cfg = parse_config(PRESENTATION_BASE)
        @test cfg isa ExploreConfig && is_presentation(cfg)
        @test results_category(cfg) == "presentation"
        @test cfg.frames_per_second == 8                      # D64 default
        o = cfg.options
        @test o.snapshot_every_event && o.capture_snapshots && !isfinite(o.snapshot_interval)
        @test parse_config(with(PRESENTATION_BASE, "frames_per_second" => 3)).frames_per_second == 3
        @test rejects(with(PRESENTATION_BASE, "frames_per_second" => 0), "frames_per_second")
        @test rejects(with(PRESENTATION_BASE, "snapshot_interval" => 0.5), "unknown field")
        @test rejects(with(PRESENTATION_BASE, "category" => "setup"), "unknown field")
        @test rejects(with(PRESENTATION_BASE, "cutoff_events" => nothing), "cut-off")
        @test rejects(with(PRESENTATION_BASE, "mode" => "demo"), "presentation")
        # Explore mode: default 15 frames/s, and never per-event snapshots.
        e = parse_config(EXPLORE_BASE)
        @test e.frames_per_second == 15 && !is_presentation(e)
    end

    @testset "one snapshot per event, same run as without snapshots" begin
        cfg = parse_config(PRESENTATION_BASE)
        r = run_replication(cfg.params, cfg.seed, cfg.options; series = true, trace = true)
        s = r.series
        @test length(s.frames) == n_events(r) + 1 == length(r.trace) + 1
        @test s.t[1] == 0 && s.t[2:end] == [e.t for e in r.trace]
        @test s.S[1] == cfg.params.N^2 - 1 && s.Z[1] == 1
        # Every frame differs from the previous one in exactly the event's cells.
        for k in 2:length(s.frames)
            e = r.trace[k-1]
            changed = Tuple.(findall(s.frames[k] .!= s.frames[k-1]))
            @test issubset(changed, unique([e.x, e.y]))
        end
        # Recording never changes the run (D18).
        plain = run_replication(cfg.params, cfg.seed, RunOptions(cutoff_events = 100_000))
        @test (plain.outcome, plain.t_end, n_events(plain)) == (r.outcome, r.t_end, n_events(r))
    end

    @testset "run folder and --fps" begin
        mktempdir() do root
            path = joinpath(root, "pres.toml")
            open(io -> TOML.print(io, PRESENTATION_BASE), path, "w")
            withenv("ZOMPERC_RESULTS" => root) do
                r, dir = run_explore(load_config(path), path; io = devnull, fps = 4)
                @test startswith(dir, joinpath(root, "presentation"))
                @test endswith(basename(dir), "-pres-N5-seed1")
                for f in ("animation.mp4", "animation.gif", "lattice.gif", "events.csv",
                          "state_counts.pdf", "timeseries.csv", "still_last.png",
                          "still_first_report.pdf", "still_last_report.png")
                    @test isfile(joinpath(dir, f))
                end
                @test TOML.parsefile(joinpath(dir, "summary.toml"))["frames_per_second"] == 4
                ev = CSV.read(joinpath(dir, "events.csv"), DataFrame)
                @test nrow(ev) == n_events(r)
                @test count(==("bite"), ev.kind) == r.n_bites
            end
            code, _, err = run_main(["--config", path, "--fps", "0"])
            @test code == 2 && occursin("--fps", err)
        end
    end

    @testset "--dry-run entails the replications a sweep runs (D67)" begin
        tiny = joinpath(@__DIR__, "..", "configs", "tests", "tiny_sweep.toml")
        cfg = load_config(tiny)
        df = entailed_replications(cfg)
        @test nrow(df) == n_gridpoints(cfg) * cfg.M
        @test allunique(df.seed) && allunique(zip(df.j, df.k))
        @test all(df.seed .== [replication_seed(cfg, b, a, k)
                               for (b, a, k) in zip(df.b, df.a, df.k)])
        @test df.kappa ≈ df.alpha .* df.beta
        mktempdir() do root
            code, out, _ = withenv(() -> run_main(["--config", tiny, "--dry-run"]),
                                   "ZOMPERC_RESULTS" => root)
            @test code == 0
            @test occursin("entails $(nrow(df)) replications", out)
            @test occursin("all distinct: true", out)
            @test isempty(readdir(root))                       # nothing ran
        end
        one = entailed_replications(parse_config(PRESENTATION_BASE))
        @test nrow(one) == 1 && one.seed[1] == 1
    end
end

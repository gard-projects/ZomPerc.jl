# Purpose: tests of explore mode: the run folder, the files it contains, and
# the report variant of the lattice stills.

@testset "explore mode and run folders (spec §11, §13; D18, D22)" begin
    mktempdir() do root
        cfgdir = mkpath(joinpath(root, "cfg"))
        # Writes an explore config with or without snapshots and diagnostics.
        function explore_config(name; capture, diagnostics = false)
            path = joinpath(cfgdir, "$name.toml")
            write(path, """
            mode = "explore"
            beta = 1.0
            alpha = 0.2
            mu = 1.0
            nu = 1.0
            N = 10
            seed = 3
            snapshot_interval = 0.5
            cutoff_events = 1_000_000
            capture_snapshots = $capture
            record_diagnostics = $diagnostics
            """)
            return path
        end
        withenv("ZOMPERC_RESULTS" => root) do
            path = explore_config("full"; capture = true, diagnostics = true)
            r, dir = run_explore(load_config(path), path; io = devnull)
            @test startswith(dir, joinpath(root, "explore"))
            for f in ("config.toml", "Manifest.toml", "versions.txt", "summary.toml",
                      "timeseries.csv", "cluster_sizes.csv", "latent_periods.csv",
                      "lattice.gif", "animation.mp4", "animation.gif",
                      "state_counts.png", "state_counts.pdf",
                      "still_first.png", "still_middle.pdf", "still_last.png",
                      "still_first_report.png", "still_middle_report.pdf",
                      "still_last_report.png", "still_last_report.pdf")
                @test isfile(joinpath(dir, f))
            end
            @test read(joinpath(dir, "config.toml"), String) == read(path, String)
            summary = TOML.parsefile(joinpath(dir, "summary.toml"))
            @test summary["outcome"] == String(r.outcome) && summary["seed"] == 3
            @test summary["kappa"] == 0.2 && summary["n_events"] == n_events(r)
            ts = CSV.read(joinpath(dir, "timeseries.csv"), DataFrame)
            @test nrow(ts) == length(r.series.t) && ts.S[end] == r.S
            # Without capture: run statistics only (D18).
            path2 = explore_config("lean"; capture = false)
            r2, dir2 = run_explore(load_config(path2), path2; io = devnull)
            @test sort(readdir(dir2)) ==
                  ["Manifest.toml", "config.toml", "summary.toml", "versions.txt"]
            @test (r2.outcome, r2.t_end, r2.max_cluster) == (r.outcome, r.t_end, r.max_cluster)
            # Readable names (D33): <yyyymmdd>-<config name>-seed<seed>, then -2, -3, …
            @test endswith(basename(dir), "-full-seed3")
            @test endswith(basename(dir2), "-lean-seed3")
            _, dir2b = run_explore(load_config(path2), path2; io = devnull)
            @test dir2b == dir2 * "-2"                          # never overwrite
            # Category "setup" goes to results/setup (D8).
            path3 = joinpath(cfgdir, "setup.toml")
            write(path3, read(path2, String) * "category = \"setup\"\n")
            _, dir3 = run_explore(load_config(path3), path3; io = devnull)
            @test startswith(dir3, joinpath(root, "setup"))
        end
    end

    @testset "report variant of the lattice stills (D74, D76)" begin
        frame = zeros(UInt8, 7, 7); frame[4, 4] = 2
        # The kinds of layout blocks (Axis, Legend, Label, ...) in a figure.
        blocks(fig) = Set(nameof(typeof(b)) for b in fig.content)
        f = ZomPerc.Observable(frame)
        full = ZomPerc.lattice_figure(f, ZomPerc.Observable("full"))
        rep = ZomPerc.lattice_figure(f, ZomPerc.Observable("ignored"); report = true)
        @test :Legend in blocks(full) && :Label in blocks(full)
        @test :Legend ∉ blocks(rep) && :Label ∉ blocks(rep)
        ax = only(b for b in rep.content if nameof(typeof(b)) == :Axis)
        @test ax.xlabel[] == "" && ax.ylabel[] == "" && ax.title[] == ""
        @test !ax.xticklabelsvisible[] && !ax.yticklabelsvisible[]           # D76
        mktempdir() do dir
            ZomPerc.write_stills(dir, [frame, frame], [0.0, 1.5], "label", (4, 4))
            for name in ("first", "middle", "last"), suffix in ("", "_report"),
                    ext in ("png", "pdf")
                @test isfile(joinpath(dir, "still_$(name)$(suffix).$(ext)"))
            end
        end
    end
end

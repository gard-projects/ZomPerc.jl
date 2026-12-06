# Purpose: tests that valid configs are read correctly and that every kind
# of invalid config is rejected with a clear message.

# Valid base configs; `with(base, key => value, ...)` changes fields and
# `key => nothing` removes one.
const EXPLORE_BASE = Dict{String, Any}(
    "mode" => "explore", "beta" => 1.0, "alpha" => 0.5, "mu" => 25.0, "nu" => 1.0,
    "N" => 100, "seed" => 42, "snapshot_interval" => 0.5, "cutoff_time" => 1.0e6,
    "cutoff_events" => 100_000_000, "capture_snapshots" => true,
    "record_diagnostics" => false)

const SWEEP_BASE = Dict{String, Any}(
    "mode" => "sweep", "betas" => [0.25, 1.0, 4.0, 16.0],
    "alphas" => Dict{String, Any}("start" => 0.30, "stop" => 0.60, "step" => 0.01),
    "mu" => 25.0, "nu" => 1.0, "N" => 100, "M" => 500, "base_seed" => 12345,
    "cutoff_time" => 1.0e6, "cutoff_events" => 100_000_000)

# A copy of a base config with some fields changed or removed.
function with(base, changes::Pair...)
    d = deepcopy(base)
    for (k, v) in changes
        v === nothing ? delete!(d, k) : (d[k] = v)
    end
    return d
end

# The ConfigError message must name the problem, so a user can fix the file.
function error_message(d)
    try
        parse_config(d)
    catch err
        err isa ConfigError && return err.msg
        rethrow()
    end
    return nothing
end
# True if the config is rejected with a message containing `fragment`.
rejects(d, fragment) = (m = error_message(d); m !== nothing && occursin(fragment, m))

@testset "config" begin
    @testset "valid explore config" begin
        cfg = parse_config(EXPLORE_BASE)
        @test cfg isa ExploreConfig
        p = cfg.params
        @test (p.β, p.α, p.κ, p.μ, p.ν, p.N) == (1.0, 0.5, 0.5, 25.0, 1.0, 100)
        @test cfg.seed == 42
        o = cfg.options
        @test o.snapshot_interval == 0.5
        @test o.cutoff_time == 1.0e6 && o.cutoff_events == 100_000_000
        @test o.capture_snapshots && !o.record_diagnostics && !o.debug_checks
        @test cfg.category == :explore
        @test results_category(cfg) == "explore"
        # Integer rates and a single cut-off are fine.
        cfg2 = parse_config(with(EXPLORE_BASE, "beta" => 4, "cutoff_events" => nothing))
        @test cfg2.params.β === 4.0 && cfg2.params.κ == 2.0
        @test cfg2.options.cutoff_events == typemax(Int)
        cfg3 = parse_config(with(EXPLORE_BASE, "cutoff_time" => nothing,
                                 "category" => "setup", "debug_checks" => true))
        @test cfg3.options.cutoff_time == Inf
        @test results_category(cfg3) == "setup" && cfg3.options.debug_checks
        @test parse_config(with(EXPLORE_BASE, "seed" => -7)).seed == -7  # any integer
    end

    @testset "valid sweep config" begin
        cfg = parse_config(SWEEP_BASE)
        @test cfg isa SweepConfig
        @test cfg.betas == [0.25, 1.0, 4.0, 16.0]
        @test (cfg.μ, cfg.ν, cfg.N, cfg.M, cfg.base_seed) == (25.0, 1.0, 100, 500, 12345)
        @test cfg.options.cluster_interval == 100^2         # default K = N² (D3)
        @test cfg.options.snapshot_interval == Inf
        @test !cfg.options.capture_snapshots
        @test results_category(cfg) == "batch"
        @test parse_config(with(SWEEP_BASE, "cluster_interval" => 500)).options.cluster_interval == 500
        @test parse_config(with(SWEEP_BASE, "capture_snapshots" => false)) isa SweepConfig
        @test results_category(parse_config(with(SWEEP_BASE, "category" => "setup"))) == "setup"
    end

    @testset "α grid expansion" begin
        α = parse_config(SWEEP_BASE).alphas
        @test length(α) == 31
        @test first(α) == 0.30 && last(α) == 0.60
        @test α[11] == 0.40                       # no 0.39999999999999997
        @test all(≈(0.01), diff(α))
        explicit = parse_config(with(SWEEP_BASE, "alphas" => [0.2, 0.43, 0.8])).alphas
        @test explicit == [0.2, 0.43, 0.8]        # config order kept
        single = parse_config(with(SWEEP_BASE, "alphas" =>
            Dict{String, Any}("start" => 0.4, "stop" => 0.4, "step" => 0.1))).alphas
        @test single == [0.4]
        coarse = parse_config(with(SWEEP_BASE, "alphas" =>
            Dict{String, Any}("start" => 0.1, "stop" => 1.0, "step" => 0.1))).alphas
        @test coarse == [0.1, 0.2, 0.3, 0.4, 0.5, 0.6, 0.7, 0.8, 0.9, 1.0]
    end

    @testset "seeds (D2)" begin
        cfg = parse_config(with(SWEEP_BASE, "betas" => [1.0, 4.0],
                                "alphas" => [0.3, 0.4, 0.5], "M" => 4, "base_seed" => 100))
        @test n_gridpoints(cfg) == 6
        # The worked example from the decision session: j runs over (β, α) jointly.
        @test grid_index(cfg, 1, 1) == 0
        @test grid_index(cfg, 1, 3) == 2
        @test grid_index(cfg, 2, 1) == 3
        @test grid_index(cfg, 2, 3) == 5
        @test [replication_seed(cfg, 1, 1, k) for k in 1:4] == [101, 102, 103, 104]
        @test [replication_seed(cfg, 2, 1, k) for k in 1:4] == [113, 114, 115, 116]
        @test replication_seed(cfg, 2, 3, 4) == 100 + 6 * 4    # largest seed
        @test_throws BoundsError replication_seed(cfg, 1, 1, 0)
        @test_throws BoundsError replication_seed(cfg, 1, 1, 5)
        @test_throws BoundsError grid_index(cfg, 3, 1)
        @test_throws BoundsError grid_index(cfg, 1, 4)
        # Same α under different β must not share seeds.
        @test replication_seed(cfg, 1, 2, 1) != replication_seed(cfg, 2, 2, 1)
        p = gridpoint_params(cfg, 2, 3)
        @test p.β == 4.0 && p.α == 0.5 && p.κ == 2.0
    end

    @testset "seeds are unique across a whole sweep" begin
        cfg = parse_config(SWEEP_BASE)    # 4 β × 31 α × 500 replications
        seeds = [replication_seed(cfg, b, a, k)
                 for b in eachindex(cfg.betas), a in eachindex(cfg.alphas), k in 1:cfg.M]
        @test length(seeds) == 4 * 31 * 500
        @test allunique(seeds)
        @test extrema(seeds) == (12345 + 1, 12345 + 4 * 31 * 500)
        # Pilot and fine sweeps use different base seeds, hence disjoint seeds.
        fine = parse_config(with(SWEEP_BASE, "base_seed" => 12345 + 4 * 31 * 500))
        @test isempty(intersect(Set(seeds), Set(replication_seed(fine, b, a, 1)
                                                for b in 1:4, a in 1:31)))
    end

    @testset "every invalid field is rejected with its name" begin
        E, S = EXPLORE_BASE, SWEEP_BASE
        # mode and unknown/forbidden keys
        @test rejects(with(E, "mode" => "batch"), "mode must be")
        @test rejects(with(E, "mode" => nothing), "missing required field `mode`")
        @test rejects(with(E, "mode" => 1), "`mode` must be a string")
        @test rejects(with(E, "kappa" => 0.5), "alpha")                 # D16
        @test rejects(with(S, "kappa" => 0.5), "alpha")
        @test rejects(with(E, "alpah" => 0.5), "unknown field `alpah`")
        @test rejects(with(E, "M" => 10), "unknown field `M`")          # sweep-only
        @test rejects(with(S, "seed" => 1), "unknown field `seed`")     # explore-only
        @test rejects(with(S, "snapshot_interval" => 0.5), "unknown field")
        @test rejects(with(E, "cluster_interval" => 5), "unknown field")  # D3
        # every required field, missing
        for k in ("beta", "alpha", "mu", "nu", "N", "seed", "snapshot_interval",
                  "capture_snapshots")
            @test rejects(with(E, k => nothing), "missing required field `$k`")
        end
        for k in ("betas", "alphas", "mu", "nu", "N", "M", "base_seed")
            @test rejects(with(S, k => nothing), "missing required field `$k`")
        end
        # rates: type and domain
        for k in ("beta", "alpha", "mu", "nu")
            @test rejects(with(E, k => "1.0"), "`$k` must be a number")
            @test rejects(with(E, k => true), "`$k` must be a number")   # Bool is not a rate
            @test rejects(with(E, k => 0.0), "$k must be")
            @test rejects(with(E, k => -1.0), "$k must be")
        end
        @test rejects(with(S, "mu" => 0), "mu must be")
        @test rejects(with(S, "nu" => -2.0), "nu must be")
        # N
        @test rejects(with(E, "N" => 2), "`N` must be an integer ≥ 3")
        @test rejects(with(E, "N" => 100.0), "`N` must be an integer")
        @test rejects(with(S, "N" => 0), "`N` must be an integer ≥ 3")
        # seeds and M
        @test rejects(with(E, "seed" => 4.2), "`seed` must be an integer")
        @test rejects(with(S, "base_seed" => "x"), "`base_seed` must be an integer")
        @test rejects(with(S, "M" => 0), "M must be an integer ≥ 1")
        @test rejects(with(S, "M" => 10.0), "`M` must be an integer")
        @test rejects(with(S, "base_seed" => typemax(Int) - 10), "exceeds the Int range")
        # cut-offs, τ, K
        @test rejects(with(E, "cutoff_time" => nothing, "cutoff_events" => nothing),
                      "at least one cut-off")
        @test rejects(with(S, "cutoff_time" => nothing, "cutoff_events" => nothing),
                      "at least one cut-off")
        @test rejects(with(E, "cutoff_time" => 0.0), "`cutoff_time` must be")
        @test rejects(with(E, "cutoff_time" => Inf), "`cutoff_time` must be")
        @test rejects(with(E, "cutoff_events" => 0), "`cutoff_events` must be")
        @test rejects(with(E, "cutoff_events" => 1.5e6), "`cutoff_events` must be an integer")
        @test rejects(with(E, "snapshot_interval" => 0), "`snapshot_interval` must be")
        @test rejects(with(E, "snapshot_interval" => -0.5), "`snapshot_interval` must be")
        @test rejects(with(S, "cluster_interval" => 0), "`cluster_interval` must be")
        # flags and category
        @test rejects(with(E, "capture_snapshots" => "yes"), "`capture_snapshots` must be true or false")
        @test rejects(with(E, "record_diagnostics" => 1), "`record_diagnostics` must be true or false")
        @test rejects(with(E, "debug_checks" => 0), "`debug_checks` must be true or false")
        @test rejects(with(S, "capture_snapshots" => true), "must be false in a sweep")
        @test rejects(with(E, "category" => "batch"), "`category` must be \"setup\"")
        # grids
        @test rejects(with(S, "betas" => Float64[]), "`betas` must not be empty")
        @test rejects(with(S, "betas" => 1.0), "`betas` must be a list")
        @test rejects(with(S, "betas" => [1.0, "a"]), "`betas` must be a list of numbers")
        @test rejects(with(S, "betas" => [1.0, 0.0]), "> 0")
        @test rejects(with(S, "betas" => [4.0, 1.0]), "strictly increasing")
        @test rejects(with(S, "betas" => [1.0, 1.0]), "strictly increasing")
        @test rejects(with(S, "betas" => Dict{String, Any}("start" => 1, "stop" => 2, "step" => 1)),
                      "`betas` must be a list of numbers")         # ranges only for alphas
        @test rejects(with(S, "alphas" => [0.5, 0.4]), "strictly increasing")
        @test rejects(with(S, "alphas" => [-0.1, 0.4]), "> 0")
        # A { start, stop, step } range table.
        arange(start, stop, step) = Dict{String, Any}("start" => start, "stop" => stop, "step" => step)
        @test rejects(with(S, "alphas" => arange(0.3, 0.6, 0.0)), "`alphas.step` must be > 0")
        @test rejects(with(S, "alphas" => arange(0.6, 0.3, 0.01)), "`alphas.stop` must be ≥")
        @test rejects(with(S, "alphas" => arange(0.3, 0.6, 0.07)), "not a whole number of steps")
        @test rejects(with(S, "alphas" => arange(0.0, 0.6, 0.1)), "> 0")
        @test rejects(with(S, "alphas" => Dict{String, Any}("start" => 0.3, "stop" => 0.6)),
                      "missing required field `step`")
        @test rejects(with(S, "alphas" => Dict{String, Any}("start" => 0.3, "stop" => 0.6,
                                                            "step" => 0.1, "n" => 4)),
                      "unknown field `n`")
    end

    @testset "load_config" begin
        root = joinpath(@__DIR__, "..")
        @test load_config(joinpath(root, "configs", "explore.toml")) isa ExploreConfig
        @test load_config(joinpath(root, "configs", "sweep.toml")) isa SweepConfig
        mktempdir() do dir
            bad = joinpath(dir, "bad.toml")
            write(bad, "mode = \"explore\"\nbeta = [unclosed\n")
            err = try load_config(bad) catch e; e end
            @test err isa ConfigError && occursin("not valid TOML", err.msg)
            invalid = joinpath(dir, "invalid.toml")
            open(io -> TOML.print(io, with(EXPLORE_BASE, "N" => 2)), invalid, "w")
            err = try load_config(invalid) catch e; e end
            @test err isa ConfigError && occursin(invalid, err.msg) && occursin("`N`", err.msg)
        end
        @test_throws ConfigError load_config("does/not/exist.toml")
    end
end

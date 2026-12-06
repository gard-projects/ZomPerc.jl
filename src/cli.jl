# Purpose: the command-line interface behind run.jl. It parses the arguments
# (--config, --resume, --fps, --dry-run), loads the config and starts the right mode.
#
# Command-line interface behind run.jl (A3 §2.1, D8).

"""
    main(args = ARGS) -> Int

Entry point of `julia --project=. run.jl --config <file>`. Reads and validates the
config, prints a summary and dispatches on its mode. Returns the process exit code:
0 on success, 1 for an invalid config, 2 for invalid command-line arguments.
"""
function main(args::AbstractVector{<:AbstractString} = ARGS)
    settings = ArgParseSettings(
        prog = "run.jl",
        description = "ZomPerc: SEZR zombie lattice model (IKT467).",
        exc_handler = ArgParse.debug_handler)   # throw instead of calling exit()
    @add_arg_table! settings begin
        "--config"
            help = "path to a TOML configuration file (mode = \"explore\" or \"sweep\")"
        "--resume"
            help = "resume an interrupted sweep from its run folder (uses the config copied there, D40)"
        "--fps"
            arg_type = Int
            help = "frames per second of the animations (explore/presentation; overrides frames_per_second, D64)"
        "--dry-run"
            action = :store_true
            help = "validate the config and print the replications it entails, without running (D67)"
    end
    parsed = try
        parse_args(args, settings)
    catch err
        err isa ArgParseError || rethrow()
        println(stderr, "error: ", err.text)
        ArgParse.show_help(stderr, settings; exit_when_done = false)
        return 2
    end
    parsed === nothing && return 0   # --help was printed
    if (parsed["config"] === nothing) == (parsed["resume"] === nothing)
        println(stderr, "error: give exactly one of --config <file> or --resume <run folder>")
        ArgParse.show_help(stderr, settings; exit_when_done = false)
        return 2
    end
    if parsed["resume"] !== nothing
        return resume(parsed["resume"])
    end
    cfg = try
        load_config(parsed["config"])
    catch err
        err isa ConfigError || rethrow()
        println(stderr, "error: ", err.msg)
        return 1
    end
    fps = parsed["fps"]
    if fps !== nothing && (!(cfg isa ExploreConfig) || fps < 1)
        println(stderr, "error: --fps needs an explore or presentation config and a value ≥ 1")
        return 2
    end
    show(stdout, MIME("text/plain"), cfg)
    println(stdout)
    parsed["dry-run"] && return dry_run(stdout, cfg)
    return dispatch(cfg, parsed["config"]; fps)
end

# Runs a single explore or presentation run.
function dispatch(cfg::ExploreConfig, path::AbstractString; fps = nothing)
    run_explore(cfg, path; fps = something(fps, cfg.frames_per_second))
    return 0
end

"""
    dry_run(io, cfg) -> 0

Print the experiment `cfg` entails (D67): the number of replications and the first and
last rows of [`entailed_replications`](@ref). Nothing is run or written.
"""
function dry_run(io::IO, cfg)
    df = entailed_replications(cfg)
    n = nrow(df)
    println(io, "\nDry run: this config entails $n replication", n == 1 ? "" : "s",
            " (nothing is run).")
    shown = n <= 12 ? df : vcat(first(df, 6), last(df, 6))
    show(io, shown; allrows = true, summary = false, eltypes = false,
         show_row_number = false)
    println(io)
    n > 12 && println(io, "… $(n - 12) rows not shown (rows 7 to $(n - 6)).")
    if cfg isa SweepConfig
        println(io, "Seeds: $(minimum(df.seed)) … $(maximum(df.seed)), all distinct: ",
                allunique(df.seed))
    end
    return 0
end

# Runs a sweep; exit code 1 if it stopped on an error.
function dispatch(cfg::SweepConfig, path::AbstractString; fps = nothing)
    dir = run_sweep(cfg, path)
    return isfile(joinpath(dir, "errors.log")) ? 1 : 0
end

# D40: resume from the config copied into the run folder, never from configs/.
function resume(dir::AbstractString)
    path = joinpath(dir, "config.toml")
    isfile(path) || (println(stderr, "error: no config.toml in ", dir); return 1)
    cfg = try
        load_config(path)
    catch err
        err isa ConfigError || rethrow()
        println(stderr, "error: ", err.msg)
        return 1
    end
    cfg isa SweepConfig ||
        (println(stderr, "error: ", dir, " is not a sweep folder"); return 1)
    isfile(joinpath(dir, "summary.csv")) &&
        (println(stdout, "This sweep is already complete: ", dir); return 0)
    show(stdout, MIME("text/plain"), cfg)
    println(stdout)
    run_sweep(cfg, path; resume_dir = dir)
    return isfile(joinpath(dir, "errors.log")) ? 1 : 0
end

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
            required = true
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
    cfg = try
        load_config(parsed["config"])
    catch err
        err isa ConfigError || rethrow()
        println(stderr, "error: ", err.msg)
        return 1
    end
    show(stdout, MIME("text/plain"), cfg)
    println(stdout)
    return dispatch(cfg, parsed["config"])
end

function dispatch(cfg::ExploreConfig, path::AbstractString)
    run_explore(cfg, path)
    return 0
end

# Sweep mode is built in Phase 6.
function dispatch(::SweepConfig, ::AbstractString)
    println(stdout, "Config is valid. Sweep mode is not implemented yet (Phase 6).")
    return 0
end

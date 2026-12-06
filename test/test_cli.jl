# Purpose: tests of the command line behind run.jl: arguments, exit codes and messages.

# main() is the code behind run.jl; it returns the exit code instead of exiting.
function run_main(args)
    out, err = Pipe(), Pipe()
    code = redirect_stdout(out) do
        redirect_stderr(err) do
            ZomPerc.main(args)
        end
    end
    close(out.in); close(err.in)
    return code, read(out, String), read(err, String)
end

@testset "cli" begin
    configs = joinpath(@__DIR__, "..", "configs")

    # Explore mode runs a simulation; use a small config and a temporary results folder.
    mktempdir() do root
        small = joinpath(root, "small.toml")
        write(small, replace(read(joinpath(configs, "explore.toml"), String),
                             "N = 100" => "N = 10", "capture_snapshots = true" =>
                             "capture_snapshots = false"))
        code, out, _ = withenv(() -> run_main(["--config", small]), "ZOMPERC_RESULTS" => root)
        @test code == 0
        @test occursin("Explore run → results/explore", out)
        @test occursin("κ = 0.5", out)
        @test occursin("Outcome: ", out) && occursin("time to termination", out)
        @test length(readdir(joinpath(root, "explore"))) == 1
    end

    # The sweep summary is printed before running; run a tiny sweep, not sweep.toml.
    mktempdir() do root
        code, out, _ = withenv(() -> run_main(["--config", joinpath(configs, "tests", "tiny_sweep.toml")]),
                               "ZOMPERC_RESULTS" => root)
        @test code == 0
        @test occursin("10 grid points, 200 replications", out)
        @test occursin("Summary per grid point", out)
        dir = only(readdir(joinpath(root, "batch"); join = true))
        code, out, _ = run_main(["--resume", dir])
        @test code == 0 && occursin("already complete", out)
    end
    code, _, err = run_main(["--config", "a.toml", "--resume", "b"])
    @test code == 2 && occursin("exactly one", err)

    mktempdir() do dir
        path = joinpath(dir, "kappa.toml")
        write(path, read(joinpath(configs, "explore.toml"), String) * "kappa = 0.5\n")
        code, _, err = run_main(["--config", path])
        @test code == 1
        @test occursin("give `alpha` instead of `kappa`", err)
    end

    code, _, err = run_main(String[])                 # --config is required
    @test code == 2
    @test occursin("config", err)
end

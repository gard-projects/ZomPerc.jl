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

    code, out, _ = run_main(["--config", joinpath(configs, "explore.toml")])
    @test code == 0
    @test occursin("Explore run → results/explore", out)
    @test occursin("κ = 0.5", out)

    code, out, _ = run_main(["--config", joinpath(configs, "sweep.toml")])
    @test code == 0
    @test occursin("124 grid points, 62000 replications", out)
    @test occursin("seeds 12346 … 74345", out)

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

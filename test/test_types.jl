# Purpose: tests of the basic types: enums, Params validation and the agent type.

@testset "types" begin
    @testset "enums" begin
        @test instances(CellState) == (Susceptible, Removed, Occupied)
        @test instances(Mode) == (Exposed, Zombie)
        @test sizeof(CellState) == 1   # one byte per cell in the state matrix
    end

    @testset "Params derives κ = α·β (D16)" begin
        p = Params(2.0, 0.4, 25.0, 1.0, 10)
        @test p.β == 2.0
        @test p.α == 0.4
        @test p.κ ≈ 0.8
        @test (p.μ, p.ν, p.N) == (25.0, 1.0, 10)
        # Integer input is accepted and stored as Float64.
        q = Params(1, 1, 25, 1, 3)
        @test q.κ === 1.0 && q.N === 3
    end

    @testset "Params rejects invalid domains (spec §7 Level 1)" begin
        @test_throws ConfigError Params(0.0, 0.5, 25.0, 1.0, 10)    # β > 0
        @test_throws ConfigError Params(1.0, -0.1, 25.0, 1.0, 10)   # α > 0 ⇔ κ > 0
        @test_throws ConfigError Params(1.0, 0.5, 0.0, 1.0, 10)     # µ = 0 not allowed (A4)
        @test_throws ConfigError Params(1.0, 0.5, 25.0, 0.0, 10)    # ν > 0
        @test_throws ConfigError Params(1.0, 0.5, Inf, 1.0, 10)     # finite
        @test_throws ConfigError Params(1.0, NaN, 25.0, 1.0, 10)
        @test_throws ConfigError Params(1.0, 0.5, 25.0, 1.0, 2)     # N ≥ 3
    end

    @testset "Individual has the D11 fields" begin
        @test fieldnames(Individual) == (:id, :pos, :mode, :t_next, :rate, :t_created)
        @test fieldtypes(Individual) ==
              (Int, NTuple{2, Int}, Mode, Float64, Float64, Float64)
    end

    @testset "error messages" begin
        @test sprint(showerror, InvariantViolation("S→R")) == "InvariantViolation: S→R"
        @test sprint(showerror, ConfigError("bad")) == "ConfigError: bad"
    end
end

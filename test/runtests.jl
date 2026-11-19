using ZomPerc
using Test
using TOML

@testset "ZomPerc" begin
    include("test_types.jl")
    include("test_config.jl")
    include("test_cli.jl")
end

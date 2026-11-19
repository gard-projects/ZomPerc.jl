using ZomPerc
using ZomPerc: cell
using Agents
using Test
using TOML

@testset "ZomPerc" begin
    include("test_types.jl")
    include("test_config.jl")
    include("test_cli.jl")
    include("test_model.jl")
    include("test_events.jl")
    include("test_replication.jl")
end

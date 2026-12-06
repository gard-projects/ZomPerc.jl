# Purpose: entry point of the test suite (Pkg.test()). It loads the packages
# and includes every test file.

using ZomPerc
using ZomPerc: cell
using Agents
using Test
using TOML
using CSV, DataFrames, Dates, Random
using ZomPerc: ReplicationFailure

@testset "ZomPerc" begin
    include("test_types.jl")
    include("test_config.jl")
    include("test_cli.jl")
    include("test_model.jl")
    include("test_events.jl")
    include("test_replication.jl")
    include("test_clusters.jl")
    include("test_explore.jl")
    include("test_presentation.jl")
    include("test_statistics.jl")
    include("test_batch.jl")
    include("test_analysis.jl")
end

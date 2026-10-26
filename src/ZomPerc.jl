module ZomPerc

using Agents, Random, TOML, Dates
using DataFrames, CSV
using Statistics, StatsBase, GLM, Interpolations, Bootstrap
using CairoMakie

include("config.jl")
include("io.jl")
include("model.jl")
include("events.jl")
include("observables.jl")
include("explore.jl")
include("batch.jl")
include("analysis.jl")

end # module

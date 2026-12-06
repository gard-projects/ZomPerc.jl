# Purpose: creates the run folders under results/ and writes the files that make a
# run reproducible and readable: the config copy, versions, summary and CSV tables.
#
# Run folders and files (spec §13, A3 §3.1–3.2, decisions D5, D8, D18, D22).

"""
    results_root() -> String

The `results/` folder of the project (gitignored), or the folder in the environment
variable `ZOMPERC_RESULTS` if set (used by the tests, so they never write into
`results/`).
"""
results_root() = get(ENV, "ZOMPERC_RESULTS", joinpath(pkgdir(@__MODULE__), "results"))

"""
    new_run_dir(root, category, name) -> String

Create and return a new run folder `root/<category>/<yyyymmdd>-<name>` (D33), e.g.
`results/explore/20261120-contained-seed1504`. If it exists, `-2`, `-3`, … is appended,
so new runs never overwrite old ones (spec §13).
"""
function new_run_dir(root::AbstractString, category::AbstractString, name::AbstractString)
    base = joinpath(root, category, Dates.format(today(), "yyyymmdd") * "-" * name)
    dir, n = base, 1
    while ispath(dir)
        n += 1
        dir = "$(base)-$(n)"
    end
    mkpath(dir)
    return dir
end

"""
    write_run_metadata(dir, config_path)

Copy the configuration file and the project's `Manifest.toml` into the run folder and
record the Julia and Agents.jl versions, so the run can be reproduced from the folder
alone (A3 §3.2 "reproducibility").
"""
function write_run_metadata(dir::AbstractString, config_path::AbstractString)
    cp(config_path, joinpath(dir, "config.toml"))
    manifest = joinpath(pkgdir(@__MODULE__), "Manifest.toml")
    isfile(manifest) && cp(manifest, joinpath(dir, "Manifest.toml"))
    open(joinpath(dir, "versions.txt"), "w") do io
        println(io, "julia ", VERSION)
        println(io, "Agents ", pkgversion(Agents))
        println(io, "ZomPerc ", pkgversion(@__MODULE__))
    end
    return nothing
end

"""
    summary_dict(r::ReplicationResult) -> Dict

Run statistics of one replication (A3 Table 1, A4 §1) as a TOML-ready dictionary.
"""
function summary_dict(r::ReplicationResult)
    p = r.params
    return Dict{String, Any}(
        "outcome" => String(r.outcome), "t_end" => r.t_end, "seed" => r.seed,
        "beta" => p.β, "alpha" => p.α, "kappa" => p.κ, "mu" => p.μ, "nu" => p.ν,
        "N" => p.N, "S" => r.S, "E" => r.E, "Z" => r.Z, "R" => r.R,
        "n_bites" => r.n_bites, "n_kills" => r.n_kills, "n_moves" => r.n_moves,
        "n_conversions" => r.n_conversions, "n_events" => n_events(r),
        "max_cluster" => r.max_cluster, "n_stale" => r.n_stale,
        "wall_seconds" => r.wall_seconds)
end

# Writes summary.toml with the run statistics.
write_summary(dir, r::ReplicationResult) =
    open(io -> TOML.print(io, summary_dict(r); sorted = true),
         joinpath(dir, "summary.toml"), "w")

"""
    write_series(dir, s::Series)

`timeseries.csv` (t, S, E, Z, R, max_cluster, n_clusters per snapshot) and
`cluster_sizes.csv` (t, size; one row per cluster per snapshot), spec §11.
"""
function write_series(dir, s::Series)
    CSV.write(joinpath(dir, "timeseries.csv"),
              DataFrame(t = s.t, S = s.S, E = s.E, Z = s.Z, R = s.R,
                        max_cluster = s.max_cluster, n_clusters = s.n_clusters))
    CSV.write(joinpath(dir, "cluster_sizes.csv"),
              DataFrame(t = s.cluster_t, size = s.cluster_size))
    return nothing
end

"""
    write_latent(dir, latent)

`latent_periods.csv`: bite time and conversion time of every converted exposed agent
(A4 §1, record_diagnostics).
"""
write_latent(dir, latent::Vector{NTuple{2, Float64}}) =
    CSV.write(joinpath(dir, "latent_periods.csv"),
              DataFrame(t_created = first.(latent), t_conversion = last.(latent),
                        latent_period = last.(latent) .- first.(latent)))

"""
    result_row(r::ReplicationResult; kwargs...) -> NamedTuple

One row of per-replication output (A3 Table 1, spec §11); extra columns (e.g. grid
indices) are passed as keyword arguments and come first.
"""
result_row(r::ReplicationResult; kwargs...) =
    (; kwargs..., seed = r.seed, beta = r.params.β, alpha = r.params.α,
       kappa = r.params.κ, mu = r.params.μ, nu = r.params.ν, N = r.params.N,
       outcome = String(r.outcome), t_end = r.t_end,
       n_bites = r.n_bites, n_kills = r.n_kills, n_moves = r.n_moves,
       n_conversions = r.n_conversions, max_cluster = r.max_cluster,
       wall_seconds = r.wall_seconds)

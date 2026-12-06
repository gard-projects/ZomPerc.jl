# Purpose: redo the analysis (estimates and figures) of a finished sweep folder.
#
# Re-run the analysis of a finished sweep (decisions D8, D44–D46):
#
#   julia --project=. scripts/analyse.jl results/batch/<folder>
#
# Regenerates analysis/estimates.csv, correlations.csv, estimator_behaviour.csv and the
# figures (PNG + PDF) from the folder's replications.csv, e.g. after a resume or to
# restyle figures for the report. The same function runs at the end of every sweep.
using ZomPerc

length(ARGS) == 1 && isdir(ARGS[1]) ||
    (println(stderr, "usage: julia --project=. scripts/analyse.jl <sweep run folder>"); exit(2))
isfile(joinpath(ARGS[1], "replications.csv")) ||
    (println(stderr, "error: no replications.csv in ", ARGS[1]); exit(1))
analyse_sweep(ARGS[1])

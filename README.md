# ZomPerc

Zombie Percolation Threshold: a stochastic, continuous-time lattice model of a zombie
outbreak (SEZR: susceptible, exposed, zombie, removed). It is used to estimate the
critical threshold $\alpha_c = \kappa/\beta$ at which an outbreak is equally likely to
take over the whole lattice (spanning) or to die out (contained). Written in Julia with
Agents.jl for the course IKT467 at the University of Agder.

## Setup

### Environment used

All results in this repository were produced on this setup:

| | |
|---|---|
| Machine | Coder server (Linux container), Debian GNU/Linux 13 (trixie) |
| CPU / memory | 8 cores, 16 GiB RAM |
| Julia | 1.13.3 (`julia_version` in `Manifest.toml`) |
| Main packages | Agents.jl 7.1, CairoMakie 0.15, DataFrames 1.8, CSV 1.1, GLM 1.9, StatsBase 0.34, ArgParse 1.2, Bootstrap 2.4, Interpolations 0.16 |

Every package version is pinned in `Manifest.toml`, so `Pkg.instantiate()` installs
exactly these versions. A smaller machine works too; only the large sweeps need many
cores and hours (the production sweeps took about 13.5 hours on 8 cores).

### Installing

1. Install Julia 1.13, for example with [juliaup](https://github.com/JuliaLang/juliaup):
   `curl -fsSL https://install.julialang.org | sh`, then `juliaup add 1.13`.
2. Clone the repository and install the packages:

       git clone git@github.com:gard-projects/ZomPerc.jl.git
       cd ZomPerc.jl
       julia --project=. -e 'using Pkg; Pkg.instantiate()'

3. Check that everything works by running the test suite (about 2 minutes, most of it
   compilation):

       julia --project=. -e 'using Pkg; Pkg.test()'

FFmpeg (for the MP4 animations) and Cairo (for the figures) are installed by Julia
itself, so no system packages are needed. The first run of any command takes longer
because Julia compiles the packages.

## Using the model

Every command is run from the project folder with `julia --project=.`. Each run writes
to a new folder under `results/`, together with a copy of its config, the
`Manifest.toml` and the Julia and package versions, so any run can be reproduced from its
folder alone. A run never overwrites an earlier one.

### Quick start: the scenario demo

    julia --project=. scripts/demo.jl                  # contained, spanning, critical (N = 50)
    julia --project=. scripts/demo.jl --presentation   # same scenarios on a 5×5 lattice, event by event

The demo runs every scenario config in `configs/scenarios/` (or
`configs/presentation/N5/`), prints a table with each outcome, and writes a GIF, an MP4
and GIF animation, three stills and a state-count plot for each run (about 1–2 minutes
in total).

### The three run modes

The `mode` field of a config selects what `run.jl` does:

| Mode | What it does | Output folder |
|---|---|---|
| `explore` | One replication. Snapshots every τ of simulated time; writes the time series, lattice GIF, animation (MP4 + GIF), stills and state-count plot. | `results/explore/<date>-<config>-seed<seed>/` |
| `presentation` | One replication on a small lattice, one frame per event; every frame names the event and outlines its cells. Also writes `events.csv`. | `results/presentation/<date>-<config>-N<N>-seed<seed>/` |
| `sweep` | Many replications over a grid of β and α values, in parallel. One row per replication in `replications.csv`, then `summary.csv` and the analysis (α_c estimates and figures) in `analysis/`. | `results/batch/<date>-<config>/` |

Commands:

    julia --project=. run.jl --config configs/explore.toml                       # one exploratory run
    julia --project=. run.jl --config configs/presentation/N5/critical_span.toml --fps 4
    julia --project=. --threads 8 run.jl --config configs/sweeps/fine_N250.toml   # a sweep on 8 threads
    julia --project=. run.jl --config configs/sweeps/fine_N250.toml --dry-run     # list what it would run
    julia --project=. --threads 8 run.jl --resume results/batch/<sweep folder>    # continue a stopped sweep

| Option | Meaning |
|---|---|
| `--config <file>` | The TOML config to run. |
| `--resume <folder>` | Continue an interrupted sweep from its run folder (uses the config copied there). |
| `--fps <n>` | Playback speed of the animations (explore and presentation only). |
| `--dry-run` | Check the config and print the replications and seeds it entails, without running anything. |

A sweep can be stopped with Ctrl-C at any time and resumed later. If any replication
breaks a model invariant, the sweep stops and writes `errors.log` with the seed and the
last events, so the failure can be replayed.

### Writing a config

A config is a small TOML file. Rates are given as `beta`, `alpha`, `mu` and `nu`; the
kill rate is derived as κ = α·β. An explore config looks like this:

```toml
mode = "explore"
beta = 1.0                 # bite rate β
alpha = 0.5                # inverse virulence α = κ/β
mu = 1.0                   # zombie movement rate µ
nu = 1.0                   # conversion rate ν (exposed → zombie)
N = 50                     # lattice size (N × N, periodic)
seed = 42                  # same seed ⇒ identical run
snapshot_interval = 0.5    # τ, simulated time between snapshots
cutoff_events = 100_000_000
capture_snapshots = true   # write GIF, animation and stills
```

A sweep config gives `betas` (a list), `alphas` (a list, or a table
`{ start, stop, step }`), `mu`, `nu`, `N`, `M` (replications per grid point) and
`base_seed`. Every config needs at least one cut-off (`cutoff_time` and/or
`cutoff_events`). Unknown or invalid fields are rejected with a message that names the
field. The files in `configs/` are working examples of every mode.

### Scripts for experiments and figures

| Command | What it does |
|---|---|
| `julia --project=. scripts/demo.jl [--presentation] [--N 7] [--fps 4]` | Scenario demo (see above). |
| `julia --project=. --threads 8 scripts/scan.jl [--N 50] [--M 400]` | Quick α scan; picks the seeds of the scenario configs and writes them. |
| `julia --project=. --threads 8 scripts/verify.jl` | All statistical correctness checks, with a fixed pass rule; writes `checks.csv`. |
| `julia --project=. scripts/analyse.jl results/batch/<folder>` | Redo the analysis and figures of a finished sweep. |
| `julia --project=. scripts/finite_size.jl [folders…]` | Compare α_c across sweeps that differ only in N. |
| `julia --project=. scripts/cluster_collapse.jl` | Largest-cluster collapse figure from the production sweeps. |
| `julia --project=. --threads 8 scripts/mini_N.jl` | Measure run time against N to choose the lattice size. |
| `julia --project=. scripts/plot_feasibility.jl results/setup/<folder>` | Redraw the feasibility figure of a `mini_N` run. |

`docs/RESULTS.md` lists the command behind every figure and what each figure shows.

## Project structure

```
ZomPerc.jl/
├── README.md, CLAUDE.md
├── Project.toml, Manifest.toml
├── run.jl
├── src/         the model and everything around it (the ZomPerc package)
├── configs/     TOML configs for every run mode
├── scripts/     experiments, demos and figure scripts
├── test/        the test suite
├── docs/        specification, decisions, notes and logs
└── results/     output of all runs (not committed)
```

### Top level

- `README.md`: this file.
- `CLAUDE.md`: working instructions for Claude Code, which helped implement the project.
- `Project.toml`: the package's name and dependencies.
- `Manifest.toml`: the exact version of every package, for reproducibility.
- `run.jl`: the command-line entry point; runs one config (explore, presentation or sweep).

### `src/`: the model

The ZomPerc package. Files are listed roughly in the order a run uses them.

- `ZomPerc.jl`: the module; loads the dependencies, lists the exports and includes the other files.
- `types.jl`: basic types: cell states (S/R/O), agent modes (E/Z), the parameters, the error types and the agent type.
- `config.jl`: reads and validates a TOML config into a typed configuration and derives the seeds of a sweep.
- `cli.jl`: the command-line interface behind `run.jl` (`--config`, `--resume`, `--fps`, `--dry-run`).
- `model.jl`: the lattice state, the initial model with one zombie, neighbours, event rates and zombie regimes.
- `events.jl`: the four events (bite, kill, move, conversion), each with its precondition and invariant checks.
- `scheduler.jl`: picks the next event and its time (Next-Reaction method), so every run is an exact sample of the stochastic model.
- `replication.jl`: one complete run: the event loop, the end conditions (spanning, contained, cut-off) and recording.
- `observables.jl`: the spanning and contained tests and the S, E, Z, R counts.
- `clusters.jl`: finds the clusters of exposed and zombie cells.
- `io.jl`: creates run folders and writes the config copy, versions, summary and CSV files.
- `plots.jl`: all figures and animations: lattice pictures, GIFs, MP4s, stills and the sweep analysis figures.
- `explore.jl`: a single explore or presentation run and everything it writes to its folder.
- `reference.jl`: a separate, simple simulator of the same model, used only to check the main engine.
- `verification.jl`: statistical checks that compare simulated quantities with exact predictions.
- `batch.jl`: parallel sweeps with append-per-row output, resume and stop-on-error.
- `analysis.jl`: α_c estimates (logistic fit, straight line, interpolation), correlations and the finite-size table.

### `configs/`: run configurations

- `explore.toml`: an example exploratory run.
- `sweep.toml`: an example sweep.
- `scenarios/`: the demo scenarios on a 50×50 lattice, generated by `scripts/scan.jl`; each header says how its seed was chosen.
  - `contained.toml`: α above α_c; the outbreak dies out.
  - `spanning.toml`: α below α_c; the outbreak takes over the lattice.
  - `critical_span.toml`, `critical_contained.toml`: α ≈ α_c, one seed that spans and one that is contained.
  - `critical_branching.toml`: α = 1, a large outbreak that is still contained.
- `presentation/N5/`, `presentation/N7/`: the same four scenarios in presentation mode on a 5×5 or 7×7 lattice.
- `sweeps/`: the production sweeps behind the results.
  - `wide_N100.toml`, `wide_N250.toml`: wide α range (0.05–1.2), for the whole spanning-probability curve.
  - `fine_N50.toml`, `fine_N100.toml`, `fine_N250.toml`: fine α grid around 0.5 for α_c, at three lattice sizes.
- `tests/tiny_sweep.toml`: a small sweep for checking batch mode quickly.

### `scripts/`: experiments and figures

- `demo.jl`: runs all scenario configs and prints a summary (normal or presentation set).
- `scan.jl`: quick α scan that locates α_c roughly and writes the scenario configs with their seeds.
- `verify.jl`: runs all statistical correctness checks and writes the evidence table.
- `analyse.jl`: redoes the analysis and figures of a finished sweep folder.
- `finite_size.jl`: compares α_c across lattice sizes.
- `cluster_collapse.jl`: largest-cluster share against α from the production sweeps.
- `mini_N.jl`: measures run time against N to choose the production lattice size.
- `plot_feasibility.jl`: redraws the run-time feasibility figure from a `mini_N` folder.

### `test/`: the test suite

Run with `julia --project=. -e 'using Pkg; Pkg.test()'`. Tests write only to temporary
folders, never to `results/`.

- `runtests.jl`: loads the packages and includes every test file.
- `test_types.jl`: enums, parameter validation and the agent type.
- `test_config.jl`: valid configs are read correctly; invalid ones are rejected with a clear message.
- `test_cli.jl`: command-line arguments, exit codes and messages of `run.jl`.
- `test_model.jl`: neighbours, rates, regimes and the initial state, on the Assignment 5 object diagrams.
- `test_events.jl`: the effect of each event and that broken preconditions are caught.
- `test_replication.jl`: whole runs: reproducibility, random small runs with every check on, cut-offs, rate scaling and the agents' clocks.
- `test_clusters.jl`: the cluster search on small hand-drawn lattices.
- `test_explore.jl`: explore-mode run folders, their files and the report stills.
- `test_presentation.jl`: presentation mode, animations, `--fps` and `--dry-run`.
- `test_statistics.jl`: fast, deterministic versions of the statistical checks and the pass rule.
- `test_batch.jl`: sweeps: output, results independent of the threads, round-robin order, resume and stop-on-error.
- `test_analysis.jl`: the α_c estimators on synthetic data with a known answer.

### `docs/`: documentation

- `MODEL_SPEC.md`: the authoritative model specification.
- `IMPLEMENTATION_PLAN.md`: the phases of the implementation and their acceptance criteria.
- `DECISIONS.md`: every design decision made during implementation (D1, D2, …).
- `RESULTS.md`: the main results, each figure and the command that makes it.
- `REPORT_NOTES.md`: material for the report: changes from the assignments, non-obvious code, correctness evidence.
- `EXPERIMENT_LANGUAGE_NOTES.md`, `EXPERIMENT_LANGUAGE_CLAUDE_AI.md`: material for the experiment-language assignment.
- `MEETING_2026-11-23.md`: summary for the project meeting of 23 Nov.
- `AI_LOG.md`, `TIME_LOG.md`: what Claude Code did and what was decided; time spent per phase.
- `assignments/`: the original assignment PDFs (Assignments 1–5).

### `results/`: output (not committed)

Created by the runs; the folder is ignored by git.

- `explore/`, `presentation/`: one folder per single run.
- `batch/`: one folder per sweep, with `replications.csv`, `summary.csv` and `analysis/`.
- `analysis/`: cross-sweep analyses (finite size, cluster collapse).
- `setup/`: scans, verification runs and the N mini-experiment.

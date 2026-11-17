# CLAUDE.md — ZomPerc.jl

ZomPerc ("Zombie Percolation Threshold") is the IKT467 (Languages for Modeling and
Simulation, UiA) exam project of Gard Gundersen. It implements a stochastic,
continuous-time, discrete-event SEZR lattice model and uses it to estimate the critical
threshold α_c = κ/β at which a zombie outbreak is equally likely to span the lattice or
be contained.

The lecturer has explicitly permitted the use of Claude Code for this project.

## Exam deliverables (what the code is for)

- **4 Dec 2026**: presentation, which must show the model in action using the
  scenarios, and say how much is implemented and what is missing.
- **11 Dec 2026, 18:00**: project report (max 10 pages), written from a
  post-implementation viewpoint: changes made during implementation, pros and cons,
  alternatives, explanation of non-obvious code, experience with the tool, evidence of
  correctness, and plan versus time spent.
- Both require a **running model** that demonstrates at least 50 % of the scenarios from
  the assignments (contained, spanning, critical from Assignment 2). Treat the scenario
  demo (Phase 4) as the most important milestone before 4 Dec.
- Gard writes the report himself. Your job is to keep `docs/REPORT_NOTES.md` complete
  and accurate so he has everything he needs: every deviation from the assignments,
  non-obvious code with short excerpts, scenario expectation vs result, and the
  correctness evidence table. Keep `docs/TIME_LOG.md` up to date as well.
- Figures go to `results/` as PDF (for LaTeX) and PNG (for slides). Every figure must be
  reproducible from a config or a run folder with one command.

## Source of truth

1. `docs/MODEL_SPEC.md` is the authoritative specification. It consolidates the design
   from Assignments 2–5. Implement **what it says**, not what seems reasonable.
2. `docs/IMPLEMENTATION_PLAN.md` says what to build in which order, with acceptance
   criteria per phase.
3. `docs/DECISIONS.md` logs every design decision made during implementation. Read it
   before starting work; newer entries override the spec where they conflict.
   Each decided entry also gets a row in "Changes from the assignments" in
   `docs/REPORT_NOTES.md`.
4. If `docs/assignments/` exists, it holds the original assignment PDFs. Consult them
   only to resolve a question the spec does not answer, and then record the answer in
   `DECISIONS.md`.

**Discrete only.** The model is the discrete-attribute, continuous-time model. The
continuous descriptions in Assignment 5 (mean-field ODEs, Brownian motion, incubation
progress ϕ) are reference descriptions for the report and are NOT implemented. The one
thing used from them is the mean-squared-displacement check (spec §9.2).

## How to work with Gard (important)

- **Gard makes the modelling and design decisions.** Your role is to implement, surface
  consequences, and point out inconsistencies. Do not resolve a modelling ambiguity on
  your own.
- When the spec is ambiguous, contradictory, or would need to change: **stop and ask**.
  Lay out the options and their consequences briefly, recommend one if you have a view,
  and wait. Then record the outcome in `docs/DECISIONS.md` (date, question, options,
  decision, "decided by Gard").
- Open decisions are marked `OPEN (Dn)` in the spec. Do not implement past an open
  decision that affects the code you are writing.
- Purely technical choices that do not change model behaviour (file layout inside `src/`,
  helper names, performance tweaks) are yours to make. Mention them in the phase summary.
- Work one phase of the implementation plan at a time. At the end of a phase, run the
  full test suite, summarise what was built and what you decided, and wait for Gard
  before starting the next phase.
- Gard wants to understand the code he submits. Explain non-obvious Julia or Agents.jl
  idioms briefly in your summary, not in long code comments.
- At the end of each phase, update `docs/REPORT_NOTES.md`, append to `docs/AI_LOG.md`
  (what Claude Code did, what Gard decided) and add a line to `docs/TIME_LOG.md`.
- If a phase is running behind the schedule in `IMPLEMENTATION_PLAN.md`, say so early
  and propose what to cut. The scenario demo and a verified engine come before the
  large sweeps.

## Model in one paragraph

An N×N periodic square lattice with von Neumann (4-neighbour) adjacency. Cells hold a
value in the state matrix `M ∈ {S, R, O}`: susceptible, removed (vacant), or occupied by
an agent. Agents are only exposed (E) and zombie (Z) individuals: one agent type with a
`mode ∈ {E, Z}`. A zombie bites each susceptible neighbour at rate β (S→E, new agent),
is killed by each susceptible neighbour at rate κ (zombie removed, cell becomes R), and
moves at total rate µ to a uniformly chosen vacant neighbour if it has one. An exposed
agent converts to a zombie at rate ν. The run starts with one zombie at a seeded random
cell. It ends **spanning** when S = 0 and **contained** when Z = 0 ∧ E = 0.

## Non-negotiable correctness rules

- Every replication must be an **exact** sample of the continuous-time Markov chain.
  In particular, a zombie's event rates change when its neighbours change. A scheme in
  which an agent's next event is drawn from rates frozen at scheduling time, and never
  corrected, is **wrong**. Agents.jl's default `EventQueueABM` auto-generation behaves
  like that. See spec §5 and decision D1.
- State-matrix changes go through one function that asserts the transition is legal
  (S→O, O→R, R→O) and that the event's precondition holds (spec §4, Table 2). Violations
  throw an `InvariantViolation` error and stop the run. Do not use `@assert` for model
  invariants; use an explicit check that cannot be compiled away.
- Every replication gets its own `Random.Xoshiro(seed)`. Same seed ⇒ identical event
  sequence. Never use the global RNG.
- Runs stopped by the cut-off are neither spanning nor contained. They are excluded from
  p̂(α) and counted separately.

## Tech stack (from Assignment 3)

Julia (version installed on the Coder server), Agents.jl (`EventQueueABM`,
`GridSpaceSingle`, periodic, Manhattan metric), ArgParse.jl, TOML (stdlib),
DataFrames.jl, CSV.jl, CairoMakie, Statistics (stdlib), StatsBase.jl, GLM.jl,
Interpolations.jl, Bootstrap.jl, Test (stdlib). Ask before adding other dependencies.

Before using any Agents.jl API, check it against the installed version's docstrings
(`?EventQueueABM` or `@doc`), since the API has changed across major versions.

## Repository layout

```
ZomPerc.jl/
  CLAUDE.md
  Project.toml / Manifest.toml      # both committed (reproducibility)
  run.jl                            # CLI entry point
  src/ZomPerc.jl                    # module, includes and exports
  src/*.jl                          # types, config, lattice, events, replication,
                                    # invariants, clusters, io, estimation, analysis, plots
  configs/                          # explore.toml, pilot.toml, sweep.toml, test configs
  configs/scenarios/                # contained.toml, spanning.toml, critical.toml
  scripts/                          # demo.jl, analyse.jl, mini-experiments
  test/runtests.jl, test/test_*.jl
  docs/MODEL_SPEC.md, IMPLEMENTATION_PLAN.md, DECISIONS.md,
  docs/REPORT_NOTES.md, AI_LOG.md, TIME_LOG.md
  results/                          # gitignored: explore/, batch/, setup/
```

## Commands

```bash
julia --project=. -e 'using Pkg; Pkg.instantiate()'
julia --project=. -e 'using Pkg; Pkg.test()'                 # full test suite
julia --project=. run.jl --config configs/explore.toml       # one exploratory run
julia --project=. --threads 8 run.jl --config configs/sweep.toml   # batch sweep
```

The Coder server has 8 cores and 16 GiB RAM. Do not start long sweeps (more than a few
minutes) without asking Gard first; give an estimate of the run time.

## Code conventions

- Type-stable code: concrete field types in structs, no untyped globals, parameters in a
  `Params` struct, not loose `Dict`s past the config-parsing layer.
- Names follow the spec's symbols where possible (`β`, `κ`, `µ`, `ν` are allowed as
  field names, with ASCII aliases in the TOML: `beta`, `kappa`, `mu`, `nu`).
- Lattice coordinates are `(i, j)` with `i` = row, `j` = column, both 1-based, matching
  the object diagrams of Assignment 5. Periodic wrap with `mod1`.
- Small, testable functions. Each event's effect (spec Table 2) is its own function.
- Docstrings on exported functions. Comments explain *why*, not *what*.
- No `@inbounds` or other unsafe optimisations until the test suite passes, and only
  where a profile shows it matters.

## Git

- Commit at the end of each phase (and at sensible points within one) after tests pass.
  Message: `Phase n: <summary>`. Do not push unless Gard asks.
- Never commit anything under `results/`.

# Notes for "Reflect on Experiment Language" (due Fri 27 Nov 2026, 18:00)

This is an inventory of what the project already has for each point of the assignment.
It contains source material, not answers. Gard writes the 2–4 pages himself and goes
through the points one at a time with Claude. The assignment also feeds the final report:
the report's section on experimental setup and logic can cite or refer to it.

Decisions taken for this assignment: D59–D62 in `DECISIONS.md` (Q62–Q65 below), plus
D63–D71 from the 23 Nov grilling round after the meeting (presentation mode, `--dry-run`,
static check dropped, role of Alemi, cluster collapse).

## Assignment text (Canvas)

> Write 2–4 pages on the experiments of your project. Cover (order not relevant):
> - *Experiment scope.* Which kinds of experiments do you need to run with your model to
>   establish correctness? Which kind of experiments do you need for predictions from
>   your model? Make sure to capture all relevant experiments.
> - *Sample experiments.* Present 2–3 samples of experiments that you want to run (or
>   have already run). Make the samples as different from each other as possible. Where
>   appropriate, consider also groups of experiments with defined variations. How do you
>   combine the individual results to the final result?
> - *Experiments background.* Refer back to the scenarios and snapshots that you have
>   reported earlier. Which scenarios and snapshots are represented in the experiments you
>   describe? How are the scenarios/snapshots concretized or generalized (as the case may
>   be) into the experiments?
> - *Experiment concepts.* Which concepts do you need to express your experiments?
>   Present as a class diagram.
> - *Experiment syntax.* Propose a syntax to express your experiments. Use EBNF.
> - *Experiment meaning.* Explain as formally as possible the meaning of your syntax.
>   Which concrete experiments does it entail?
>
> Reminder: the work product from this assignment will be directly linked to your next
> assignment.

## Questions and decisions so far (22 Nov)

| # | Question | Answer |
|---|---|---|
| Q62 | The config language only expresses explore runs and sweeps; correctness checks, the N mini-experiment and the α scan are hard-coded scripts. What should the syntax and semantics cover? (a) implemented TOML only; (b) implemented part plus a proposed, clearly marked extension for the other experiments; (c) implement the extension | **(b)**, decided by Gard (D59) |
| Q63 | Which 2–3 samples? | **Yes** to three kinds: demonstration (critical scenario explore run), prediction (fine sweep N = 250 as a group with variations), correctness (engine vs reference simulator, or the confrontation check), decided by Gard (D60) |
| Q64 | How should Claude prepare material? | **This file**: an inventory of what we have, gone through together point by point; Gard writes the text (D61) |
| Q65 | Diagram notation for the class diagram | **`.drawio` made with claude.ai** (UML look, consistent with A3/A5), decided by Gard (D62); point 4 below is the concept table to draw from |
| Q12/Q17/Q18 (23 Nov) | What must the code cover before the assignment is written? | `--dry-run` prints the replications a config entails (D67); presentation mode joins the implemented language (D65); scan, verify and mini_N stay scripts = the proposed extension (D59 unchanged), decided by Gard |
| Q14 (23 Nov) | µ = 0 static check? | **Dropped** (D68): it would need a different model (static mode, new terminal outcome, wrapping criterion) |
| Q20/Q22 (23 Nov) | Compare with Alemi et al.? | **No** (D69): inspiration, not a benchmark |
| Q21/Q23 (23 Nov) | Cluster collapse near α ≈ 0.4? | **Explained** (D70): site percolation of the final agent pattern, α ≈ 1 − p_c ≈ 0.407; Figure 8 in `RESULTS.md` |

## Point 1: Experiment scope

**Correctness experiments.** All of these have been run. Details and numbers are in
`REPORT_NOTES.md` §6.

| Kind | What | How expressed today |
|---|---|---|
| Deterministic fixtures | The A5 object diagrams (Fig. 1–4) as exact states: counts, total rate Λ, regimes; the Fig. 1 → Fig. 3 event sequence | Julia tests (`test/test_model.jl`, `test/test_events.jl`) |
| Invariant and precondition checks | Illegal cell changes and event preconditions throw `InvariantViolation` | Tests, plus a runtime guard in `set_cell!` |
| Fuzz runs | 3 120 runs (N = 3…15, five α, four µ) with every check after every event: 0 violations | Tests (288 runs) plus a manual run on 19 Nov |
| Reproducibility | Same seed gives an identical event trace; different seeds differ | Test |
| Rate scaling (D13) | Multiplying all rates by c gives the same events with times divided by c | Test (same seed) and `verify.jl` (statistical) |
| Statistical checks against theory | P(bite) = 1/(1+α) per confrontation; latent period mean 1/ν; mean-squared displacement = µt; rate scaling | `scripts/verify.jl` (11 checks, pass rule D38) |
| Independent reference simulator | A plain Gillespie implementation compared with the engine on P(span), mean t_end, bites and kills at three settings | `scripts/verify.jl` |
| Estimator behaviour (A2 Criterion 5) | CI width ∝ 1/√M; fewer "wrong-way" steps of p̂ as M grows | Automatic in every sweep analysis (`estimator_behaviour.csv`) |
| Batch machinery | 1 vs 8 threads identical; interrupt and resume without duplicates; abort on error | Tests plus manual runs on 20 Nov |

**Prediction experiments.** All of these have been run. See `RESULTS.md`.

| Kind | What | How expressed today |
|---|---|---|
| Exploratory single runs | One seeded run with snapshots, GIF, synced lattice + counts animation (MP4/GIF, D63) and state counts | **config** `mode = "explore"` |
| Presentation runs (D65) | One seeded run on a small lattice (N = 5 or 7), one frame per event, event named and outlined | **config** `mode = "presentation"` |
| Scenario demos | The three A2 scenarios with fixed seeds | **configs** `configs/scenarios/*.toml` (generated by `scan.jl`) |
| α scan | p̂(α) at coarse α, used to pick the scenario seeds and found the early-extinction result (D21) | script `scripts/scan.jl` |
| N mini-experiment | Wall time, events and memory per N; feasibility of N (D48, D54) | script `scripts/mini_N.jl` |
| Wide sweep | Whole p̂(α) curve against 1 − α (D50) | **config** `mode = "sweep"` |
| Fine sweep | α_c per β (main purpose) | **config** `mode = "sweep"` |
| Finite-size check | Fine sweep at N = 50, 100, 250, then a trend in N (D51, D56) | three **configs** plus `scripts/finite_size.jl` |
| Analysis | Logistic, line and interpolation estimates; correlations; figures | automatic after a sweep; `scripts/analyse.jl` |
| Cluster collapse (S4, D70) | Largest-cluster share vs α for N = 50, 100, 250 (spanning runs) against 1 − p_c | script `scripts/cluster_collapse.jl` (reads the sweeps' CSVs; no new runs) |

Not run, by decision: the static-lattice check with µ = 0 (D68) and any comparison with
Alemi et al.'s threshold (D69).

**Gap (Q62 → D59, D67):** only the rows marked **config** are expressible in the
experiment language. Everything else is a Julia script. The proposed extension would cover
the statistical checks, the reference comparison, the mini-experiment, the scan and the
analysis steps (estimates, finite-size trend, cluster collapse). These stay scripts on
purpose: they are mini-experiments and checks that come before or after the sweeps.

## Point 2: Sample experiments (Q63 → D60)

**Sample A, demonstration: the critical scenario (single runs).**
- **Configs:** `configs/scenarios/critical_span.toml` (seed 8402) and
  `critical_contained.toml` (seed 8401).
- **Parameters:** N = 50, β = 1, α = 0.48, µ = ν = 1, snapshot interval τ = 0.5,
  cut-off 10⁸ events.
- **Purpose:** the same parameters give opposite outcomes, which shows that the outcome
  is random at α ≈ α_c.
- **How the seeds were chosen:** each config's header records its seed rule, fixed in
  advance (D15). The rule takes the first seed in scan order with the wanted outcome. At
  α = 0.48 the scan gave p̂ = 0.54 ± 0.02 from 400 runs.
- **Output:** `results/explore/20261120-critical_{span,contained}-seed*/`, containing a
  GIF, three stills, the state counts and the cluster sizes.
- **Combining results:** none. Each run is shown individually, as an illustration.

**Sample B, prediction: the fine sweep at N = 250 (a group with defined variations).**
- **Config:** `configs/sweeps/fine_N250.toml`.
- **Variations:** β ∈ {0.04, 0.25, 1, 4} × α ∈ {0.40, 0.42, …, 0.60}, which is
  44 grid points, with M = 1000 replications each (44 000 runs).
- **Fixed:** µ = ν = 1, N = 250, base_seed = 103 000 000, cut-off 10⁹ events.
- **Seeds:** replication k at grid point j gets seed s = s₀ + j·M + k (D2), so every run is
  reproducible on its own.
- **Combining results:**
  1. Each run gives an outcome (span, contained or cutoff).
  2. Per grid point: p̂ = spans / terminated, with SE = √(p̂(1−p̂)/n). Cut-off runs are
     excluded and counted (D20).
  3. Per β: a logistic regression on all terminated runs gives α_c = −b₀/b₁, with its SE
     from the delta method (D44).
  4. Cross-checks: a straight-line fit on α < 1 (D55) and A3's interpolation with a
     bootstrap (D45).
  5. Across N (the group of three fine sweeps): a weighted fit α_c = a + b·log₁₀N
     (D56).
- **Result:** α_c = 0.5010 / 0.5036 / 0.5014 / 0.5004 (SE ≈ 0.005) for
  µ/β = 25 / 4 / 1 / 0.25. The trend in N is +0.0006 ± 0.0048 (z = 0.12).

**Sample C, correctness: engine vs the independent reference simulator** (or the
confrontation check as the alternative).
- **Script:** `scripts/verify.jl`, which writes `results/setup/20261120-verify/checks.csv`.
- **Design:** three settings at N = 8:
  - α = 0.3, µ = 1;
  - α = 0.6, µ = 5;
  - α = 1.0, µ = 1, ν = 2.
  Each setting runs 4 000 replications on the engine and 4 000 on the reference (a plain
  Gillespie direct method), with different seeds.
- **Compared quantities:** P(span), mean t_end, mean bites, mean kills (differences).
- **Combining results:** for each quantity, z = (engine − reference) / SE of the
  difference. Pass rule D38: |z| < 2 passes; 2 ≤ |z| < 3 means re-run once with 4× the
  samples; |z| ≥ 3 fails. An "inconclusive" result keeps its label (D39).
- **Result:** all 12 z-values have |z| ≤ 0.81, so all pass.
- **Alternative, the confrontation check:** P(bite) = 1/(1+α). It was inconclusive at
  α = 0.3 (z = −2.03, then −2.19 on the re-run). An investigation with 240 000 runs found
  no bias. It makes a good story about the pass rule.

## Point 3: Experiments background (scenarios and snapshots)

**Scenarios (A2 §3)** and how they became experiments:

| A2 scenario | Concretised as | Generalised as |
|---|---|---|
| Contained (α > α_c) | `contained.toml`: N = 50, a seed chosen by a fixed rule (D15) | The α > 0.5 half of the sweeps: the fraction contained = α (early-extinction figure) |
| Spanning (α < α_c) | `spanning.toml` (seed 1201) | The α < 0.5 half of the sweeps |
| Critical (α ≈ α_c) | `critical_span.toml` and `critical_contained.toml`: same α = 0.48, opposite outcomes | The fine sweep: the whole region around α_c with M = 1000, estimating where p = 0.5 |
| (extra) a large outbreak that is still contained | `critical_branching.toml`, α = 1, seed 7651, outbreak size ≥ 5 % of N² (D29) | The early-extinction analysis (contained within 5 confrontations) |
| All three, on a small lattice (D66) | `configs/presentation/N5/{contained,spanning,critical_span,critical_contained}.toml` (and `N7/`), presentation mode, seeds by the same rules from `scan.jl --presentation --N 5` (same seeds as at N = 50) | — (made smaller, not more general: for showing every event) |

**Snapshots (A4 §3.1; A5 object diagrams):**
- In explore mode, a snapshot is taken at every multiple of τ, plus one at t_end
  (`snapshot_interval`, `capture_snapshots`). The stills come from the first, middle and
  last snapshots, alongside the GIF and `timeseries.csv`.
- The A5 object diagrams (Fig. 1 initial, Fig. 3 contained, Fig. 4 spanning) are
  concretised as exact **test fixtures**, with the A5 §3 example of one bite as an event
  sequence.
- In presentation mode a snapshot is taken after **every real event** (plus the initial
  state), at N = 5. Each frame is then a complete snapshot of a small lattice, which is
  the closest the running code gets to the A5 object diagrams; consecutive frames differ
  exactly in the cells of the event shown in the title (tested).
- Sweeps take no snapshots (A2 §2 batch usage, enforced by the config:
  `capture_snapshots` must be false). They are generalised to the cluster size sampled
  every K events (`cluster_interval`, default N²) and the final counts per replication.

## Point 4: Experiment concepts (class diagram material)

**Paste-ready material for claude.ai (24 Nov):** `docs/EXPERIMENT_LANGUAGE_CLAUDE_AI.md`:
Part A revises section 1 of draft v1; Part B is the class-diagram specification;
Part C the EBNF (abstract, concrete TOML, proposed); Part D the meaning (per-mode
definition blocks backed by A4 Table 4, worked examples); Part E the revisions to
earlier assignments. Decided in the 24 Nov grilling round (Q1–Q17, D72).

Concepts that already exist in code, with their attributes:

| Concept | Code | Attributes and relations |
|---|---|---|
| Experiment (abstract) | the result of `load_config` | `ExploreConfig` or `SweepConfig`; `category` ∈ {explore/batch, setup} |
| ExploreConfig | `src/config.jl` | params: Params; seed: Int; options: RunOptions; category ∈ {explore, setup, presentation}; frames_per_second: Int (D64). Used for both `explore` and `presentation` (D65); `is_presentation(cfg)` |
| SweepConfig | `src/config.jl` | betas: Float64[]; alphas: Float64[]; µ, ν: Float64; N: Int; M: Int; base_seed: Int; options: RunOptions; category |
| Params | `src/types.jl` | β, α, µ, ν, N; κ = α·β derived (D16) |
| RunOptions | `src/config.jl` | cutoff_time, cutoff_events, snapshot_interval τ, cluster_interval K, capture_snapshots, record_diagnostics, debug_checks, snapshot_every_event (presentation) |
| EventRecord | `src/types.jl` | t, kind ∈ {bite, kill, move, conversion}, agent, cell x, cell y; written as `events.csv` in presentation mode |
| Entailed replication | `entailed_replications(cfg)` (D67) | the rows (j, b, a, k, β, α, κ, µ, ν, N, seed) a config denotes; printed by `--dry-run` |
| Animation | `write_animation` (D63) | frames (snapshots), fps, output MP4/GIF; derived from a Series, does not change the run |
| Grid point | (b, a) ↦ j = (b−1)·n_α + (a−1) | one β and one α; 1 SweepConfig has n_β·n_α grid points |
| Replication | `run_replication(params, seed, options)` | seed s = s₀ + j·M + k; 1 grid point has M replications |
| ReplicationResult | `src/replication.jl` | outcome ∈ {span, contained, cutoff}, t_end, event counts, max_cluster, wall time … (one CSV row) |
| Snapshot / Series | `src/replication.jl` | time, state matrix frame, S/E/Z/R counts, cluster sizes (explore only) |
| Grid-point summary | `sweep_summary` → `summary.csv` | n, n_terminated, n_span, p̂, SE, n_cutoff, means |
| Estimate | `estimate_alpha_c` → `estimates.csv` | per β: α_c, SE, CI, k; line and interpolation cross-checks |
| CheckResult | `src/verification.jl` | name, expected, observed, SE, z, n, verdict (pass rule D38) |
| Run folder | `new_run_dir` | `<date>-<name>[-seed<seed>]`; copies of the config and Manifest, versions.txt |

Concepts that the proposed extension (D59) would add: Check / Comparison (reference vs
engine), the mini-experiment over N, the scan with a seed-selection rule (D15), and an
analysis step (estimator, finite-size trend).

Earlier diagrams to stay consistent with: the A5 class diagram (model side) and the
diagram updates listed in `REPORT_NOTES.md` §1 (D11).

## Point 5: Experiment syntax (EBNF material)

The implemented language is a **TOML subset**, validated by `src/config.jl`. These are
the facts an EBNF must capture:
- **Top level:** key = value pairs. `mode` ∈ {"explore", "presentation", "sweep"}
  selects the form.
  Unknown keys are rejected. Giving `kappa` is an error, because α is given instead
  (D16).
- **explore, required:** `mode, beta, alpha, mu, nu, N, seed, snapshot_interval,
  capture_snapshots`.
- **explore, optional:** `cutoff_time, cutoff_events, record_diagnostics,
  debug_checks, category, frames_per_second`.
- **presentation, required:** `mode, beta, alpha, mu, nu, N, seed` (no
  `snapshot_interval` or `capture_snapshots`: snapshots are per event and always kept).
- **presentation, optional:** `cutoff_time, cutoff_events, record_diagnostics,
  debug_checks, frames_per_second` (no `category`: output always goes to
  `results/presentation/`).
- **sweep, required:** `mode, betas, alphas, mu, nu, N, M, base_seed`.
- **sweep, optional:** `cutoff_time, cutoff_events, capture_snapshots (must be false),
  record_diagnostics, debug_checks, cluster_interval, category`.
- **Both modes:** at least one of `cutoff_time` and `cutoff_events` is required.
- **Value rules:**
  - rates (beta, alpha, mu, nu) are numbers; Booleans are rejected;
  - N is an integer ≥ 3; M is an integer ≥ 1; seed and base_seed are integers;
  - cutoff_time and snapshot_interval are finite and > 0; cutoff_events,
    cluster_interval and frames_per_second are integers ≥ 1;
  - booleans are true or false;
  - category is "setup", or omitted.
- **Grids:** `betas` is a non-empty, strictly increasing list of positive numbers.
  `alphas` is the same, **or** a range table `{ start, stop, step }` with step > 0,
  stop ≥ start, and (stop − start)/step a whole number.
- **Semantic constraints:** these go beyond the grammar and belong in point 6:
  - every (β, α) must give valid Params;
  - the largest seed must fit in an Int.
- **Examples:** `configs/sweeps/fine_N250.toml`, `configs/scenarios/critical_span.toml`,
  `configs/presentation/N5/critical_span.toml` and `configs/tests/tiny_sweep.toml`.
- **Command line (not part of the TOML language, but of the interface):**
  `run.jl (--config <file> [--fps n] [--dry-run] | --resume <run folder>)`. `--fps`
  only for explore and presentation; `--dry-run` for every mode.
- **Proposed extension (D59), not implemented yet:** new modes or blocks for checks,
  reference comparisons, the N mini-experiment and the scan. These are to be designed
  together.

## Point 6: Experiment meaning (semantics material)

The implemented rules, ready to be formalised:
- **Explore config:** exactly one replication, run(Params(β, α, µ, ν, N), seed,
  options), with snapshots at t = 0, τ, 2τ, … and at t_end.
- **Presentation config:** exactly one replication, as for explore, with snapshots at
  t = 0 and at the time t_i of every real event i = 1 … n_events (frame i is the state
  just after event i). `frames_per_second` only changes how the frames are played
  back, never the replication: the same seed gives the same run at any speed.
- **Sweep config:** the set of replications
  { (β_b, α_a, k, s_{b,a,k}) | b ∈ 1…n_β, a ∈ 1…n_α, k ∈ 1…M } with
  s = s₀ + ((b−1)·n_α + (a−1))·M + k (D2), all seeds distinct, and κ = α·β (D16).
  That is n_β·n_α·M replications. For the fine N = 250 sweep: 4·11·1000 = 44 000.
- **Range expansion:** { start, stop, step } means
  [start + i·step | i = 0…(stop − start)/step], rounded to 12 digits.
- **Replication:** an exact sample of the CTMC (spec §5, D1). Its outcome is span if S = 0,
  contained if Z = E = 0, or cutoff if a limit was reached first; a terminal outcome wins
  at the limit (D20).
- **Order independence:** results don't depend on the thread count or the execution
  order (round-robin, D41), because each replication depends only on its seed.
- **Derived quantities:**
  - p̂(β, α) = #span / #terminated, excluding cutoffs (D20);
  - α_c(β) from the logistic fit (D44);
  - the finite-size trend across N (D56).
- **Output:** a dated run folder holding the config, the Manifest and the CSV files. A
  resume (D40) uses the folder's copied config, so the entailed set of replications
  can't change.
- **Validity:** a config that breaks any rule in point 5 entails no experiment. It is
  rejected with a `ConfigError` naming the field, before anything runs.
- **Executable semantics (D67):** `run.jl --config <file> --dry-run` validates the
  config and prints the set of replications it entails, without running anything. For
  `configs/sweeps/fine_N250.toml`: 44 000 replications, j = 0 … 43, k = 1 … 1000, seeds
  103 000 001 … 103 044 000, all distinct; first row (j, b, a, k) = (0, 1, 1, 1) with
  β = 0.04, α = 0.4, κ = 0.016; last row (43, 4, 11, 1000) with β = 4, α = 0.6, κ = 2.4.
  A test checks that every printed seed equals the one the sweep uses
  (`replication_seed`, D2). An explore or presentation config entails exactly one row.

## Links to the final report

The report's experimental setup and logic section can cite this assignment for: the
experiment scope (correctness vs prediction), the language and its semantics (how a
config determines exactly which runs happen, and the seed rule), and how results combine
into α_c.

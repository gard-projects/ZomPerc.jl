# Implementation plan

One phase at a time. At the end of each phase: run `Pkg.test()`, commit, update
`docs/REPORT_NOTES.md`, `docs/AI_LOG.md` and `docs/TIME_LOG.md`, summarise for Gard, and
wait for his go-ahead. "Spec" means `docs/MODEL_SPEC.md`.

## Deadlines and schedule

| Date | Deliverable |
|---|---|
| Mon 23 Nov 2026 | Project meeting: show running code (target: Phases 1–4, scenario demo) |
| Mon 30 Nov 2026 | Project meeting: verified model and first results (checks, mini-experiment, pilot sweeps) |
| Fri 27 Nov 2026, 18:00 | Assignment "Reflect on Experiment Language" (2–4 pages; material in `docs/EXPERIMENT_LANGUAGE_NOTES.md`, D59–D62) |
| Fri 4 Dec 2026, 08:30 (upload by 18:00) | Exam Part 2: presentation (10–20 min + Q&A), must show the model in action |
| Fri 11 Dec 2026, 18:00 | Exam Part 1: project report (max 10 pages, Wiseflow) |

Hard requirement for both: a **running model** that can demonstrate **at least 50 % of
the scenarios** described in the assignments (the three scenarios of Assignment 2:
contained, spanning, critical). Aim for all three.

### Progress

No fixed day-by-day schedule (Gard, 17 Nov): work proceeds as fast as each day allows,
aiming to have all code (Phases 1–7) written by Sun 22 Nov, with Phases 1–4 as the
minimum for the 23 Nov meeting. Phases are still done one at a time with tests, commit,
logs and a summary; how many phases are reviewed together is decided per day. This
table is updated at the end of every phase.

| Phase | Status | Completed | Commit | Notes |
|---|---|---|---|---|
| 0 Environment check, decisions | **done** | 17 Nov | `eb5477c` | D1–D16 decided (plan asked for D1–D4) |
| 1 Skeleton, types, config | **done** | 19 Nov | `37c6385` | 162 tests; `run.jl` validates configs, simulation not yet wired |
| 2 Lattice, state matrix, rates | **done** | 19 Nov | `4ec3d31` | 407 tests; Λ = 6.0, 5.5, 0.0, 126.0 fixtures pass; D17–D19 decided |
| 3 Event engine, replication | **done** | 19 Nov | `90ee1e0` | 2110 tests; D20 decided; fuzz 3120 runs with all checks, 0 violations |
| 4 Explore mode, scenario demos | **done** | 20 Nov | `69df5f2` | 2282 tests; demo runs all scenarios with one command (44 s); D21–D31 decided; early-extinction finding; accepted by Gard (GIFs reviewed 20 Nov) |
| 5 Statistical verification | **done** | 20 Nov | `15015ef` | 2490 tests; verify.jl: 10 of 11 checks pass, confrontation α = 0.3 inconclusive → no bias in 240 000 runs; D35–D38 |
| 6 Batch mode | **done** | 20 Nov | `67944a8` | 2515 tests; 1 vs 8 threads identical; interrupt + resume without duplicates; D39–D42 |
| 7 Analysis and figures | **done** | 21 Nov | `8f68682` | 2536 tests; logistic fit recovers synthetic α_c, k; D43–D46 |
| 8 Experiments (with Gard) | **done** | 22 Nov | (this commit) | 2541 tests; mini-experiment → N = 250; 5 production sweeps (199 200 runs, 0 errors, 0 cut-offs); α_c ≈ 0.50 for all µ/β and N; D47–D58 |

Original schedule (17 Nov, before the meeting dates were known; kept for the report's
"plan versus time spent"):

| Dates | Work | Milestone |
|---|---|---|
| 17–19 Nov | Phase 0, decisions D1–D4, Phase 1 | design fixed |
| 20–24 Nov | Phases 2–3 | exact replication engine with tests |
| 25–27 Nov | Phase 4 (scenario demos and explore mode) | **demo-ready**: all three scenarios run |
| 28 Nov–1 Dec | Phases 5–6 (statistical checks, batch mode) | verified model, sweeps possible |
| 1–3 Dec | Phase 7 (analysis), pilot sweeps, N mini-experiment, slides | presentation 4 Dec |
| 4–7 Dec | Phase 8: fine sweeps (≤ 24 h each), finite-size check | final data by 7 Dec |
| 8–11 Dec | Report writing, figure polish | submit 11 Dec |

The fine sweep must **start by 6 Dec** at the latest to leave time for the report. Phases
4 and 5 are ordered so that the presentation never depends on the batch pipeline.

## Phase 0 — Environment and API check (no model code yet)

1. Check the Julia version; create the project environment; add the packages listed in
   CLAUDE.md. Commit `Project.toml` and `Manifest.toml`.
2. Read the installed Agents.jl docstrings for `EventQueueABM`, `AgentEvent`,
   `add_event!`, `abmqueue`, `abmtime`, `step!` (EventQueueABM methods),
   `autogenerate_on_add` / `autogenerate_after_action`, `remove_agent!`,
   `GridSpaceSingle` (`periodic`, `metric`), `nearby_positions`, `move_agent!`.
3. Answer in writing, with throwaway scripts in `scratch/` (gitignored) where needed:
   - Can a queued event be cancelled or updated? What happens to queued events of a
     removed agent?
   - With auto-generation, are propensities frozen at scheduling time?
   - Does `GridSpaceSingle(...; periodic = true, metric = :manhattan)` give exactly the 4
     von Neumann neighbours with `nearby_positions(pos, model, 1)`, also at the boundary?
   - Can `step!` run until a condition (terminal checks) and until a time (snapshots)?
4. Present decision **D1** (spec §5) with the findings and a rough cost estimate for
   option A's null firings. Also raise **D2, D3, D4**.

Record the findings in `REPORT_NOTES.md` under "Experience with the tool". **Stop until
Gard has decided D1–D4.**

## Phase 1 — Package skeleton, types, configuration

- Module; types `CellState` (S, R, O), `Mode` (E, Z), agent type, `Params`,
  `InvariantViolation`.
- TOML parsing for both modes into typed config structs; field-by-field validation
  (spec §7 Level 1); α grid expansion; κ = α·β; seed function per D2.
- `run.jl` with ArgParse (`--config`), dispatching on `mode`.

Acceptance: tests for valid configs, every invalid field, grid expansion, seed formula,
seed uniqueness across a whole sweep.

## Phase 2 — Lattice, state matrix, rates

- Neighbours with periodic wrap; N_S(x), N_R(x); regime classification (Table 1).
- One function per event effect (Table 2), each checking precondition and legal
  transition; counters S, E, Z, R kept incrementally; Λ from scratch (tests) and
  incrementally if D1 needs it; consistency checks per D4.

Acceptance: the four fixtures of spec §9.1 (Λ = 6.0, 5.5, 0.0, 126.0 and counts), all
legal and illegal transitions, regime classification.

## Phase 3 — Event engine and replication

- Scheduler per D1, including the affected-agents logic of spec §4 Table 3.
- `run_replication(params, seed; capture, diagnostics)` → result struct (outcome, t_end,
  event counts, max cluster size, wall time). Terminal checks after every event; cut-offs.
- Optional event trace (reproducibility tests, debugging).

Acceptance: same seed ⇒ identical trace hash; termination on small lattices; fuzz test
with the full consistency sweep after every event for N = 3..10 over many seeds.

## Phase 4 — Explore mode and scenario demos (presentation-critical)

- Clusters (spec §8) per D3, tested on the fixtures (spanning: [7]).
- Snapshots every τ; CSV of counts and cluster sizes; state-count plot; GIF of the
  lattice in four colours (S, E, Z, R) with a legend and the current t in the title.
- Run folders, config copy, package versions (spec §13).
- **Scenario configs** in `configs/scenarios/`, one per Assignment 2 scenario:
  - `contained.toml` — α clearly above the threshold;
  - `spanning.toml` — α clearly below;
  - `critical.toml` — α near the threshold (use a rough estimate from a quick small
    sweep; refine once the pilot sweep exists).
  Each has a fixed seed, so the demo is reproducible. Seeds may be chosen so the run
  shows the behaviour described in Assignment 2; record in `REPORT_NOTES.md` how they
  were chosen (this is honest only if the report says so).
- **Critical scenario demo** must also show the *signature* of criticality from
  Assignment 2 §3.3: the same α with two seeds, one spanning and one contained, plus a
  small batch (e.g. M = 100) giving p̂ ≈ 0.5.
- `scripts/demo.jl` (or a `--scenario` flag) runs all three scenarios with one command
  on a lattice small enough to finish in seconds (N ≈ 50–100). Test it after a fresh
  Julia start and report the time including compilation; if it is too slow for a live
  demo, propose precompilation (e.g. a PrecompileTools workload) and pre-rendered GIFs
  as a fallback.
- For each scenario, write in `REPORT_NOTES.md` a short **expectation vs result** entry:
  what Assignment 2 predicted (trigger, processing, output) and what the run showed,
  with the figure/GIF paths.

Acceptance: all three scenarios produce their outputs with one command; Gard has seen
the GIFs and agrees they match (or explains) the Assignment 2 descriptions.

## Phase 5 — Statistical verification

Tests from spec §9.2 items 1–4 with modest sample sizes so the suite stays under a few
minutes; heavier versions behind `ZOMPERC_LONG_TESTS=1`. Write observed vs expected
values with their SE to `results/setup/verification/` and summarise them in
`REPORT_NOTES.md` under "Evidence of correctness" (a table the report can reuse).

Acceptance: all checks within ≈ 2 SE; Gard has seen the numbers.

## Phase 6 — Batch mode

- Threaded execution over (j, k), per-replication models and RNGs.
- Append-per-replication CSV with a lock; resume by skipping recorded (j, k).
- Per-(β, α) summary (p̂, SE, cut-off count, means).

Acceptance: a tiny sweep (N = 20, 2 β, 5 α, M = 20) completes; killing and restarting
resumes without duplicates; 1 and 8 threads give identical outcomes.

## Phase 7 — Analysis and figures

- Logistic fit (GLM.jl): α_c, SE (delta method), slope k. Interpolation cross-check with
  bootstrap CI.
- Figures: p̂(α) per β with SE bars and α_c line/band; α_c vs µ/β; correlations of
  per-replication outputs with α and β.
- `analyse.jl results/batch/<id>` regenerates all tables and figures from a run folder.
- Report-ready figures: PDF output, readable at half page width, consistent colours.

Acceptance: on synthetic data from a known logistic curve, the fit recovers α_c and k
within their SEs; on the tiny sweep both estimates agree.

## Phase 8 — Experiments (with Gard)

- Mini-experiment over N (spec §14) under `results/setup/`: wall time per replication
  near the threshold, memory, events per run; largest feasible N for 192 core-hours.
  If the schedule cannot fit the full budget, propose a smaller sweep that finishes by
  7 Dec and say what precision it gives up.
- Pilot sweep per β; propose the fine interval and M.
- Gard chooses N, β values, fine grid and M; then the real sweeps; finite-size check
  for two or three N values if time allows.

# Decision log

Decisions made during implementation. Newer entries override `MODEL_SPEC.md` where they
conflict. Format:

```
## Dn — <title>   (YYYY-MM-DD, decided by Gard)
Question: ...
Options considered: ...
Decision: ...
Consequences for the spec/report: ...
```

## Open

(none)

## Decided

## D2 — Seed index across (β, α)   (2026-11-17, decided by Gard)
Question: in s_{j,k} = s0 + j·M + k, does j index α only or (β, α) pairs?
Options considered: j over α only (every β reuses the same seeds, i.e. common random
numbers); j over (β, α) pairs jointly.
Decision: j indexes (β, α) pairs jointly, j = (b−1)·n_α + (a−1) with b = 1..n_β and
a = 1..n_α in config order; k = 1..M. Every seed in a sweep is unique. Each sweep config
(pilot, fine, mini-experiments) has its own `base_seed`, so different sweeps do not
reuse seed numbers.
Consequences for the spec/report: replaces OPEN (D2) in spec §10. Matches A3 §1.3's
"every replication is therefore unique". The seed is recorded per replication; resume
skips recorded (j, k). Changing the order of `betas`/`alphas` in a config changes j, so
a resumed sweep must use the copied config in its run folder.

## D3 — When clusters are measured   (2026-11-17, decided by Gard)
Question: a cluster search after every event is too expensive; when is the maximum
cluster size measured in batch mode?
Options considered: (a) every τ of simulated time; (b) only at the end of the run;
event-count sampling.
Decision: explore mode measures at every snapshot (every τ of simulated time, needed for
the GIF). Batch mode measures every K real events (`cluster_interval`, default K = N²)
and once at the end of the run. The search runs over agent cells only (BFS from agents,
O(E + Z)).
Reasons: (b) gives 0 for every contained run, since clusters consist of living agents
only. (a) makes the number of samples depend on the absolute rates: multiplying all
rates by c gives the same event sequence c times faster, so larger β would be sampled
more coarsely, biasing the correlation of max cluster size with β. Event-count sampling
is invariant under rate scaling.
Consequences for the spec/report: replaces OPEN (D3) in spec §8. The reported maximum
cluster size is a lower bound on the true maximum, sampled every K events. Our cluster
(connected E/Z cells with ≥ 1 Z, size ≥ 2) is not the outbreak size s of Alemi et al.
§IV, so the two are not comparable.

## D9 — Static-lattice (µ = 0) validation   (2026-11-17, decided by Gard)
Question: A3 §3.3 planned to validate by setting µ = 0 and large ν and recovering
Alemi's α_c; A4 made µ = 0 invalid and the spec dropped the check silently.
Options considered: (a) drop it, keep Alemi's α_c as a reference only; (b) optional
test-only static-limit check: µ = 0, ν large (e.g. 1000·β), run ends when no Z–S
contact remains, estimate the α at which an outbreak wraps around the lattice with
probability ½ for several N; it should approach ≈ 0.437 as N grows.
Decision: (a) in the main plan; (b) as an optional Phase 5 extra, only if the schedule
allows after Phase 6.
Reasons: Alemi et al. (§IV, Fig. 7) find α_c from the power-law distribution of
outbreak sizes on a static 2048² lattice, not from a span crossing; with µ = 0 our span
definition (S = 0) is rarely reached (A4 §3.2). (b) would still test the bite/kill
mechanics against a known value, approximately (exposed cells are briefly inert).
Consequences for the spec/report: the report states why the A3 validation was dropped
and that the Alemi value is a reference, not a target.

## D11 — Agent attributes   (2026-11-17, decided by Gard)
Question: D1 and the latent-period check need agent data not in the A5 class diagram.
Decision: one agent type `GridAgent{2}` (id, pos) with `mode::Mode`,
`t_next::Float64` (absolute time of its one valid pending event), `rate::Float64`
(rate that pending time was drawn or rescaled with) and `t_created::Float64` (bite
time; always stored, written out only when `record_diagnostics = true`).
A parked (Blocked) zombie has `rate = 0` and `t_next = Inf`. The initial zombie has
`t_created = 0`. The lattice also holds event counters (bites, kills, moves,
conversions).
Consequences for the spec/report: Gard chose to update all diagrams: Agent class of
A5 Fig. 2 gains `t_next`, `rate`, `t_created`; Lattice gains the event counters; object
diagrams A5 Figs. 1, 3, 4 show the new values; OCL gains rate, pending-time and counter
invariants. Exact content in REPORT_NOTES.md §1 "Diagram updates".

## D14 — Own event loop instead of `run!`   (2026-11-17, decided by Gard)
Question: A3 §3.1 says outputs are collected with Agents.jl's data collection (`run!`).
Options considered: `run!`; `run!` with a termination flag set in the event action;
own loop.
Decision: own loop in `run_replication`, used in both modes: `step!(model)` (exactly one
event) with the next event time read from `abmqueue(model)`; snapshots at exact
multiples of τ (the state left by the last event before that time, A4 §3.1); terminal
checks after every event; cluster measurement every K events (D3); output via
DataFrames.jl / CSV.jl.
Reasons: for an `EventQueueABM`, `run!` advances in fixed `dt` chunks (default 0.01) and
checks the stop condition and `when` only at chunk boundaries, so (1) termination is
detected up to `dt` late (wrong time to termination, events counted past the terminal
state, final state not the terminal state), (2) snapshots drift instead of falling at
multiples of τ, (3) every-K-events sampling is only approximate, (4) `dt` must be tuned
to the rates, (5) batch mode needs per-replication rows with append and resume, which
`run!`/`ensemblerun!` do not provide, (6) two code paths would break "the same
replication code runs in both modes" (A2 §2, spec §10).
Consequences for the spec/report: a change from A3 §3.1; an "experience with the tool"
item; the loop is a non-obvious-code item.

## D15 — How scenario seeds are chosen   (2026-11-17, decided by Gard)
Question: a demo run is one random sample; how are the seeds of the scenario configs
chosen without cherry-picking?
Options considered: (a) a fixed seed chosen blind; (b) the first seed, in order, whose
run matches the A2 scenario under criteria fixed in advance; (c) hand-picked by eye.
Decision: (b). Seeds are tried in order 1, 2, …; the first run matching the criteria is
used. Criteria: contained — contained with ≥ 1 conversion (A2 §3.1); spanning — spans
(A2 §3.2); critical — at the scan's critical α, the first spanning seed and the first
contained seed whose maximum cluster size reached ≥ 5 % of N² before dying out (A2 §3.3
"large, ragged, holey region"; excludes early extinctions). The report also gives the
fraction of contained runs at that α that reached this size.
For each scenario the report gives: the rule, the number of seeds skipped, and from the
scan at that α the probability of the outcome (p̂ with SE) and of matching the scenario
trace, plus where the α lies relative to the estimated α_c. These numbers are
recomputed once the fine sweep gives the final α_c.
Consequences for the spec/report: REPORT_NOTES §5 records this per scenario. Reason:
the presentation and report must show the scenarios defined in A1/A2, and the
probabilities show how typical each shown run is.

## D12 — GIF rendering   (2026-11-17, decided by Gard)
Question: A3 §2.1 names `abmvideo`, A3 Table 1 names a CairoMakie PNG sequence → GIF.
Decision: render with CairoMakie `record` from the snapshots stored by the replication
(S/R from the state matrix, E/Z from the agents, t in the title). `abmvideo` is not
used: it steps the model itself in fixed `dt` chunks, does not stop at the terminal
state, and would need a second run to match the CSV.
Consequences for the spec/report: follows A3 Table 1; A3 §2.1's `abmvideo` mention is a
change.

## D13 — Rate-scaling check: seeds   (2026-11-17, decided by Gard)
Question: same or different seeds for the rate-scaling check (spec §9.2 item 3)?
Decision: both. (a) Unit test with the same seeds: multiplying β, κ, µ, ν by c gives
the same outcome and event sequence, with times divided by c (up to floating-point
rounding). (b) Phase 5 statistical check with different seeds: p̂ within ≈ 2 SE and
mean time to termination divided by ≈ c (A4 §3.3).
Consequences for the spec/report: (b) goes in the correctness evidence table; (a) is a
test-suite item.

## D16 — α, not κ, in explore configs   (2026-11-17, decided by Gard)
Question: A3 §2.1 has the explore config give κ; sweeps and the scenario definitions
(A2 §3) use α.
Options considered: (a) κ only (A3 literal); (b) α only, κ = α·β derived, as in sweeps;
(c) exactly one of α or κ.
Decision: (b). Explore and sweep configs both take β and α (`alpha`); κ = α·β is derived
when the config is parsed. Internally the model uses the rates β, κ, µ, ν; α is kept as
given for labelling and output. Run folders and outputs record β, κ and α.
Consequences for the spec/report: change from A3 §2.1 (explore input was κ), noted
under "changes made during implementation". Scenario configs state their α directly.

## D17 — State matrix and GridSpaceSingle both record occupancy   (2026-11-19, decided by Gard)
Question: `GridSpaceSingle` already knows which cells hold an agent; the state matrix
M also marks them O, so occupancy is stored twice (A4 argued for a single owner per
piece of information).
Options considered: (a) keep both as in the spec; (b) M stores only S/R, O read from
the space; (c) own id matrix instead of `GridSpaceSingle`.
Decision: (a). M owns S/R/O; the space owns which agent is where. The overlap is
exactly the A5 OCL invariant `Consistency` (M(x) = O ⇔ an agent is at x), checked on
the touched cells after every event and fully at the end of each replication (D4).
Consequences for the spec/report: no spec change. Report: the overlap is deliberate
and is what makes Invariant 2 checkable at runtime.

## D18 — Meaning of `capture_snapshots` in explore mode   (2026-11-19, decided by Gard)
Question: what does `capture_snapshots = false` change in explore mode?
Options considered: (a) the flag controls output files only; (b) with `false`,
clusters are sampled every K events as in sweeps; (c) explore always captures and the
flag is removed from explore configs.
Decision: (a). In explore mode clusters are sampled every τ regardless of the flag
(D3), and the run statistics (outcome, time to termination, max cluster size, event
counts) are always produced. The flag only decides whether the PNG/GIF, the
time-series CSV and the state-count plot are written (A3 §2.1). Cluster measurement
never draws random numbers, so the same seed gives the same run with the flag on or
off.
Consequences for the spec/report: matches A3 §2.1; `snapshot_interval` is required in
every explore config.

## D19 — No snapshots in sweeps   (2026-11-19, decided by Gard)
Question: may a sweep config set `capture_snapshots = true`?
Decision: no; the config is rejected (A2 §2: batch usage has capture_snapshots set to
False). To look at one replication of a sweep, run its seed in explore mode; the same
seed gives the same run.
Consequences for the spec/report: none (follows A2); implemented in Phase 1.

## D20 — What happens at a cut-off   (2026-11-19, decided by Gard)
Question: spec §6 says "stop when t exceeds cutoff_time or the number of (real) events
exceeds cutoff_events"; the exact rules were open.
Decision:
1. Time cut-off: before each event the loop looks at the next event time; if it is
   later than `cutoff_time`, the run stops without that event, the clock is set to
   `cutoff_time`, outcome `cutoff`. No recorded time lies past the cut-off.
2. Event cut-off: only real events (bite, kill, move, conversion) count; skipped
   out-of-date queue entries (D1) do not. If the event that reaches the limit also makes
   the state terminal, the terminal outcome wins; only an undecided run is `cutoff`.
3. A cut-off run records everything a normal run records (counts, event counters, max
   cluster size, wall-clock time), with `t_end` = time it stopped. It is excluded from
   p̂ and reported separately per grid point (spec §6).
Consequences for the spec/report: the number and fraction of cut-off runs are a
diagnostic in their own right, e.g. in the N mini-experiment (spec §14) to recognise
lattice sizes or configurations that do not finish within the budget, and when
choosing configs.

## D10 — Reference value of α_c   (2026-11-17, decided by Gard)
Question: spec §9.3 (copied from A4 §3.3) gave α_c = 0.437344654(21).
Decision: use the paper's value, α_c = 0.43734613(57) (Alemi et al. 2015, §IV and
Fig. 7). Spec §9.3 corrected.
Consequences for the spec/report: the report cites 0.43734613(57); A4's figure was a
transcription error.

## D1 — Event-scheduling mechanism   (2026-11-17, decided by Gard)
Question: Agents.jl 7.1.0's `EventQueueABM` cannot cancel or update a queued event
(the queue is a heap of (agent id, event index) ⇒ time; events of removed agents are
skipped), and its auto-generation freezes rates at scheduling time, which is inexact.
Options considered: A. thinning with Λ_max = 4(β+κ)+µ (exact, but ≈ 95–99 % null
firings for engaged zombies at the placeholder rates); B. own Next-Reaction scheduler
(drops `EventQueueABM`, adds DataStructures.jl); C. Next-Reaction inside
`EventQueueABM` with lazy deletion.
Decision: C, with Gibson–Bruck rescaling of pending times (sub-option ii).
- `autogenerate_on_add = false`, `autogenerate_after_action = false`; events are
  scheduled manually with `add_event!(agent, event_idx, Δt, model)`.
- One clock per agent. A zombie's clock has total rate
  a(x) = (β+κ)|N_S(x)| + µ·1{N_R(x) ≠ ∅}; when it fires, bite / kill / move is chosen
  with probabilities β|N_S|/a, κ|N_S|/a, µ·1{N_R≠∅}/a. An exposed agent's clock has
  rate ν.
- The agent stores the absolute time of its one valid pending event. An "update" pushes
  a new entry and overwrites the stored time; the old entry stays in the heap and its
  action returns immediately when `abmtime(model)` differs from the stored time.
- When a zombie's rate changes from a_old to a_new > 0 at time t, its pending time is
  rescaled: t_new = t + (a_old/a_new)(t_old − t) (Gibson & Bruck 2000). A fresh
  exponential is drawn only when there is no pending time to rescale (new or
  unblocked zombie, after the zombie's own event fires). a_new = 0 parks the zombie
  (Blocked) with no valid event.
Consequences for the spec/report: replaces the OPEN (D1) block of spec §5. Report:
`EventQueueABM` is used as clock, event queue, agent container and space, but not its
propensity-based auto-generation (state why). The lazy-deletion work-around is an
"experience with the tool" item and a non-obvious-code item. Assignments 4 and 5's
"Next-Reaction" description stays accurate. Agent gains a field (pending event time)
that is not in the A5 class diagram. No null firings, so spec §11's "null firings if
D1 = A" does not apply.

## D4 — Which consistency checks run, and when   (2026-11-17, decided by Gard)
Question: the full Level-2 consistency sweep is O(N²) and too expensive after every
event in large sweeps.
Options considered: spec proposal (counters every event, full sweep at snapshots and
end of replication); full sweep after every event; per-invariant split below.
Decision: per invariant:
- Invariant 1 (termination): enforced by the cut-offs (simulated time, real events);
  cut-off runs counted per grid point (expected ≈ 0).
- Invariant 2 (single occupancy): after every event, check the ≤ 2 touched cells
  against agent positions (O(1)); full matrix–agent sweep at the end of every
  replication and at every snapshot; after every event only when `debug_checks = true`
  (tests and fuzzing).
- Invariant 3 (no simultaneous events): structural (sequential event loop) plus a check
  that t never decreases (O(1)).
- Invariant 4 (legal transitions) and event preconditions: the guard on every
  state-matrix change (O(1)).
- Level-2 counters (S + E + Z = N² − R, R = kills, S non-increasing, R non-decreasing):
  after every event (O(1)).
- Criterion 5 (estimator soundness): after a sweep, in the analysis, not per
  replication.
Consequences for the spec/report: replaces OPEN (D4) in spec §7. Report: the per-event
local check plus induction from a consistent initial state covers Invariant 2; the
full sweep is a safety net.

## D6 — InvariantViolation during a batch sweep   (2026-11-17, decided by Gard)
Question: does a violation stop only the replication or the whole sweep?
Options considered: abort the sweep; mark the replication `error` and continue.
Decision: abort the whole sweep. Before stopping, write j, k, seed, the error and the
last events to `errors.log` in the run folder so the run can be replayed from its seed.
Consequences for the spec/report: a violation is a bug that must be patched; rows
produced by the same code are not trusted.

## D7 — Serial scan in Phase 4 for the critical scenario   (2026-11-17, decided by Gard)
Question: `critical.toml` needs α ≈ α_c, but batch mode is only built in Phase 6.
Options considered: reorder phases; minimal serial scan in Phase 4.
Decision: `scripts/scan.jl` in Phase 4: plain loop over α calling `run_replication`
(small N, M ≈ 50–100, no threads, no resume). It locates the critical α, finds the two
demo seeds (one spanning, one contained) and gives the p̂ ≈ 0.5 evidence. Phase 6
replaces it for real sweeps.
Consequences for the spec/report: implementation-plan change only; the report must say
how the demo seeds were chosen.

## D8 — Entry points: run.jl and scripts/   (2026-11-17, decided by Gard)
Question: where do the demo, scan and analysis live?
Options considered: more modes in `run.jl`; thin scripts in `scripts/`.
Decision: `run.jl --config` is the simulation interface (A3) with
`mode ∈ {"explore", "sweep"}` and `category` (`"setup"` sends output to
`results/setup/`, used for pilot sweeps and the N mini-experiment). A sweep runs the
analysis automatically when it finishes (A3 §2.1). `scripts/demo.jl` (all scenarios,
one command, for the presentation), `scripts/scan.jl` (D7) and
`scripts/analyse.jl <run folder>` (regenerate tables and figures) are thin wrappers
with no model logic; all model logic lives in `src/`.
Consequences for the spec/report: the scripts are additions to the A3 interface, not
replacements.

## D5 — Name of the exploratory results folder   (2026-11-17, decided by Gard)
Question: the repo had `results/exploratory/`, while spec §13 and CLAUDE.md use
`results/explore/`.
Options considered: keep `exploratory/` (the wording of Assignment 2's "Exploratory
single-run usage"); rename to `explore/` (matches spec §13, CLAUDE.md and
`mode = "explore"`).
Decision: rename to `results/explore/`.
Consequences for the spec/report: none for the model. The report can still call it
"exploratory usage" (Assignment 2); the folder name follows the config mode.

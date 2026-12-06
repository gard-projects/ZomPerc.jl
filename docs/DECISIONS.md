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

## D21 — Purpose after the early-extinction finding   (2026-11-20, decided by Gard)
Finding (scratch scans before Phase 4, Phase 3 engine): p̂(α) ≈ 1 − α for α < 1 and
≈ 0 for α ≥ 1; the same for N = 20, 50, 100, for β = 0.25, 1, 16 (µ/β = 100 … 1.6) and
for µ = 25, 1, 0.05; every contained run died within its first few events (median 0
bites, at most 18). Explanation: zombies move through R cells (A2), so an outbreak that
survives early stochastic extinction is never walled in and always takes over; the
extinction probability of one zombie's lineage is α (Alemi et al. Eq. 32–33), hence
p_span ≈ 1 − α and α_c ≈ 0.5. The static-lattice percolation threshold (0.437) applies
only for µ = 0, which A4 excludes.
Options considered: (a) keep the model, report the finding, sweeps estimate α_c and
test p ≈ 1 − α; (b) change the model so R blocks movement (percolation-type threshold,
new terminal rule, changes to A2/A4 and Phases 2–3); (c) redefine "span" (does not help:
survival implies takeover).
Decision: (a). The main purpose stays A2's: estimate α_c (spanning probability 0.5)
with uncertainty. Dependence on parameters (µ/β, ν/β), lattice size N, cut-offs and
cluster behaviour are secondary questions. Spec §1 reworded accordingly.
Consequences for the spec/report: a central result and discussion point of the report
(REPORT_NOTES §0 "Purpose and the early-extinction finding"). Affects the critical
scenario (no late containment; D15's 5 % criterion must be revisited), the α values of
the scenarios, and the Phase 7 fit (the curve is close to linear, not logistic) — to be
settled in the next rounds.

## D22 — GIF plus stills instead of a PNG sequence   (2026-11-20, decided by Gard)
Question: A3 Table 1 lists a PNG image sequence compiled into a GIF (100–600 frames per
run).
Decision: write the GIF and three stills (first, middle, last snapshot) as PNG (slides)
and PDF (report); no full PNG sequence.
Consequences for the spec/report: change from A3 Table 1.

## D23 — Colours of S, E, Z, R   (2026-11-20, decided by Gard)
Decision: S white (#FFFFFF), R black (#000000); E and Z share a red hue because they are
the same individual before and after conversion: E light red (#F4A3A3), Z intense dark
red (#B2182B). A legend is shown in the GIF and the stills. (Close to Alemi et al.
Fig. 6: susceptible white, zombie red, removed black.)
Consequences for the spec/report: none beyond the figures.

## D24 — α of the contained and spanning scenarios   (2026-11-20, decided by Gard)
Decision: `configs/scenarios/spanning.toml` α = 0.2 (p_span ≈ 0.8),
`configs/scenarios/contained.toml` α = 0.8 (p_span ≈ 0.2), symmetric around
α_c ≈ 0.5 (D21). Seeds per D15 (contained: ≥ 1 conversion, A2 §3.1).

## D25 — Demo parameters   (2026-11-20, decided by Gard)
Decision: N = 50, β = 1, ν = 1, τ = 0.5 for all scenarios (a spanning run takes ≈ 0.3 s
and gives 100–180 frames). µ does not change p_span (D21) but changes how the outbreak
looks; it is chosen after comparing GIFs at µ = 25 and µ = 1. Requirement from Gard: the
demo must show the intended simulation behaviour and how the theory (D21) works in
practice.

## D26 — Reference line 1 − α in p̂(α) plots   (2026-11-20, decided by Gard)
Decision: every p̂(α) plot (scan, sweeps) shows the dashed prediction 1 − α, labelled
"early extinction (Alemi et al. Eq. 33)".

## D27 — `scripts/scan.jl`   (2026-11-20, decided by Gard)
Decision: a fast threaded α scan at the demo parameters (D25): α = 0.05, 0.10, …, 0.95
plus 1.0 and 1.2, M = 100 per α, output to `results/setup/scan-<id>/` (CSV per run,
p̂ ± SE table, p̂(α) plot with the 1 − α line, D26). Uses: (1) the α of `critical.toml`
(0.5 crossing by linear interpolation), (2) the seeds of all scenario configs (D15),
(3) the evidence for the critical scenario (p̂ ≈ 0.5 ± SE) and each scenario's outcome
probability (D15), (4) a p̂(α) plot for the 23 Nov meeting. Re-run whenever the demo
parameters change. Not used for the final α_c estimate (sweeps, Phases 6–8).

## D28 — Three scenarios plus an illustration at α = 1   (2026-11-20, decided by Gard)
Question: in our model the critical scenario's coin flip (A2 §3.3 definition, α ≈ α_c)
occurs, but A2's expected picture of it ("large, ragged, holey region" that stalls and
breaks through) does not: at α ≈ 0.5 contained runs die within a few events and
spanning runs grow steadily (D21). That picture appears at α ≈ 1 (β = κ, the critical
point of the branching process), where long outbreaks rise and fall and are still
contained; by A2's inequality α = 1 > α_c belongs to "contained".
Options considered: (i) three scenarios only, mismatch explained in the report; (ii)
three scenarios plus one extra illustration at α = 1, labelled as not a scenario.
Decision: (ii). Scenarios exactly as A2 defines them (contained α = 0.8, spanning
α = 0.2, critical at the scan's α_c ≈ 0.5 with two seeds and p̂ ≈ 0.5). Extra
illustration `configs/scenarios/critical_branching.toml` at α = 1: seed = first
contained run whose max cluster reached ≥ 5 % of N² (this replaces the 5 % criterion
D15 had attached to the critical contained run, which cannot occur at α_c).
Consequences for the spec/report: the report states that the intended "ragged
cluster" is not produced at the critical threshold, backed by experiment (scan,
contained runs ≤ 18 bites at α < 1; the α = 1 illustration) and theory (branching
argument, D21). (corrected 6 Dec after checking against results/: the "≤ 18 bites at α < 1" does not hold.
Contained runs at α ≤ 0.5 reach at most 31 bites in the scan (N = 50) and 20–45 in the
sweeps; near α = 1 they grow much larger, e.g. 1 112 bites at α = 0.95 in the scan and
1 287 in wide N = 250. The conclusion stands: at α_c the fate is decided early.)

## D29 — Criterion of the α = 1 illustration: outbreak size   (2026-11-20, decided by Gard)
Question: D28 picked the α = 1 illustration as the first contained run whose max
cluster reached ≥ 5 % of N². In 5 100 runs (N = 50, µ = 25) none did: at α = 1 every
kill leaves an R cell inside the outbreak region, so clusters (E/Z cells only, A2 §1)
stay ≤ 30 cells even when 1 953 individuals were bitten (same at µ = 1).
Options considered: (a) outbreak size: n_bites ≥ 5 % of N²; (b) cluster criterion
with a smaller threshold.
Decision: (a). The illustration is the first contained run (in scan order) with
n_bites ≥ 5 % of N² (125 at N = 50); 4.4 % of contained runs at α = 1 qualify. This is
the outbreak size s of Alemi et al. §IV.
Consequences for the spec/report: replaces D28's cluster criterion. Report: our
cluster definition (A2: E/Z cells, R excluded) stays small even in large outbreaks,
because kills leave R cells inside the outbreak region; outbreak size (bites) is the
better measure of how far an outbreak got.

## D30 — µ = 1 for the demo scenarios   (2026-11-20, decided by Gard)
Question: which µ for the demo (D25)?
Facts (N = 50, α = 0.2, 200 runs per µ): p̂ = 0.75–0.81 for µ = 0.1, 1, 5, 25, 100 (all
within noise); mean time to termination 58.6–62.2; events per spanning run 8.7·10³,
3.6·10⁴, 1.6·10⁵, 7.7·10⁵, 3.1·10⁶ (moves 37 % → 99.8 %). The two GIFs at µ = 25 and
µ = 1 look alike. Reason: zombies can only move into R cells, which exist only behind
the front, so movement shuffles zombies inside the outbreak region and the front
advances only by bites.
Decision: µ = 1 for all demo scenarios (re-run `scan.jl --mu 1`). µ for the sweeps is
decided in Phase 8; µ mainly changes the cost there.
Consequences for the spec/report: the µ comparison and its explanation are a result
for the secondary question on parameter dependence.

## D31 — Lattice pictures centred on the initial zombie   (2026-11-20, decided by Gard)
Question: the seed cell is uniform over the lattice, so on the torus an outbreak is
usually drawn split into two (seed near an edge) or four (near a corner) pieces.
Decision: every frame (GIF and stills) is drawn shifted periodically so that the
initial zombie's cell is in the centre; axes are labelled as offsets from that cell and
the caption says so. A change of view only: the simulation, the CSV coordinates and
all results are unchanged (a torus has no edges; centring chooses the cut furthest
from the seed).
Consequences for the spec/report: figure captions mention the centring.

## D32 — Scan precision: M = 400   (2026-11-20, decided by Gard)
Question: with M = 100 per α the scan's p̂ has SE ≈ 0.05, so its α_c (0.519) is only
known to ±≈0.05; at α = 0.52 the critical batch gave p̂ = 0.62 ± 0.05.
Decision: `scripts/scan.jl` uses M = 400 per α (SE ≈ 0.025, ≈ 1.5 min). The scenario
seeds are regenerated with the same rules (D15, D24, D28, D29). Gard: lower standard
errors make the estimates more precise; presentation time is not a constraint.
Consequences for the spec/report: replaces M = 100 in D27.

## D33 — Run folder names   (2026-11-20, decided by Gard)
Question: spec §13's `<date>-<time>-<mode>-<random hex>` is unique but not readable.
Decision: explore runs `results/<category>/<yyyymmdd>-<config name>-seed<seed>`
(e.g. `20261120-contained-seed1504`); the config file name identifies the scenario, α
is in the config and in `summary.toml` (no "." in folder names). Scan:
`<yyyymmdd>-scan-M<M>`; sweeps (Phase 6): `<yyyymmdd>-<config name>`. If the folder
exists, `-2`, `-3`, … is appended, so runs are never overwritten.
Consequences for the spec/report: replaces the example in spec §13.

## D34 — Grid lines between cells for small lattices   (2026-11-20, decided by Gard)
Decision: lattice pictures (GIF, stills) draw thin light-grey lines between cells when
N ≤ 60 (all demo scenarios), to tell neighbouring susceptibles apart and show that a
zombie has four neighbours; no grid lines for larger N, where they would cover the
cells (Alemi et al. do not draw them for large lattices either).

## D35 — Independent Gillespie reference implementation   (2026-11-20, decided by Gard)
Decision: Phase 5 adds a deliberately simple Gillespie direct-method simulator (all
rates recomputed after every event; no queue, no rescaling, no shared engine code) and
compares the distributions of outcome, time to termination and bite/kill counts with
the D1 engine at small N. Agreement shows that the scheduler as a whole (lazy deletion,
Gibson–Bruck rescaling, A4 Table 3) is exact.

## D36 — p̂ ≈ 1 − α is a result, not a correctness check   (2026-11-20, decided by Gard)
Decision: 1 − α is an approximation (independent lineages), so a real lattice effect
must not count as a bug. Phase 5 contains only checks with exact predictions; the
comparison with 1 − α is reported and discussed as a result in Phases 7–8 (D21, D26).

## D37 — Static check after Phases 6–7   (2026-11-20, decided by Gard)
Decision: the optional static-limit check (D9 b; µ = 0, large ν, percolation threshold
≈ 0.437 expected) is done after Phases 6–7 if time allows. D21 makes it more valuable:
it would show the mechanism (walled-in zombies) that movement removes.

## D38 — Pass rule for statistical checks   (2026-11-20, decided by Gard)
Question: spec §9.2 accepts deviations within ≈ 2 SE; with ≈ 10 checks, the chance that
at least one exceeds 2 SE by chance alone is ≈ 40 %.
Decision (fixed before any result is seen): z = (measured − expected)/SE.
|z| < 2 → pass; 2 ≤ |z| < 3 → re-run that check once with 4× the samples and new seeds
(SE halves) and judge by the new z; |z| ≥ 3 → fail, look for a bug. At most one re-run
per check; every z (including the first result of a re-run) is reported in the
evidence table.
Consequences for the spec/report: report §6 evidence table lists z-values and re-runs.

## D39 — "Inconclusive" checks   (2026-11-20, decided by Gard)
Question: D38 did not say what happens when the re-run lands at 2 ≤ |z| < 3 again
(the confrontation check at α = 0.3: z = −2.03, re-run −2.19).
Options considered: (a) keep the rule's outcome "inconclusive" and report the follow-up
investigation separately; (b) relabel it "pass after investigation".
Decision: (a). The outcome of a rule fixed in advance is not changed after seeing the
result. Addition to D38 for future checks: "inconclusive" → a targeted investigation
with ≥ 10× the samples and a comparison with the reference simulator (D35); both are
reported. For this check: no detectable bias in 240 000 runs (REPORT_NOTES §6).

## D40 — Resuming a sweep   (2026-11-20, decided by Gard)
Decision: explicit `run.jl --resume results/<category>/<folder>`. It reads the config
copied into that folder (never the one in configs/), so grid and seeds cannot change
(D2), skips every (j, k) already in `replications.csv`, discards a half-written last line
from a crash, and appends the rest.

## D41 — Order of replications in a sweep   (2026-11-20, decided by Gard)
Decision: round-robin — k = 1 for every grid point, then k = 2, … — so a sweep stopped
early still has about the same number of replications at every (β, α) and gives a usable
p̂(α) curve with larger error bars. Seeds and results do not depend on the order (D2).

## D42 — Summary per grid point   (2026-11-20, decided by Gard)
Decision: per (β, α): n terminated, n spanning, p̂, SE, n cut off, mean time to
termination, mean max cluster size (spec §11), plus mean outbreak size (bites), mean
outbreak size of contained runs, and the fraction of runs contained within their first
5 confrontations (direct measure of early extinction, D21).

Technical calls approved with D40–D42: replications on all threads with per-replication
model and RNG, CSV writes serialised by a lock and flushed per row; progress line every
30 s; Ctrl-C stops cleanly (resume with --resume); an InvariantViolation in any thread
stops all and writes errors.log with (j, k), seed, error and the last 50 events (D6);
1 and 8 threads must give identical rows; full analysis after a sweep comes in Phase 7.

## D43 — Plan for 21 Nov   (2026-11-21, decided by Gard)
Decision: Phase 7 first, then the first part of Phase 8 (grilling round on the N
mini-experiment and pilot, then run it), then preparation for the 23 Nov meeting; the
static check (D37) last and optional.

## D44 — Primary estimator: logistic fit   (2026-11-21, decided by Gard)
Facts (test sweep, N = 50, β = 1 and 4, α = 0.30…0.70 step 0.02, M = 400): logistic
α_c = 0.4965 ± 0.0051 (k = 4.40) and 0.5036 ± 0.0055 (k = 4.11); a straight-line fit gives
the same values (0.4966 ± 0.0050, 0.5035 ± 0.0054). In this range the logistic and the
straight line are practically the same shape.
Decision: keep A3's logistic fit (GLM, binomial, logit link) on all terminated
replications as the primary estimate: α_c ± SE (delta method), 95 % CI = ±1.96 SE, slope
k. If p = 1 − α, a logistic fitted around 0.5 has k ≈ 4 (its slope at the midpoint is
k/4 = 1), which gives a second comparison with D21.

## D45 — Cross-checks: straight-line fit and interpolation   (2026-11-21, decided by Gard)
Facts: on a fine grid (step 0.02) with SE ≈ 0.025 per point, p̂ crossed 0.5 once (β = 1)
and three times (β = 4); first-crossing interpolation gave 0.4744 and 0.4760, 0.02–0.03
(≈ 4–5 SE) below the logistic estimates. (Correction 21 Nov: the decision round first
quoted 3 and 7 crossings and 0.5089 / 0.4765 from a scratch script that grouped the rows
in file order, i.e. completion order with 8 threads, not sorted by α. The conclusion —
interpolation is noisy and can be ill-defined on a fine grid — is unchanged.)
Decision: (c) both. The straight-line fit p = c0 + c1·α is the cross-check and is
compared with the theory 1 − α (slope −1, intercept 1). A3's interpolation (first
crossing, percentile bootstrap within grid points) is reported as the original method,
together with its number of crossings and why it is weak on a fine grid.
Technical: the bootstrap is hand-written (resampling replications within each α, fixed
seed); cut-off runs are excluded from all fits (D20).

## D46 — Phase 7 figures   (2026-11-21, decided by Gard)
Decision (PDF + PNG, regenerated by `scripts/analyse.jl <run folder>`): (1) p̂(α) per β
with ±SE bars, fitted logistic, α_c line with 95 % band, dashed 1 − α; (2) α_c vs µ/β
with error bars and a line at 0.5; (3) logistic slope k vs µ/β with the predicted k = 4;
(4) mean outbreak size, max cluster size and time to termination vs α per β, plus a
table of correlation coefficients with α and β; (5) fraction contained within 5
confrontations (and fraction contained) vs α, compared with α (D21).

## D47 — Parameter set of the sweeps   (2026-11-21, decided by Gard)
Decision: µ = ν = 1 fixed, β ∈ {0.04, 0.25, 1, 4}, i.e. µ/β = 25, 4, 1, 0.25 (ν/β varies
with it, A3 §3.3). Only rate ratios matter (A4 §3.1, D13), so varying β at fixed µ is
equivalent to varying µ; the cost of a run grows with µ/β (most events are moves, D30),
so µ/β = 25 is the expensive end. Note (Gard's question): larger β (µ/β ≪ 1) is not a
problem for the model — all rates stay positive — it approaches the static lattice
(µ → 0), with long simulated times but few events.

## D48 — Design of the N mini-experiment   (2026-11-21, decided by Gard)
Decision: at the most expensive setting (µ/β = 25, β = 0.04) and α = 0.5, N = 25, 50, 100,
250, 500, … (spec §14), 50 replications each; record mean/max wall time per replication,
events per run, model memory and cut-offs; stop increasing N once a planned sweep would
not fit 192 core-hours (24 h on 8 cores), and stop measuring once one N takes > 10 min
(that N is then already far too expensive for a sweep). Output
`results/setup/<date>-mini_N/`.

## D49 — Production lattice size N = 250   (2026-11-21, decided by Gard)
Facts (N mini-experiment, `results/setup/20261121-mini_N`, µ/β = 25, α = 0.5, 50 runs per
N): mean 0.009 / 0.088 / 0.46 / 14.3 s per replication at N = 25 / 50 / 100 / 250
(spanning runs 0.02 / 0.16 / 1.4 / 27.6 s; 64 million events per spanning run at
N = 250; model 4.6 MiB; no cut-offs); N = 500 predicted at ≈ 220 s per spanning run and
not run (D48). Cost grows roughly like N³.
Decision: N = 250, the largest N whose sweeps fit the 192 core-hour budget (A3 §2.3).

## D50 — Sweep design: wide + fine   (2026-11-21, decided by Gard)
Decision: for the four β of D47, a wide sweep α = 0.05…0.95 step 0.05 plus 1.0 and 1.2
(21 values), M = 400, showing the whole p̂(α) curve against 1 − α; and a fine sweep
α = 0.40…0.60 step 0.02 (11 values), M = 1000, for the α_c estimate (A3's two stages; the
pilot's job of locating the crossing is taken over by D21, so the wide sweep shows the
curve instead). Each sweep config has its own base seed (D2).

## D51 — Finite-size check   (2026-11-21, decided by Gard)
Decision: the fine sweep is also run at N = 50 and N = 100 (≈ 20 min together) and α_c is
compared across N = 50, 100, 250; D21 predicts no difference.

## D52 — Cut-offs of the sweeps   (2026-11-21, decided by Gard)
Decision: `cutoff_events = 1_000_000_000` (> 10× the largest run measured at N = 250),
a safety net only; cut-off runs are counted and reported (D20).

## D53 — Running the sweeps with nohup   (2026-11-21, decided by Gard)
Decision: all production sweeps run one after another from `scripts/run_production.sh`,
started with `nohup` so they keep running when Gard disconnects (the Coder server stays
on): first fine N = 50, fine N = 100 and wide N = 100 (≈ 30 min, results for the 23 Nov
meeting), then fine N = 250 and wide N = 250 (≈ 12–13 h). Interrupted sweeps continue
with `run.jl --resume` (D40).

## D54 — Feasibility plot for the choice of N   (2026-11-21, Gard's request)
Decision: a figure of the predicted wall-clock time of the planned production sweeps
(wide + fine, four β, 8 cores) against N, from the mini-experiment's measured times
per replication (fitted ∝ N^b and extrapolated), with a horizontal line at the 24 h
budget and a vertical line at the largest feasible N; the chosen N = 250 is marked.

## D55 — Straight-line check only on α < 1   (2026-11-22, decided by Gard)
Question: on the wide grids the straight-line fit gave slopes ≈ −0.94 (z ≈ 3–5 against
−1), while p̂ followed 1 − α at every α from 0.05 to 0.95 (|z| ≤ 2.2, N = 250, β pooled).
The points at α = 1.0 and 1.2 have p̂ = 0, not the negative value the line predicts.
Options considered: (a) fit the line on α < 1 only; (b) keep the code and explain.
Decision: (a). p = 1 − α is only a probability for α < 1. `estimate_alpha_c` fits the
line on α < 1; the logistic fit and the interpolation still use all points. The five
production folders were re-analysed from their CSVs (no new runs): wide-grid slopes are
now −0.985 … −1.027, |z| ≤ 1.54.

## D56 — Finite-size figure and trend   (2026-11-22, decided by Gard)
Decision: `scripts/finite_size.jl` collects α_c of the three fine sweeps (N = 50, 100,
250) into `finite_size.csv`, plots α_c (95 % CI) against N per µ/β (`alpha_c_vs_N`) and
fits α_c = a + b·log10 N by weighted least squares (weights 1/SE²); |z(b)| < 2 means no
detectable dependence on N. Output `results/analysis/<date>-finite_size/`.
Result (22 Nov): b = +0.0006 ± 0.0048 per decade (z = 0.12); pooled α_c = 0.5001 ± 0.0014.

## D57 — Meaning of the logistic k   (2026-11-22, decided by Gard)
Facts: the logistic slope at α_c is −k/4, so the straight line p = 1 − α (slope −1)
corresponds to k = 4. Fine grids gave k = 3.5–4.5, wide grids 5.2–5.5: a logistic must
steepen to follow a line that reaches 0.95 at α = 0.05. k does not grow with N
(N = 50: 3.7–4.5; N = 250: 3.5–4.2).
Decision: k is reported only together with its grid, explained as the logistic
description of a straight line, not as a sharpness of the model. That k does not grow
with N is reported as supporting evidence for D21: no percolation-like transition that
sharpens with N. The k figure is not one of the main figures.

## D58 — Headline result and results guide   (2026-11-22, decided by Gard)
Decision: the headline α_c per µ/β comes from the fine N = 250 sweep; the wide sweeps
show the whole curve against 1 − α, N = 50 and 100 serve the finite-size check (D56).
`docs/RESULTS.md` lists the commands that regenerate every figure and describes seven
main figures (axes, what they show, observed behaviour, the purpose they answer) plus
the scenario demo; a short meeting summary goes to `docs/MEETING_2026-11-23.md`.

## D59 — Scope of the experiment language (Assignment "Reflect on Experiment Language")   (2026-11-22, decided by Gard)
Question (Q62): the implemented experiment language (TOML configs) expresses only
explore runs and sweeps; the correctness checks (`verify.jl`), the N mini-experiment and
the α scan are hard-coded scripts. What should the EBNF and semantics cover?
Options considered: (a) the implemented TOML only; (b) the implemented part plus a
proposed, clearly marked extension for the other experiments; (c) implement the extension.
Decision: (b). Implemented and proposed parts are kept apart; no code change.

## D60 — Sample experiments for the assignment   (2026-11-22, decided by Gard)
Decision (Q63): three samples of different kinds: demonstration (critical scenario,
seeds 8402/8401 at α = 0.48), prediction (fine sweep N = 250 as a group with defined
variations, combined by logistic fit and finite-size trend), correctness (engine vs
reference simulator, or the confrontation check; combined by z-values and D38).

## D61 — Preparation of the assignment   (2026-11-22, decided by Gard)
Decision (Q64): Claude writes `docs/EXPERIMENT_LANGUAGE_NOTES.md`, an inventory of what
the project has for each point of the assignment (not answers); Gard goes through it with
Claude one point at a time and writes the text himself. The assignment is written so the
final report can cite it for the experimental setup and logic.

## D62 — Diagram notation for the experiment class diagram   (2026-11-23, decided by Gard)
Question (Q65, Q19): PlantUML (text in the repo, PDF export) or the tool Gard used for the
A3/A5 diagrams.
Facts: no PlantUML, Java, Graphviz or Mermaid CLI on the Coder server.
Decision: Gard draws the class diagram as `.drawio` with claude.ai (UML look, consistent
with earlier assignments); Claude Code supplies the concept table (point 4 of
`EXPERIMENT_LANGUAGE_NOTES.md`).

## D63 — Synchronised animation of lattice and state counts   (2026-11-23, decided by Gard)
Background: feedback from the 23 Nov meeting (GIF liked; wish for counts in sync, speed
control, pause, and a small-lattice presentation mode).
Question (Q1, Q2, Q8): how to show the counts in sync with the lattice, and how to pause.
Facts: a GIF has no pause control in any viewer; the presentation is PowerPoint, which
gives an embedded MP4 play/pause, scrub bar and click-to-pause, but no playback-speed
control.
Decision: one combined animation, lattice left and S/E/Z/R counts right, curves drawn
progressively up to the current t on fixed axes, with a time cursor. Written as
`animation.mp4` (for PowerPoint) and `animation.gif` alongside the existing
`lattice.gif` (kept, so earlier outputs and D22 stay valid). No new dependency (Makie's
bundled ffmpeg).
Consequences for the spec/report: an addition to A3 Table 1's outputs; the report keeps
the final `state_counts.pdf` and does not use the animation (Q5).

## D64 — Playback speed   (2026-11-23, decided by Gard)
Question (Q3, Q8): a speed option at render time or a slider on the video?
Decision: at render time (PowerPoint cannot change a video's speed). Config key
`frames_per_second` (optional; default 15 in explore mode, 8 in presentation mode) and a
CLI override `--fps`. A slower copy is a re-run of the same seed (identical run, D2).

## D65 — Presentation mode   (2026-11-23, decided by Gard)
Question (Q4, Q9, Q10): what the "presentation mode" asked for at the meeting is.
Facts (400 runs per row, β = µ = ν = 1): p̂(span) at α = 0.2 / 0.48 / 0.8 is
0.83 / 0.56 / 0.26 at N = 5 and 0.83 / 0.56 / 0.24 at N = 7; a spanning run at α = 0.48
has a median of 93 events at N = 5 and 223 at N = 7.
Decision: a third config mode, `mode = "presentation"`, output in
`results/presentation/`. One frame per real event (not per τ), plus the initial state;
the frame title names the event (bite, kill, move, conversion) and the changed cells are
outlined. Count panel x-axis is simulated time t. Default lattice N = 5 (odd, so the
initial zombie sits at the exact centre cell); N = 7 as an optional second set.
Consequences for the spec/report: the experiment language gains an implemented mode
(EBNF, semantics). An exploratory-run variant, not a new kind of experiment.

## D66 — Presentation scenarios   (2026-11-23, decided by Gard)
Decision (Q11): `configs/presentation/` holds contained, spanning, critical_span and
critical_contained at N = 5 (and an N = 7 set), with seeds chosen by the same rules
fixed in advance (D15, D24) from a scan at that N (`scripts/scan.jl --N 5
--presentation`). `scripts/demo.jl --presentation` runs them all with one command.

## D67 — Experiment language: what the code must cover   (2026-11-23, decided by Gard)
Question (Q12, Q17, Q18): which code is needed before Gard writes the assignment?
Decision: (1) `run.jl --config X --dry-run` validates a config and prints the experiment
it entails (number of replications and the (j, b, a, k, β, α, κ, seed) table) without
running anything; this makes point 6 ("which concrete experiments does it entail")
executable. (2) The scan, `verify.jl` and the N mini-experiment stay scripts; they are
the *proposed* extension of the language (D59 unchanged). This matches their role as
mini-experiments that precede the sweeps. (3) Presentation mode (D65) joins the
implemented EBNF.

## D68 — Static-lattice check (µ = 0) dropped   (2026-11-23, decided by Gard)
Question (Q14): do the optional static check of D9(b)/D37?
Decision: dropped. Reason (Gard): our model differs from Alemi et al.'s in core logic
(movement through R cells, D21; span = S = 0); making it static would need a separate
mode, a new terminal outcome and a wrapping criterion, i.e. a different model, not the
one developed and verified here. Replaces D37.

## D69 — Role of Alemi et al.   (2026-11-23, decided by Gard)
Question (Q20, Q22): how does the report relate our results to Alemi et al. (2015)?
Decision: Alemi et al. are the inspiration for the model, not a benchmark. No purpose or
sub-purpose requires a comparison, and the core logic differs too much for one. Their
static-lattice α_c (D10) is context only. Docs that said "differs from Alemi's 0.437" are
reworded accordingly; older decision entries stay as written.

## D70 — Explanation of the largest-cluster collapse (S4)   (2026-11-23, decided by Gard)
Question (Q13, Q21, Q23): why does the largest E/Z cluster collapse near α ≈ 0.4?
Facts (existing sweeps, spanning runs only): every confrontation ends in a bite (rate β)
or a kill (rate κ), so kills ≈ α·bites; a spanning run bites every S cell, so its final
share of agent cells is 1 − R/N² = 1 − α (matches to three decimals at N = 250). The
median largest cluster (share of N²) at N = 250 is 0.68 / 0.60 / 0.25 / 0.07 / 0.02 at
α = 0.30 / 0.35 / 0.40 / 0.42 / 0.45; at α = 0.44 it is 0.24 / 0.11 / 0.03 for
N = 50 / 100 / 250 (sharpening with N).
Decision: the collapse is explained as (approximately) site percolation of the final
pattern of agent cells, occupation 1 − α, square-lattice threshold p_c ≈ 0.5927, i.e. a
giant cluster only for α < 1 − p_c ≈ 0.407. It is a geometric transition of the final
pattern, separate from the spanning threshold, and does not affect p̂. It answers S4.
One figure (largest-cluster share vs α for N = 50, 100, 250, line at 1 − p_c) from the
existing sweeps; 2–3 sentences in RESULTS and REPORT_NOTES. Caveat: R cells are not
placed independently, so "approximately".

## D71 — Plan for 23–24 Nov   (2026-11-23, decided by Gard)
Decision: everything before Gard writes the assignment, ideally today or tomorrow:
animation, speed, presentation mode and its scenarios, `--dry-run`, the cluster figure,
then the docs (notes, decisions, report notes, logs), committing after tests pass.

## D72 — Structure of the experiment language (assignment, sections 2.1–2.3)   (2026-11-24, decided by Gard)
Decisions (grilling round 24 Nov, Q1–Q17): no page limit pressure, more detail allowed
(Q7). Class diagram: one diagram of experiment concepts (not Julia structs), proposed
classes with a dashed border and «proposed»; `SingleRun` with a `SnapshotPolicy`
(EveryInterval τ = explore, EveryEvent = presentation) and `Sweep` under an abstract
`Experiment`; proposed `Scan`/`SeedRule`, `StatisticalCheck`, `ReferenceComparison`,
`SizeExperiment`, `AnalysisStep`s; `ParameterPoint` with derived /κ = α·β «instantiates»
the A5 classes; four or five OCL notes; RunFolder as a concept. Syntax: (c) an abstract
EBNF mirroring the diagram plus a concrete TOML-subset fragment; proposed modes in one
grammar, in a block marked not implemented. Meaning: per-mode definition blocks
(well-formedness, entailment, execution, aggregation); well-formedness group 1 and the
entailment/execution split backed by A4 Table 4, group 2 = language rules; worked
examples from fine_N250, critical_span and its presentation version. Claude Code writes
the reference material (diagram spec, EBNF, formulas) in
`docs/EXPERIMENT_LANGUAGE_CLAUDE_AI.md`, plus a "revisions to earlier assignments"
list; Gard writes the prose with claude.ai.

## D73 — Alemi et al. as the base model   (2026-12-05, decided by Gard; logged 2026-12-06)
Question: how does the report relate the model to Alemi et al. (2015)?
Decision: the model is the single-occupancy lattice of Alemi et al. §IV combined with the
augmentations of their §V (E state, zombie motion, Next-Reaction method). The report
makes every extension explicit and shows how each one affects α_c. Their 0.437 is not a
target; the deviation of our α_c from it is explained. Replaces D69.

## D74 — Report variant of the lattice stills   (2026-12-06, decided by Gard)
Question: the report puts four stills in a 2×2 grid at half text width; each still
repeats the legend and the centring footnote, so about a third of every panel is
decoration and the lattice is small.
Decision: `lattice_figure(...; report = true)` draws no legend, no footnote and no axis
labels (tick labels −c+1/0/N−c stay), on a square 500×520 figure with font size 20 and
a short title "α = …, N = …, seed …, t = …". `write_stills` writes
`still_{first,middle,last}_report.{png,pdf}` next to the unchanged
`still_{first,middle,last}.{png,pdf}`, in explore and presentation mode. The default
(`report = false`) is unchanged, so GIFs and animations are unchanged. The report caption
states colours and centring once.

## D75 — Grouped, compact legend for the early-extinction figure   (2026-12-06, decided by Gard)
Question: the legend of `early_extinction` had 9 entries (one per β and measure) and
covered the upper-left quarter of the data; unreadable at half text width.
Options considered: one grouped legend inside the axis at the lower right (planned), below
the axis, right of the axis, inside at the upper left.
Decision: one grouped legend below the axis ("Prediction": dashed line "α (Alemi et al.
Eq. 33)"; "Measure": grey circle "contained", grey triangle "contained within 5
confrontations"; "β": one coloured marker per β). The lower right turned out not to be
empty: the "contained within 5 confrontations" triangles for α = 0.7–1.0 lie there and a
legend at :rb hid all of them. Figure 600×540, font size 16, marker size 9; data,
colours and markers unchanged. `cluster_collapse` is exported at the same size and font
size so the two sit side by side with matching heights; its legend stays inside the axis
at the upper right, where there is no data.

## D76 — Report sizing of the p̂(α) figure; bare report stills   (2026-12-06, decided by Gard)
Question: at half text width the text of `p_hat_beta<β>` printed at about 4 pt (rule of
thumb: printed pt ≈ Makie fontsize × 218 / figure width). The report stills of D74 still
had a title and tick labels, which the report's subcaptions already carry.
Decision: (1) `p_hat_beta<β>` at 600×520 with font size 23 (≈ 8.5 pt printed), line
widths 2.5, marker size 11 and whisker width 8. At that size the legend inside the axis
covered the data points left of α_c, so it moved below the axis as a grouped legend
("Estimate": 95 % CI, α_c ± SE, logistic fit; "Data and prediction": simulation (±1 SE),
1 − α (Alemi et al. Eq. 33)), as in the early-extinction figure (D75). The label of the
dashed line is shortened from "1 − α: early extinction (Alemi et al. Eq. 33)". Data and
estimates are unchanged (β = 1: α_c = 0.502 ± 0.005). (2) The report stills
(`lattice_figure(...; report = true)`) show only the lattice in its frame with the cell
grid lines: no title and no tick labels or tick marks; 500×500. Replaces the short title
of D74. The default figure (GIFs, animations, `still_<name>`) is unchanged.
Addendum (same day): `early_extinction` is re-exported at the same size and font as
`p_hat_beta` (600×520, font 23, marker size 13, dashed line width 2.5). Its grouped
legend stays below the axis but no longer fits in one row: "Prediction" and "Measure"
are stacked on the left, "β" is a 2×2 block on the right, group titles on top. Data,
colours and markers are unchanged. `cluster_collapse` keeps the D75 size (600×540, font 16).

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

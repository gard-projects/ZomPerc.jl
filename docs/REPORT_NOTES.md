# Report notes

Running notes for the exam report (due 11 Dec) and presentation (4 Dec). Claude Code
updates this file at the end of every phase. Write short, factual entries with file
paths; Gard writes the report text himself from them.

The report follows the IKT467 template (max 10 pages). The exam asks for a
**post-implementation** viewpoint: what was built, what changed relative to the
assignments and why, pros and cons of choices, alternatives, and evidence. Below, each
section lists what it needs from the implementation.

## 0. Purpose and the early-extinction finding (D21) — central for the report

**Main purpose (A2 §1):** estimate α_c, the inverse virulence at which an outbreak is
equally likely to span the lattice or be contained (p_span = 0.5), with uncertainty.

**Secondary questions:** dependence of α_c on the parameters (µ/β; ν/β varies with it),
on the lattice size N (finite-size check) and on the cut-offs (also used to choose N and
configs, D20); cluster behaviour; correlations of per-replication statistics (time to
termination, max cluster size, event counts) with α and β.

**Finding (20 Nov, before Phase 4; scratch scans with the Phase 3 engine):**

| Scan | p̂ at α = 0.3 / 0.5 / 0.7 | Note |
|---|---|---|
| N = 20 and N = 100 (β = 1, µ = 25, 80 seeds) | 0.74 / 0.53 / 0.34 (identical for both N) | no sharpening with N |
| β = 0.25 / 1 / 16 (µ = 25, N = 50) | 0.72 / 0.51 / 0.35; 0.72 / 0.43–0.50 / 0.32; 0.75 / 0.54 / 0.30 | no µ/β dependence |
| µ = 25 / 1 / 0.05 | ≈ 0.73 / ≈ 0.5 / ≈ 0.3 in all cases | any µ > 0 gives the same curve |
| α = 1.0 / 1.2 / 1.5 (N = 50, 200 seeds) | 0.01 / 0 / 0 | |
| contained runs, α < 1 | median 0 bites, at most 18 | containment only by early extinction |

Explanation: with movement through R cells (A2), an outbreak that survives its first
few confrontations is never walled in, keeps meeting susceptibles and takes over.
Each confrontation is a bite with probability 1/(1+α) and a kill with α/(1+α), so a
lineage started by one zombie dies out with probability α (Alemi et al., branching
argument, Eq. 32–33). Hence p_span ≈ 1 − α and α_c ≈ 0.5, independent of N and µ/β.

Containment is *not* decided by the first event alone. At α = 0.5:

| Path | Probability |
|---|---|
| first event is a kill (κ/(β+κ) = α/(1+α)) → contained at once | 1/3 |
| first event is a bite, but both lineages (biter and the bitten, after conversion) die out later | 2/3 · α² ≈ 0.17 |
| first event is a bite and the outbreak survives → spans | 2/3 · (1 − α²) = 0.50 |

So surviving the first event gives P(span) = 1 − α² = 0.75, not 1. With k independent
zombie lineages the outbreak is contained only if all die out, ≈ α^k (0.1 % for k = 10
at α = 0.5), which is why contained runs stay small: at α ≤ 0.5 none grew beyond about
45 bites, against 2 499 for a spanning run at N = 50 (corrected 6 Dec after checking against results/;
the earlier "no contained run grew beyond 18 bites" was wrong). The independence of
lineages is an approximation on the lattice (neighbouring zombies share susceptible
neighbours); any remaining deviation of p̂ from 1 − α is measured by the sweeps.
The percolation threshold 0.43734613(57) of Alemi's static lattice needs µ = 0 (zombies
walled in by removed cells), which A4 excludes because S = 0 would then rarely be
reached. Alemi et al. are the inspiration for the model, not a benchmark (D69): the
core logic differs, so no comparison is made, and the static check was dropped (D68). With M = 100 per point p̂ looked slightly above 1 − α (e.g. 0.74 vs 0.70 at
α = 0.3); the M = 400 scan (20 Nov, µ = 1, N = 50) is much closer: 0.72 / 0.61 / 0.55 /
0.47 at α = 0.3 / 0.4 / 0.45 / 0.5, so the earlier excess was mostly noise. Whether a
small systematic deviation remains is a question for the sweeps.

For the report: this is both the answer to the main purpose (α_c ≈ 0.5, estimated with
uncertainty by the sweeps) and an independent check of the engine (simulation agrees
with an analytical prediction from the core paper). It also explains why the critical
scenario of A2 §3.3 ("large, ragged, holey" cluster, late containment) does not occur.

## 1. Changes from the assignments

Every place where the implementation differs from Assignments 2–5 or from
`MODEL_SPEC.md`, including resolved decisions D1–D4. The report must give "an overview
of what changes you have made during the implementation phase".

| # | What changed | Assignment reference | Why | Decided by |
|---|---|---|---|---|
| D1 | `EventQueueABM` used without its propensity-based auto-generation; Next-Reaction (Gibson–Bruck, one clock per agent, rescaling on rate change) implemented on top of its queue with lazy deletion of out-of-date events. Agent gains a "pending event time" field (not in A5 Fig. 2). | A3 §2, §2.2; A4 §3.1; A5 §1.2, Fig. 2 | Agents.jl 7.1.0 cannot cancel or update queued events, and auto-generated events freeze rates at scheduling time, so the default would not be an exact sample. Thinning (≈ 95–99 % null firings) and an own scheduler (drops the A3 tool choice) were rejected. | Gard |
| D2 | Seed index j runs over (β, α) pairs jointly; each sweep has its own base seed. | A3 §1.3, A4 §3.3 | A3's formula left j ambiguous; joint indexing is needed for "every replication is unique". | Gard |
| D3 | Max cluster size measured every τ in explore mode, every K events (+ end) in batch mode. | A2 §4.2, A3 Table 1 | End-only measurement gives 0 for contained runs; time-based sampling depends on absolute rates and biases comparisons across β. | Gard |
| D4 | Invariant 2 checked locally (touched cells) after every event and fully at the end of each replication; Criterion 5 checked after the sweep. | A2 §5.1 (Inv. 2 "structural, no runtime check"), A4 §1, §3.2 | Full O(N²) check after every event is too slow for sweeps; induction from a consistent initial state makes the local check sufficient. | Gard |
| D5 | Exploratory output folder named `results/explore/`. | A2 §2, A3 §3.1 | Matches `mode = "explore"`; no model change. | Gard |
| D6 | An `InvariantViolation` aborts the whole sweep and logs the seed. | A2 §5.1 (Inv. 4), A3 §3.2 | A violation is a bug; other rows from the same code are not trusted. | Gard |
| D7 | Minimal serial α-scan added before batch mode, to place the critical scenario. | A2 §3.3 | The critical α must be known before the Phase 4 demo. | Gard |
| D9 | Static-lattice validation (µ = 0, large ν → Alemi's α_c) dropped from the main plan; optional static-limit wrapping check only if time allows. Alemi's α_c is a reference, not a target. | A3 §3.3; A4 §3.2, §3.3 | A4 forbids µ = 0 (span would rarely be reached), and Alemi et al. define α_c differently (power-law outbreak-size distribution, §IV Fig. 7). | Gard |
| D10 | Reference value corrected to α_c = 0.43734613(57). | A4 §3.3 | A4 quoted 0.437344654(21), which does not match the paper (§IV, Fig. 7). | Gard |
| D11 | Agent gains `t_next`, `rate`, `t_created` (implementation attributes). | A5 Fig. 2 | Needed by the Next-Reaction scheduler (D1) and the latent-period check (A4 §1). | Gard |
| D12 | GIF rendered with CairoMakie from stored snapshots; `abmvideo` not used. | A3 §2.1 vs A3 Table 1 | `abmvideo` steps in fixed `dt` chunks, does not stop at the terminal state, and would need a second run. | Gard |
| D13 | Rate-scaling check done twice: exact same-seed unit test and statistical different-seed check. | A4 §3.3 | Same seeds give an exact identity test; different seeds give the statistical evidence A4 describes. | Gard |
| D14 | Own event loop (`step!(model)` per event + `abmqueue` peek) instead of Agents.jl `run!` for data collection, in both modes. | A3 §3.1, A3 Table 1 | `run!` advances an `EventQueueABM` in fixed `dt` chunks: termination detected late, snapshot times drift, no exact every-K-events sampling, and it would split explore and batch into two code paths. | Gard |
| D15 | Scenario seeds: first seed in order matching the A2 trace (criteria fixed in advance); report skipped seeds and the probability of the outcome/trace at that α relative to α_c. | A2 §3, A1 §6 | Show the defined scenarios without cherry-picking, and show how typical each run is. | Gard |
| D16 | Explore configs take α (`alpha`) instead of κ; κ = α·β derived, as in sweep configs. | A3 §2.1 | Scenarios are defined by α relative to α_c; one input convention for both modes; the model still runs on the rates β, κ, µ, ν. | Gard |
| D17 | Occupancy (O) is stored both in the state matrix and in Agents.jl's `GridSpaceSingle`; the overlap is checked by the OCL `Consistency` invariant after every event. | A4 §2 ("single owner"), A5 Fig. 2 | Using the A3 space type adds a second owner of "occupied"; checking the two against each other turns Invariant 2 into a runtime check. | Gard |
| D18 | `capture_snapshots` in explore mode controls only output files; clusters sampled every τ regardless. | A3 §2.1, Table 1 | A3: run statistics are always produced, plots/animation only with the flag. | Gard |
| D20 | Cut-off rules: stop before an event past `cutoff_time`; only real events count towards `cutoff_events`; a terminal state at the limit wins; cut-off runs fully recorded and reported separately. | spec §6, A3 §1.4, A4 §3.2 | The spec left the exact rules open; cut-off counts are also a diagnostic for choosing N and configs. | Gard |
| D21 | Main purpose = A2's threshold estimate; µ/β dependence, N, cut-offs, clusters become secondary questions. Finding: p_span ≈ 1 − α, α_c ≈ 0.5 independent of N and µ/β. | A2 §1, A3 §1.1, §3.3 | Movement through R cells (A2) makes containment possible only by early extinction (Alemi Eq. 33). | Gard |
| D22 | GIF plus three stills (PNG/PDF) instead of a full PNG sequence. | A3 Table 1 | 100–600 frames per run; the stills are what slides and report use. | Gard |
| D23 | Colours: S white, R black, E light red, Z intense red (same hue for the same individual). | — | Readability; close to Alemi Fig. 6. | Gard |
| D24 | Scenario α: spanning 0.2, contained 0.8. | A2 §3.1, §3.2 | Symmetric around α_c ≈ 0.5 (D21). | Gard |
| D25 | Demo parameters N = 50, β = 1, ν = 1, τ = 0.5; µ chosen by comparing GIFs. | A2 §3, A3 §2.1 | Demo runs in seconds; µ only affects the look. | Gard |
| D26 | p̂(α) plots show the prediction 1 − α. | A3 §2.1, §3.3 | Compare simulation with theory (D21). | Gard |
| D27 | `scripts/scan.jl`: fast α scan at the demo parameters for critical α, seeds and scenario probabilities. | A2 §3.3, plan Phase 4 | Demo independent of batch mode (D7). | Gard |
| D28 | Three A2 scenarios unchanged, plus an extra illustration at α = 1 showing the "ragged cluster" picture A2 expected at α_c; the 5 % cluster criterion moves there. | A2 §3.3, A1 §5–6 | At α_c ≈ 0.5 the outcome is decided in the first few events (D21); the long fight happens at the branching critical point β = κ. | Gard |
| D29 | α = 1 illustration chosen by outbreak size (n_bites ≥ 5 % of N²), not cluster size. | A2 §1 (cluster definition), D28 | Clusters (E/Z only) stay ≤ 30 cells even in outbreaks of ~2000 bites, because kills leave R cells inside the outbreak. | Gard |
| D30 | µ = 1 for the demo scenarios. | A3 §3.3 (µ/β ≈ 25 from Alemi) | µ changes neither p̂ nor the time to termination (µ = 0.1…100), only the cost: zombies only move into R cells behind the front. | Gard |
| D32 | Scan with M = 400 per α. | D27 | SE ≈ 0.025 instead of 0.05; more precise α_c and scenario probabilities. | Gard |
| D33 | Readable run folder names `<date>-<config name>-seed<seed>`. | A3 §3.1, spec §13 | The time and random hex were not interpretable. | Gard |
| D34 | Grid lines between cells for N ≤ 60. | — | Shows neighbouring cells and the 4-neighbourhood at demo size. | Gard |
| D35 | Independent Gillespie direct-method simulator as a cross-check of the scheduler. | A4 §3.3, spec §9.2 | Tests the D1 machinery as a whole. | Gard |
| D36 | p̂ ≈ 1 − α treated as a result, not a pass/fail check. | — | The formula is an approximation on the lattice. | Gard |
| D37 | Static-limit check (µ = 0) after Phases 6–7 (later dropped, D68). | A3 §3.3, D9 | Batch and analysis first; the check explains D21's mechanism. | Gard |
| D38 | Pass rule: \|z\| < 2 pass; 2–3 re-run once with 4× samples; ≥ 3 fail; all z reported. | spec §9.2, A4 §3.3 | ≈ 10 checks would give a chance failure at 2 SE with ≈ 40 % probability. | Gard |
| D39 | An "inconclusive" check keeps that label; a targeted investigation (≥ 10× samples, reference simulator) is reported next to it. | spec §9.2 | A rule fixed in advance is not relabelled after seeing the result. | Gard |
| D40 | Explicit resume `run.jl --resume <folder>` using the folder's copied config. | A3 §3.2 ("loss") | Resuming is deliberate and cannot change grid or seeds. | Gard |
| D41 | Round-robin order of replications. | A3 §3.2 | A sweep stopped early still gives a usable p̂(α) curve. | Gard |
| D42 | Summary adds mean outbreak size and the share of runs contained within 5 confrontations. | spec §11, A3 Table 1 | Supports the secondary questions and D21. | Gard |
| D44 | Logistic fit kept as primary estimator; slope k compared with the predicted 4. | A3 §1.3, §3.3 | Equals a straight-line fit in the fitted range (test sweep 21 Nov). | Gard |
| D45 | Cross-check by straight-line fit vs 1 − α; A3's interpolation + bootstrap reported with its weakness (1–3 crossings and 0.02–0.03 off on a fine grid). | A3 §1.3, §3.3 | Interpolation is ill-defined when p̂ is flat and noisy near 0.5. | Gard |
| D46 | Five analysis figures (p̂(α), α_c vs µ/β, k vs µ/β, correlations, early extinction). | A3 §2.1, §3.3, spec §11 | Answer the main purpose and the secondary questions. | Gard |
| D47 | Sweeps at µ = ν = 1 with β ∈ {0.04, 0.25, 1, 4} (µ/β = 25, 4, 1, 0.25). | A3 §3.3 | Only ratios matter; varying β is equivalent to varying µ and keeps µ fixed. | Gard |
| D49 | Production N = 250. | A3 §2.3 | Largest N on the spec's list whose sweeps fit 192 core-hours (mini-experiment). | Gard |
| D50 | Wide sweep (whole curve vs 1 − α) + fine sweep (α_c) instead of pilot + fine. | A3 §1.3, §3.3 | The pilot's job (locating the crossing) is done by D21. | Gard |
| D53 | Production sweeps run with nohup from scripts/run_production.sh. | — | Keep running after disconnecting. | Gard |
| D55 | Straight-line cross-check fitted on α < 1 only. | D45 | p = 1 − α is a probability only for α < 1; α ≥ 1 points (p = 0) bent the line. | Gard |
| D56 | Finite-size check as a figure α_c vs N plus a weighted trend in log10 N. | A3 §2.3, spec §14 | One number answers "does α_c depend on N?". | Gard |
| D57 | Logistic k reported with its grid, as the logistic form of a line (k = 4 ↔ slope −1). | A3 §1.3 | k depends on the fit range when the curve is a line. | Gard |
| D58 | Headline α_c from fine N = 250; `docs/RESULTS.md` describes figures and commands. | A3 §3.3 | Fine grid has M = 1000 near the threshold at the production N. | Gard |
| D59 | Experiment language described as the implemented TOML configs plus a proposed (not implemented) extension for checks, mini-experiment and scan. | Assignment "Reflect on Experiment Language" | Checks and setup experiments are scripts today. | Gard |
| D8 | `scripts/demo.jl`, `scripts/scan.jl`, `scripts/analyse.jl` added next to `run.jl`; a sweep runs its analysis automatically. | A3 §2.1 | One-command demo and reproducible figures from a run folder. | Gard |
| D62 | Experiment class diagram drawn as `.drawio` with claude.ai. | Assignment "Reflect on Experiment Language" | No diagram tool on the server; UML look consistent with A3/A5. | Gard |
| D63 | Synchronised animation (lattice + S/E/Z/R counts drawn up to the current time) as `animation.mp4` and `animation.gif`, next to `lattice.gif`. | A3 Table 1 (GIF only) | Meeting feedback 23 Nov; a GIF cannot be paused, an MP4 in PowerPoint can. | Gard |
| D64 | Playback speed `frames_per_second` (15 explore, 8 presentation) and `--fps`. | — | PowerPoint has no speed control, so speed is fixed when rendering. | Gard |
| D65 | Third mode `presentation`: N = 5 (or 7), one frame per real event, event named in the title and its cells outlined; output `results/presentation/`. | A2 §2, A3 §2.1 (explore and batch only) | Meeting wish: show the lattice configuration event by event in the talk. | Gard |
| D66 | Presentation scenario configs at N = 5 and 7, seeds by the D15 rules (`scan.jl --presentation --N 5`); `demo.jl --presentation`. | A2 §3 | Same rules fixed in advance; turned out to be the same seeds as at N = 50. | Gard |
| D67 | `run.jl --dry-run` prints the replications a config entails; scan, verify and mini_N stay scripts (proposed language extension). | Assignment "Reflect on Experiment Language" | Makes the semantics executable; scripts are mini-experiments before the sweeps. | Gard |
| D68 | Static-lattice check (µ = 0) dropped (replaces D37). | A3 §3.3, D9, D37 | Would need a static mode, a new terminal outcome and a wrapping criterion: a different model. | Gard |
| D69 | Alemi et al. are the model's inspiration, not a benchmark; no comparison with their α_c. | A3 §3.3, A4 §3.3 | Core logic differs (movement through R, span = S = 0); no purpose requires it. | Gard |
| D70 | Largest-cluster collapse near α ≈ 0.4 explained as site percolation of the final agent pattern (occupation 1 − α, threshold α ≈ 1 − p_c ≈ 0.407); Figure 8. | A2 S4 (cluster size vs α) | Closes the open question of the 23 Nov meeting with existing data. | Gard |
| D73 | Alemi et al. §IV single-occupancy lattice + §V augmentations (E state, zombie motion, Next-Reaction method) is the base model; each extension and its effect on α_c made explicit; 0.437 is not a target, the deviation is explained (replaces D69). | A3 §3.3, A4 §3.3 | Gives the report a reference model to state the extensions against. | Gard |
| D74 | Report variant of the lattice stills (`still_*_report`): no legend, footnote or axis labels, square, larger font, short title; written next to the existing stills. | A3 Table 1, D22 | Four stills in a 2×2 grid at half text width; the caption states colours and centring once. | Gard |
| D75 | Early-extinction figure: one grouped legend (Prediction / Measure / β) below the axis, 600×540, font 16; `cluster_collapse` exported at the same size. | D46 figure (5) | 9-entry legend covered data and was unreadable at half text width; the lower right holds data, so the legend went below. | Gard |
| D76 | `p_hat_beta<β>` and `early_extinction` resized for half text width (600×520, font 23 ≈ 8.5 pt printed), legends below the axis as grouped legends; report stills without title and tick labels (replaces the short title of D74). | D46 figure (1), D74 | Text printed at ≈ 4 pt; the larger legend covered data; the subcaptions carry α, seed and t. | Gard |

Also note any difference between the code and the Assignment 5 class diagram or the
Assignment 4 state diagram (for example an extra agent attribute needed by the
scheduler), so the diagrams can be updated for the report's "Structure and Behaviour"
section.

### Diagram updates (D11, decided by Gard 2026-11-17)

Apply to the A5 Appendix A diagrams for the report's "Structure and Behaviour" section.
Values below use the A5 fixture parameters β = 1.0, κ = 0.5, µ = 25.0, ν = 1.0.

**Fig. 2 (class diagram)**
- Agent: add `t_next : Real` (absolute time of its one valid pending event; ∞ when
  parked), `rate : Real {rate ≥ 0}` (rate of that pending event),
  `t_created : Real {t_created ≥ 0}` (bite time; 0 for the initial zombie).
- Lattice: add `nBites, nKills, nMoves, nConversions : Integer {≥ 0}`.
- Association Lattice ◆— Agent: name the agent-side role `lattice` (needed for the OCL
  below to reach the parameters via `self.lattice.env`).
- OCL additions:

```
context Agent inv RateExposed:
  self.mode = Mode::E implies self.rate = self.lattice.env.ν
context Agent inv RateZombie:
  self.mode = Mode::Z implies self.rate =
    (self.lattice.env.β + self.lattice.env.κ) * nS(self.position)
    + (if nR(self.position) > 0 then self.lattice.env.µ else 0 endif)
context Agent inv Pending:
  (self.rate > 0 implies self.t_next >= self.lattice.t) and
  (self.rate = 0 implies self.t_next = ∞)          -- parked (Blocked)
context Agent inv Created:
  self.t_created <= self.lattice.t
context Lattice inv TotalRate:
  self.Λ = self.agents->collect(rate)->sum()
context Lattice inv Counters:
  self.S = self.N * self.N - 1 - self.nBites and
  self.E = self.nBites - self.nConversions and
  self.Z = 1 + self.nConversions - self.nKills and
  self.R = self.nKills
```
(`nS(x)`, `nR(x)` = number of susceptible / vacant von Neumann neighbours of x, as in
A4 Table 1.)

**Fig. 1 (initial state, N = 3)**: lattice `nBites = nKills = nMoves = nConversions = 0`;
z1: `rate = 6.0` (= (β+κ)·4), `t_next = 0.2` (the first waiting time used in the A5
text), `t_created = 0.0`. Check: Λ = Σ rate = 6.0.

**Fig. 3 (contained, t = 4.73)**: no agents; lattice `nBites = 1, nConversions = 1,
nKills = 2, nMoves = 0` (matches the caption: (2,2) bit (1,2), it converted, both
killed). Check: R = nKills = 2, S = 9 − 1 − 1 = 7.

**Fig. 4 (spanning, t = 12.4)**: lattice `nBites = 8, nConversions = 7, nKills = 2`,
`nMoves` any value ≥ 0 (moves change no counts; e.g. 0). Agents (rate, t_next):
z1 (1,2) 25.0; z2 (1,3) 25.0; z3 (2,1) 25.0; z4 (2,2) 0.0, t_next = ∞ (Blocked);
z5 (2,3) 25.0; z6 (3,1) 25.0; e1 (3,2) 1.0. Each finite t_next is some value > 12.4;
t_created ≤ 12.4 for all, and t_created < conversion time for z2..z6 (z1 or whichever
is the initial zombie has t_created = 0). Check: Λ = 5·25 + 1 = 126.0,
S = 9 − 1 − 8 = 0, E = 8 − 7 = 1, Z = 1 + 7 − 2 = 6, R = 2.

**Names in the code vs the diagram (Phase 1):** the enumerations are
`CellState = {Susceptible, Removed, Occupied}` and `Mode = {Exposed, Zombie}`
(`src/types.jl`) instead of the one-letter literals S, R, O, E, Z of A5 Fig. 2, because
one-letter constants would clash with the counts S, E, Z, R in the code. The agent type
is called `Individual`; `id` and `pos = (i, j)` (row, column) come from Agents.jl's
`GridAgent{2}`. The class `Environment` is the struct `Params` (β, κ, µ, ν, α, N), with
κ = α·β derived in its constructor (D16).

**Config input (Phase 1, `src/config.jl`):** besides the A3 §3.2 checks (missing or
invalid field → refuse to run), the parser also rejects unknown field names (a typo
such as `alpah` would otherwise be silently ignored), `kappa` (D16), a sweep with
`capture_snapshots = true` (A2 §2: batch runs record no snapshots), grids that are not
strictly increasing (the grid index j of D2 follows config order), and a config without
any cut-off (A3 §1.4).

## 2. Language / tool (report §2 "Language")

Julia + Agents.jl: which parts of Agents.jl are used, which were replaced by own code
and why.

### Experience with the tool
Pain points, surprises, things that worked well, API limitations found (Phase 0 findings
go here), performance observations, ideas for improvement.

**Phase 0 findings (2026-11-17, Agents.jl 7.1.0, Julia 1.13.3; read from the installed
source `src/core/model_event_queue.jl`, `src/simulations/step_eventqueue.jl`,
`src/simulations/collect.jl`, `src/spaces/grid_single.jl`):**
- The `EventQueueABM` queue is a binary heap of `(agent id, event index) ⇒ time`. There
  is no API to cancel or update a queued event. Events of removed agents are skipped
  when popped (`process_event!` checks that the agent still exists).
- With the default auto-generation, `add_event!(agent, model)` evaluates the
  propensities once, picks one event and draws its time from them; the time is never
  corrected afterwards. For our model, where a zombie's rates change with its
  neighbourhood, this is not an exact sample → D1 (Next-Reaction on top of the queue,
  with lazy deletion and Gibson–Bruck rescaling).
- `add_event!(agent, event_idx, Δt, model)` schedules a given event at a given delay,
  and `abmtime(model)` is readable inside an action, which is what makes D1 possible.
- `step!(model)` processes exactly one event; `step!(model, t::Real)` stops exactly at
  t0 + t; `step!(model, f)` checks `f(model, t)` after every event.
- `run!` advances an `EventQueueABM` in fixed `dt` chunks (default 0.01) and checks the
  stop condition and `when` only between chunks; `abmvideo` also steps by `dt` → D12,
  D14 (own loop and own GIF rendering).
- `GridSpaceSingle` defaults to `metric = :chebyshev` (8 neighbours); `:manhattan` is
  supported, as A3 §2.2 anticipated. Still to verify by test (Phase 2): exactly the 4
  von Neumann neighbours with periodic wrap at the lattice edge.
- The documentation calls the default timing "Gillespie"-like, but it is not exact once
  rates depend on the neighbourhood; this is easy to miss without reading the source.

**Phase 8 — choice of N (21 Nov, `results/setup/20261121-mini_N`, D48, D49, D54):** at
µ/β = 25, α = 0.5: 0.009 / 0.088 / 0.46 / 14.3 s per replication at N = 25 / 50 / 100 / 250
(spanning runs 0.02 / 0.16 / 1.4 / 27.6 s, 64 million events at N = 250, 4.6 MiB per
model, no cut-offs). The four β of D47 together cost 1.36× the µ/β = 25 cost (measured at
N = 100: relative 1, 0.20, 0.09, 0.07). Cost grows ≈ N³ (fit over N = 50–250: N^3.2; between
100 and 250: N^3.8). `feasibility.png/.pdf`: predicted sweep time vs N with the 24 h budget;
largest feasible N ≈ 380 (fit) or ≈ 340 (local slope); chosen N = 250 (largest size on the
spec's list; both sweeps ≈ 12–13 h, leaving margin).

**Phase 6 note (2026-11-20):** sweep throughput on the 8-core Coder server with µ = 1:
≈ 200 replications/s at N = 20 and ≈ 130/s at N = 100 (α = 0.3–0.7, β = 1 and 4). The
cost per spanning run grows with N² and with µ (D30), so µ = 1 sweeps are cheap; input
for the N mini-experiment (Phase 8).

**Phase 5 note (2026-11-20):** the independent Gillespie simulator (`src/reference.jl`)
is ≈ 60 lines and needs no Agents.jl at all; at N = 8 it is fast enough for thousands of
runs, but it rebuilds the full event list after every event (O(N²)), which is exactly
the cost the EventQueueABM + Next-Reaction design avoids for large N.

**Phase 3 findings (2026-11-19):**
- `add_event!(agent, idx, Δt, model)` stores `Δt + abmtime(model)`, which need not round
  to the same `Float64` as the absolute time we store on the agent; the exact
  staleness test needs the same value in both places, so entries are pushed directly
  with `push!(abmqueue(model), (id, 1) => t_abs)` (documented accessor, internal heap).
- `step!(model)` (no time argument) processes exactly one queue entry, and
  `step!(model, Δt)` stops exactly at the requested time when the next event is later;
  together with `first(abmqueue(model))` this is all the event loop needs.
- Cost of lazy deletion: with µ = 25, β = 1, α = 0.3, N = 100 a spanning run had
  ≈ 8 million real events and ≈ 6 million skipped out-of-date entries (≈ 0.75 per real
  event; most events are moves, and each move rescales the zombies on both sides),
  ≈ 3.6 s per spanning run on one core; contained runs end within milliseconds.
  First input for the N mini-experiment (spec §14).

## 3. Non-obvious code (report §4 "Implementation")

The exam asks to "explain the code that is not completely obvious". For each item: file
and function, what it does, why it is done this way, and a short code excerpt
(≤ 15 lines) suitable for a `lstlisting` block. Expected candidates: the event scheduler
(D1), the rate/affected-agents update, the state-transition guard, cluster search, seed
derivation, resumable batch writing, the logistic fit and delta-method SE.

**Seed derivation (D2), `src/config.jl`, `grid_index` / `replication_seed`:** j runs
over (β, α) pairs jointly in config order, so no two replications of a sweep share a
seed; tested for all 62 000 seeds of the placeholder sweep (`test/test_config.jl`).

```julia
function grid_index(cfg::SweepConfig, b::Integer, a::Integer)
    nα = length(cfg.alphas)
    return (b - 1) * nα + (a - 1)
end
replication_seed(cfg, b, a, k) = cfg.base_seed + grid_index(cfg, b, a) * cfg.M + k
```
(bounds checks omitted in the excerpt.)

**State-transition guard (spec §7, Invariant 4), `src/events.jl`, `set_cell!`:** the
only function that writes the state matrix; every event goes through it.

```julia
const LEGAL_CELL_CHANGES = ((Susceptible, Occupied), (Occupied, Removed), (Removed, Occupied))

function set_cell!(model, pos, from::CellState, to::CellState)
    state = abmproperties(model).state
    current = state[pos...]
    current == from || throw(InvariantViolation(
        "cell $pos is $current, expected $from before changing it to $to"))
    (from, to) in LEGAL_CELL_CHANGES ||
        throw(InvariantViolation("illegal cell change $from → $to at $pos"))
    state[pos...] = to
end
```
An explicit `throw` rather than `@assert`, so the check cannot be compiled away.

**Next-Reaction scheduling inside EventQueueABM (D1), `src/scheduler.jl`:** one queue
entry per agent is valid; the agent stores its time in `t_next`. Out-of-date entries
stay in the queue (it has no cancel/update) and are skipped when they come up:

```julia
function fire!(agent::Individual, model)
    t = abmtime(model)
    lat = abmproperties(model)
    if t != agent.t_next          # an out-of-date entry: the clock was updated since
        lat.n_stale += 1
        return nothing
    end
    ...
```
When a neighbour's event changes a zombie's rate, its pending time is rescaled
(Gibson & Bruck 2000) instead of redrawn:

```julia
function reschedule!(model, zombie::Individual)
    a_new = zombie_rate(model, zombie.pos)
    a_old = zombie.rate
    a_new == a_old && return nothing
    if a_new == 0.0                               # Blocked: park, no valid entry
        zombie.rate = 0.0; zombie.t_next = Inf
    elseif a_old == 0.0                           # was parked: fresh exponential
        schedule_fresh!(model, zombie, a_new)
    else                                          # t_new = t + (a_old/a_new)(t_old − t)
        t = abmtime(model)
        zombie.rate = a_new
        push_entry!(model, zombie, t + (a_old / a_new) * (zombie.t_next - t))
    end
end
```
Which zombies are rescheduled follows A4 Table 3 (`fire_zombie!`): after a bite at y
the zombies around y; after a kill at x those around x; after a move x→y those around
x and around y; the acting zombie and a new exposed agent get fresh draws. When a
zombie fires, its stored rate is compared with the rate its neighbourhood implies; a
mismatch (an update missed by the Table 3 logic) throws `InvariantViolation`.

**Event loop (D14, D20), `src/replication.jl`, `run_model!`:** `step!(model)` processes
exactly one queue entry; before it, the next event time is read with
`last(first(abmqueue(model)))` so the time cut-off stops before an event past it, and
after it the terminal checks run only if a real event happened (counters changed).

**Cluster search without clearing, `src/clusters.jl`, `cluster_sizes`:** a breadth-first
search that starts only from agent cells (O(E + Z), not O(N²)). Instead of clearing a
visited-matrix before every search, each search uses a new "stamp" number; a cell
counts as visited iff `mark[i, j] == stamp`, so nothing is reset between searches.

**Snapshots at exact multiples of τ, `src/replication.jl`, `take_snapshots!`:** before
each event the loop records every snapshot time k·τ that lies before the next event
time — the state cannot change between events, so this is the state "left by the last
event before t" (A4 §3.1). Times are computed as k·τ, not by repeated addition, so they
are exact multiples. Tested against a replay of the event trace.

**Centred pictures (D31), `src/plots.jl`, `centred`:** `circshift(frame, (c − i₀, c − j₀))`
moves the initial zombie's cell (i₀, j₀) to the centre cell c = N ÷ 2 + 1; on a torus
this is only a choice of where to cut it for drawing.

**Parallel sweep with crash-safe output (D40, D41, D6), `src/batch.jl`, `run_sweep`:**
the replications to run are a list in round-robin order; every thread takes the next
index from an atomic counter, runs that replication with its own model and RNG, and
appends one CSV line under a lock, flushing it at once:

```julia
worker() = while !stop[]
    i = Threads.atomic_add!(next, 1)       # next task, no two threads get the same
    i > length(tasks) && break
    b, a, k = tasks[i]
    r = runner(cfg, b, a, k)
    lock(file_lock) do
        println(file, csv_row(cfg, b, a, k, r)); flush(file)
    end
end
```
(error handling omitted). A row is either complete or, after a crash, a half line
without a newline, which `completed_pairs!` cuts off before resuming; the (j, k) pairs
already present are skipped. Results do not depend on the thread count because every
replication's RNG is seeded from (j, k) alone (D2).

**α_c and its SE from the logistic fit (A3 §1.3, D44), `src/analysis.jl`,
`logistic_estimate`:** logit p = b0 + b1·α is fitted with GLM.jl to every terminated
replication (y = 1 if it spanned). p = 0.5 where b0 + b1·α = 0, so α_c = −b0/b1; its SE
comes from the delta method with the coefficient covariance V:

```julia
m = glm(hcat(ones(length(α)), α), y, Binomial(), LogitLink())
b0, b1 = coef(m)
αc = -b0 / b1
g  = [-1 / b1, b0 / b1^2]          # gradient of α_c with respect to (b0, b1)
se = sqrt(g' * vcov(m) * g)        # delta method
```
k = −b1 is the sharpness; for p = 1 − α the logistic slope at the midpoint, k/4, is 1,
so k ≈ 4 is the early-extinction prediction (D44).

**Per-event check of the touched cells (D4, D17), `check_cell`:** compares the state
matrix with Agents.jl's space, `cell(model, pos) == Occupied` ⇔
`id_in_position(pos, model) != 0`, for the ≤ 2 cells an event changed; together with
a consistent initial state this keeps the whole lattice consistent by induction.

**Neighbour table, `src/model.jl`, `neighbour_table`:** the 4 neighbours of every cell
are computed once with `mod1` (up, down, left, right) and stored in an N×N matrix of
tuples, so neighbourhood queries during a run allocate nothing (measured: 0 bytes);
tested against Agents.jl's `nearby_positions` for every cell.

**`Bool` is a number in Julia, `src/config.jl`, `is_number`:** `Bool <: Integer`, so
`beta = true` in a TOML file would silently become β = 1. The validator excludes
`Bool` explicitly: `is_number(v) = v isa Real && !(v isa Bool)`.

**α grid from `{ start, stop, step }`, `expand_range`:** values are computed as
`start + i·step` and rounded to 12 decimals, so the grid contains 0.4 rather than
0.39999999999999997, and α values in the output match the config exactly.

**Per-event snapshots, `src/replication.jl`, `Recorder.per_event` (D65):** presentation
mode reuses the explore event loop. After each *real* event (an out-of-date queue
entry changes no counter and is skipped by the `continue` before it) one line adds a
snapshot:

```julia
n_events(lat) == events_before && continue
rec.per_event && record_snapshot!(rec, model, abmtime(model))
```

Together with the event trace (`trace = true`), frame k + 1 is the state just after
event k, which is how the title and the blue outlines are drawn. A test checks that
consecutive frames differ only in the cells of that event, and that recording does not
change the run (D18).

**Animation with Makie Observables, `src/plots.jl`, `write_animation` (D63):** the
figure is built once; the lattice matrix, the title, the outlined cells and the number
of points shown in the count curves are `Observable`s, and `@lift` derives the plotted
data from them. `record(fig, path, frames)` then only updates these values for every
frame and writes the video; the file extension (`.mp4`, `.gif`) picks the format. The
count axes are fixed in advance (t from 0 to t_end, counts 0 to N²), so the plot does
not rescale while it plays.

**What a config entails, `src/config.jl`, `entailed_replications` (D67):** the
meaning of a sweep config as data: one row per (b, a, k) with
`seed = replication_seed(cfg, b, a, k)`. `run.jl --dry-run` prints it, and a test
checks it against the seed function the sweep uses.

## 4. Pros, cons and alternatives (report §4)

For each major choice: what was chosen, the alternative(s), and the trade-off as
observed in practice (with numbers where available).

## 5. Scenarios: expectations vs results (report §5, presentation demo)

One entry per Assignment 2 scenario (contained, spanning, critical): expectation from
Assignment 2 (trigger, processing, output), config file and seed, how the seed was
chosen, what the run showed, paths to GIF / state-count plot / table, and any deviation
from the expectation with an explanation.

**Common setup (20 Nov, D24, D25, D30, D32):** N = 50, β = 1, µ = 1, ν = 1, τ = 0.5;
configs in `configs/scenarios/`, generated by `scripts/scan.jl` (µ = 1, M = 400; scan
folder `results/setup/20261120-scan-M400`: 400 runs per α at α = 0.05…0.95, 1.0, 1.2).
Scan estimate α_c ≈ 0.483 (linear interpolation of the 0.5 crossing; SE ≈ 0.025 per
point); 400 further runs at α = 0.48 gave p̂ = 0.54 ± 0.02. Seeds: the first seed in scan
order matching a rule fixed in advance (D15); the header of each config states rule,
skipped seeds and probabilities. Run all with `julia --project=. scripts/demo.jl`
(40 s from a fresh Julia start, mostly compilation; each simulation < 1 s). Figures:
`results/explore/<date>-<config name>-seed<seed>/` (D33) with `lattice.gif`,
`still_*.png/.pdf` (plus `still_*_report.png/.pdf` for the report's 2×2 grid, D74),
`state_counts.png/.pdf`; pictures centred on the initial zombie
(D31), grid lines between cells (D34).

| Scenario (A2) | α | Seed (skipped) | Rule | p̂(span) at that α | P(rule) | Result |
|---|---|---|---|---|---|---|
| 1 Contained (α > α_c) | 0.80 | 6003 (2) | contained with ≥ 1 conversion | 0.20 ± 0.02 | 0.34 | contained at t = 1.7 after 1 bite, 2 kills |
| 2 Spanning (α < α_c) | 0.20 | 1201 (0) | spans | 0.75 ± 0.02 | 0.75 | spans at t = 55.9 (2 499 bites, 522 kills) |
| 3 Critical (α ≈ α_c), seed A | 0.48 | 8402 (1) | spans | 0.54 ± 0.02 | 0.54 | spans at t = 90.7 (2 499 bites, 1 261 kills) |
| 3 Critical (α ≈ α_c), seed B | 0.48 | 8401 (0) | contained | 0.54 ± 0.02 | 0.46 | contained at t = 0.4: the first zombie is killed in its first event |
| Illustration α = 1 (D28, not a scenario) | 1.00 | 7651 (50) | contained with ≥ 125 bites (5 % of N², D29) | 0.01 ± 0.00 | 0.04 | contained at t = 167.7 after 208 bites, 209 kills |

**Expectation vs result:**
- *Contained (A2 §3.1):* "converts a handful of cells, small cluster in early snapshots,
  shrinks, Z = 0 ∧ E = 0". Matches, but very short: contained runs at α = 0.8 end within
  a few events (early extinction, §0); only 36 % of runs at α = 0.8 even show a
  conversion.
- *Spanning (A2 §3.2):* "cluster grows across successive snapshots until S = 0". Matches:
  one compact front grows outward from the seed (still: `still_middle`), zombies and
  removed cells mixed behind the front, exposed cells on the front.
- *Critical (A2 §3.3):* the defining signature — same α, one seed spans, one is
  contained, p̂ ≈ 0.5 — is reproduced (p̂ = 0.54 ± 0.02 at α = 0.48). The expected picture ("large,
  ragged, holey region" that stalls and breaks through) does **not** occur at α_c: the
  contained seed dies in its first event, the spanning one grows steadily. Explanation:
  §0 (early extinction; containment after growth is practically impossible for α < 1).
- *Illustration at α = 1 (β = κ):* this is where A2's critical picture appears — a
  large outbreak (208 bites) whose region becomes mostly removed cells, with a few
  zombies on its edge, that is still contained. α = 1 is the critical point of the
  branching process (each lineage neither grows nor shrinks on average); by A2's
  inequality it belongs to "contained" (p̂ = 0.02).

**Presentation mode (D65, D66, 23 Nov):** the same four A2 scenarios at N = 5
(`configs/presentation/N5/`, and `N7/`), one frame per event, run by
`julia --project=. scripts/demo.jl --presentation [--N 7] [--fps 4]`, output in
`results/presentation/<date>-<scenario>-N<N>-seed<seed>/` (`animation.mp4` for
PowerPoint, `animation.gif`, `lattice.gif`, `events.csv`, stills, state counts). The
seed rules gave the same seeds as at N = 50 (6003, 1201, 8402, 8401); a scan at N = 5
gave p̂ = 0.83 / 0.56 / 0.26 at α = 0.2 / 0.48 / 0.8, i.e. 1 − α already on a 5 × 5
lattice. Results at N = 5: spanning 85 events (t = 7.2), critical span 124 events
(t = 8.6), contained 5 events (1 bite, 2 kills, t = 1.7), critical contained 1 event
(the zombie is killed at once, t = 0.4). The two contained videos are short: that is
early extinction (§0) shown literally; the final frame is held for 1 s.

## 6. Evidence of correctness (report §6 "Discussion")

Table of checks: fixture tests, invariant/fuzz tests, reproducibility, confrontation
outcome, latent period, rate scaling, MSD, estimator behaviour. Columns: check,
expected, observed, SE / tolerance, pass, where the output is.

| Check | Expected | Observed | Tolerance | Pass | Where |
|---|---|---|---|---|---|
| Fixture 1, initial state (A5 Fig. 1) | S,E,Z,R = 8,0,1,0; Λ = 6.0; regime Engaged | as expected | exact | ✔ | `test/test_model.jl` |
| Fixture 2, one bite (A5 §3 example) | S,E,Z,R = 7,1,1,0; Λ = 5.5 | as expected | exact | ✔ | `test/test_events.jl` |
| Fixture 3, contained (A5 Fig. 3) | S,E,Z,R = 7,0,0,2; Λ = 0.0; contained | as expected | exact | ✔ | `test/test_model.jl` |
| Fixture 4, spanning (A5 Fig. 4) | S,E,Z,R = 0,1,6,2; Λ = 126.0; (2,2) Blocked, 5 Roaming; spanning | as expected | exact | ✔ | `test/test_model.jl` |
| Fig. 1 → Fig. 3 by events (bite, convert, kill, kill) | final matrix = Fig. 3; bites/conversions/kills = 1/1/2 | as expected | exact | ✔ | `test/test_events.jl` |
| Legal cell changes (Invariant 4, cell form) | only S→O, O→R, R→O accepted; all 6 other pairs throw | as expected | exact | ✔ | `test/test_events.jl` |
| Event preconditions (Table 2, A5 OCL) | 10 violating calls throw `InvariantViolation`, state unchanged | as expected | exact | ✔ | `test/test_events.jl` |
| Regime classification (A4 Table 1) | 4 neighbourhoods → 4 regimes; move unblocks/blocks neighbours (Table 3) | as expected | exact | ✔ | `test/test_model.jl`, `test/test_events.jl` |
| Runtime checks (D4, D17) | corrupted touched cell / counter caught after the event; corrupted distant cell caught by the full check or `debug_checks` | as expected | exact | ✔ | `test/test_events.jl` |
| Neighbour table vs Agents.jl | equals `nearby_positions` (periodic, Manhattan) for every cell, N = 3, 4, 7 | as expected | exact | ✔ | `test/test_model.jl` |
| Reproducibility (spec §9.2 item 5) | same seed ⇒ identical event trace (and hash); different seeds differ | as expected | exact | ✔ | `test/test_replication.jl` |
| Fuzz with all checks after every event (D4 `debug_checks`) | no `InvariantViolation`; every run terminates | 288 runs in the suite; 3 120 runs by hand (N = 3…15, α ∈ {0.1, 0.3, 0.45, 0.7, 1.5}, µ ∈ {0.1, 2, 25, 100}): 1 452 span, 1 668 contained, 0 violations | exact | ✔ | `test/test_replication.jl`; manual run 19 Nov |
| Stored clocks vs neighbourhood (D1) | every agent's `rate` = rate implied by its neighbourhood after every event | as expected (part of the fuzz) | exact | ✔ | `check_rates` |
| Rate scaling, same seed (D13a) | ×2: identical events, times exactly halved; ×3: same events, t_end / 3 | as expected (10 seeds) | exact / ≈ | ✔ | `test/test_replication.jl` |
| Cut-offs (D20) | event cut-off stops at exactly the limit; time cut-off gives the same path up to it and stops before the next event; terminal outcome wins at the limit | as expected | exact | ✔ | `test/test_replication.jl` |
| Clusters (spec §8) | A5 Fig. 4 → [7]; single zombie, no zombie, R between agents → none; wrap-around cluster found; sizes sorted | as expected | exact | ✔ | `test/test_clusters.jl` |
| Snapshots (A4 §3.1) | at exact multiples of τ plus t_end; counts equal a replay of the trace up to each snapshot time; frame colours match counts | as expected | exact | ✔ | `test/test_clusters.jl` |
| Capturing does not change the run (D18) | same seed with/without capture and with any cluster interval K: same outcome, t_end, events | as expected | exact | ✔ | `test/test_clusters.jl` |
| First event of the initial zombie (informal, ahead of Phase 5) | P(bite) = 1/(1+α) = 0.6667 at α = 0.5 | 0.6647 ± 0.0033 (20 000 seeds), z = −0.59 | 2 SE | ✔ | manual run 19 Nov |

| Batch: thread independence (plan Phase 6) | tiny sweep (N = 20, 2 β × 5 α × M = 20) on 1 and 8 threads gives identical rows | identical in all columns except wall time | exact | ✔ | manual run 20 Nov; `test/test_batch.jl` (each row = single replication with its seed) |
| Batch: resume (D40) | Ctrl-C (SIGINT) after 25 s of a 6 000-replication sweep, then `--resume` | stopped cleanly at 2 070; resume ran 3 930; 6 000 rows, all (j, k) distinct; second resume reports "complete"; half-written last line cut off (test) | exact | ✔ | manual run 20 Nov; `test/test_batch.jl` |
| Batch: abort on error (D6) | injected InvariantViolation stops the sweep, `errors.log` with grid point, k, seed, error | as expected | exact | ✔ | `test/test_batch.jl` |

| Estimator recovers a known curve (plan Phase 7) | synthetic logistic data (α_c = 0.45, k = 8, 16 α × 400): estimates within 3 SE; synthetic p = 1 − α: line slope −1, intercept 1 within 3 SE | as expected | 3 SE, fixed seed | ✔ | `test/test_analysis.jl` |
| Criterion 5, estimator behaviour (A2 §5.2) | CI width ∝ 1/√M; fewer local wrong-way steps of p̂ with larger M | test sweep (N = 50): CI width 0.042 → 0.030 → 0.020 (β = 1) and 0.047 → 0.030 → 0.021 (β = 4) for M = 100 → 200 → 400; wrong-way steps 8 → 8 → 5 and 7 → 7 → 6 of 20 | — | ✔ | `analysis/estimator_behaviour.csv` |
| Criterion 5 on the production sweep (fine N = 250) | CI width ∝ 1/√M | CI width 0.034 → 0.026 → 0.018 (µ/β = 25), 0.040 → 0.027 → 0.018 (µ/β = 4), 0.040 → 0.032 → 0.021 (1), 0.047 → 0.033 → 0.020 (0.25) for M = 250 → 500 → 1000; wrong-way steps 4/5/4/4 → 2/0/2/1 of 10 | — | ✔ | `results/batch/20261121-fine_N250/analysis/estimator_behaviour.csv` |
| p̂ vs 1 − α on the whole curve (wide N = 250, β pooled, 1 600 runs per α) | p̂ = 1 − α for α < 1 | \|z\| ≤ 2.2 at all 19 α from 0.05 to 0.95 (two of 19 beyond 2, as expected by chance); p̂ = 0.003 at α = 1, 0 at 1.2 | 2 SE | ✔ | manual check 22 Nov; figure `p_hat_beta*` |
| Straight-line fit (D55) | slope −1, intercept 1 | fine N = 250: \|z\| ≤ 1.63; wide N = 250: \|z\| ≤ 1.54 | 2 SE | ✔ | `analysis/estimates.csv` |
| Production sweeps ran cleanly | no errors, no cut-offs | 199 200 replications in 5 sweeps: 0 errors, 0 cut-offs | exact | ✔ | `results/setup/20261121-production.log` |

**Phase 5 statistical checks (20 Nov, `scripts/verify.jl`, output
`results/setup/20261120-verify/checks.csv`; pass rule D38: |z| < 2 pass, 2 ≤ |z| < 3
re-run once with 4× samples and new seeds, |z| ≥ 3 fail).** z = (observed − expected)/SE.

| Check | Expected | Observed | SE | z | n | Verdict |
|---|---|---|---|---|---|---|
| Confrontation P(bite) at α = 0.3 (N = 20, 200 runs) | 0.76923 | 0.76601 | 0.00159 | −2.03 | 70 357 confr. | re-run |
| … re-run, 800 runs, new seeds | 0.76923 | 0.76753 | 0.00078 | −2.19 | 293 327 | inconclusive (D38) → investigated, see below |
| Confrontation P(bite) at α = 1.0 (2000 runs) | 0.5 | 0.50157 | 0.00162 | 0.97 | 95 167 | pass |
| Latent period mean, contained runs (A4 method), ν = 1 | 1.0 | 0.9797 | 0.0166 | −1.23 | 3 387 periods | pass |
| Latent rate, all runs with censored exposed agents, ν = 1 | 1.0 | 0.9972 | 0.0024 | −1.14 | 169 668 conv. | pass |
| Rate scaling ×2, p̂ difference (D13b) | 0 | 0.015 | 0.0158 | 0.95 | 2×2000 runs | pass |
| Rate scaling ×2, c·mean(t_end) − mean(t_end) | 0 | 0.646 | 0.626 | 1.03 | 2×2000 | pass |
| Rate scaling ×4, p̂ difference | 0 | −0.018 | 0.0158 | −1.14 | 2×2000 | pass |
| Rate scaling ×4, c·mean(t_end) − mean(t_end) | 0 | −0.679 | 0.633 | −1.07 | 2×2000 | pass |
| MSD at µ = 1, t = 20 (= µt) | 20 | 19.86 | 0.144 | −0.96 | 20 000 walks | pass |
| MSD at µ = 5, t = 10 | 50 | 49.78 | 0.356 | −0.63 | 20 000 | pass |
| Engine vs reference (α = 0.3, µ = 1, N = 8): P(span), mean t_end, mean bites, mean kills (differences) | 0 | 0.007, 0.056, 0.46, 0.072 | 0.010, 0.126, 0.64, 0.196 | 0.71, 0.44, 0.72, 0.37 | 2×4000 | pass |
| Engine vs reference (α = 0.6, µ = 5, N = 8) | 0 | −0.005, −0.016, −0.20, −0.087 | 0.011, 0.201, 0.67, 0.376 | −0.44, −0.08, −0.29, −0.23 | 2×4000 | pass |
| Engine vs reference (α = 1.0, µ = 1, ν = 2, N = 8) | 0 | 0.0003, 0.23, 0.24, 0.26 | 0.006, 0.34, 0.39, 0.33 | 0.04, 0.68, 0.61, 0.81 | 2×4000 | pass |

**Investigation of the inconclusive confrontation check (20 Nov, scratch scripts):**
Two more samples also gave z ≈ −2 for the engine (N = 20, 3 200 runs: −1.96; N = 8,
20 000 runs: −1.80; the N = 8 sample shared seeds with the N = 20 one, so they are not
independent), while the independent reference simulator measured the same way gave
−0.14 and +0.97. By Wald's identity the expected number of bites is exactly
1/(1+α) times the expected number of confrontations for any stopping rule, so the check
is unbiased. Large samples then showed no bias: N = 8, 200 000 runs:
mean(bites − p·confrontations) = 0.008 ± 0.007 (z = +1.12), and P(bite) at each of the
first 80 confrontation positions consistent with 1/(1+α); N = 20, 40 000 runs:
z = +0.47 (pooled P(bite) 0.76928 vs 0.76923). A real bias of the earlier size would have
given z ≈ −7 there. The SE is calibrated: 12 blocks of 3 333 runs had z-values with mean
0.13, SD 0.79, one of 12 beyond ±2. Conclusion: no detectable bias in 240 000 runs; the
earlier values near −2 were chance (an unusually consistent run). Reported as is.

## 7. Main results

α_c per β (logistic and interpolation, with uncertainty), α_c vs µ/β, finite-size
comparison, correlations. Paths to figures and CSVs.

**Final results (production sweeps 21–22 Nov; D47–D58; guide with figures and commands in
`docs/RESULTS.md`).** µ = ν = 1, β ∈ {0.04, 0.25, 1, 4}; fine grid α = 0.40…0.60 step
0.02, M = 1000; wide grid 21 α (0.05…0.95, 1.0, 1.2), M = 400. 199 200 replications, 0
errors, 0 cut-offs; ≈ 13.5 h on 8 threads (N = 250 fine 7.8 h, wide 4.9 h).

Headline (fine, N = 250, logistic fit; ± SE):

| µ/β (β) | α_c | 95 % CI | k | line α_c (slope, z vs −1) | interpolation (crossings) |
|---|---|---|---|---|---|
| 25 (0.04) | 0.5010 ± 0.0046 | 0.492–0.510 | 4.15 | 0.5010 (−1.028, −0.38) | 0.479 (1) |
| 4 (0.25) | 0.5036 ± 0.0046 | 0.495–0.513 | 4.15 | 0.5035 (−1.026, −0.35) | 0.515 (1) |
| 1 (1) | 0.5014 ± 0.0054 | 0.491–0.512 | 3.54 | 0.5013 (−0.878, 1.63) | 0.489 (1) |
| 0.25 (4) | 0.5004 ± 0.0050 | 0.491–0.510 | 3.82 | 0.5004 (−0.947, 0.71) | 0.508 (1) |

Finite-size check (fine sweeps, logistic α_c ± SE):

| µ/β | N = 50 | N = 100 | N = 250 |
|---|---|---|---|
| 25 | 0.5025 ± 0.0044 | 0.4992 ± 0.0047 | 0.5010 ± 0.0046 |
| 4 | 0.4984 ± 0.0052 | 0.4945 ± 0.0046 | 0.5036 ± 0.0046 |
| 1 | 0.4997 ± 0.0048 | 0.5017 ± 0.0048 | 0.5014 ± 0.0054 |
| 0.25 | 0.5039 ± 0.0043 | 0.4924 ± 0.0054 | 0.5004 ± 0.0050 |

Trend dα_c/dlog10 N = +0.0006 ± 0.0048 (z = 0.12); all 12 within 1.5 SE of 0.5; pooled
α_c = 0.5001 ± 0.0014 (D56). Wide sweeps: logistic α_c 0.494–0.504 (N = 100 and 250),
k = 5.2–5.5 (fit-range effect, D57); line on α < 1 has slopes −0.985 … −1.027 (D55).

Observations for the discussion:
- p̂(α) = 1 − α over the whole range α < 1 (wide N = 250: |z| ≤ 2.2 at 19 α); α_c = 0.5
  is the early-extinction value (D21); the model is not compared with Alemi's
  static-lattice value (D69).
- k ≈ 4 on the fine grid = slope −1; k does not grow with N (D57), so no sharpening
  transition in the spanning probability.
- Contained ≈ α at every α (early-extinction figure); for α ≲ 0.45 almost all
  containment happens within the first 5 confrontations; for larger α more outbreaks
  die a little later, but still early (mean bites in contained runs ≤ 15 for α ≤ 0.95).
- Mean max cluster size (E/Z cells, wide N = 250) falls from ≈ 57 000 cells (α = 0.05) to
  ≈ 25 000 (α = 0.35), ≈ 750 (α = 0.45) and ≈ 220 (α = 0.5): a sharp change between
  α ≈ 0.35 and 0.45, while the spanning probability shows nothing there. Explained (D70,
  RESULTS Figure 8): a spanning run ends with a share 1 − α of agent cells (kills ≈
  α·bites; matches to three decimals), and that final pattern behaves like random site
  percolation, which has a giant cluster only for 1 − α > p_c = 0.5927, i.e.
  α < 0.407. The collapse sharpens with N (median share at α = 0.44: 0.24 / 0.11 / 0.03
  for N = 50 / 100 / 250). A geometric transition of the final pattern, separate from
  the spanning threshold. Caveat: R cells are not placed independently ("close to").
- Correlations (wide N = 250, all terminated runs): max cluster with α −0.74, outbreak
  size with α −0.60, spanning with α −0.60; time to termination with β −0.17 and with α
  ≈ 0; nothing else correlates with β (|r| < 0.01). Time decreases with β, but more
  slowly than 1/β, because µ and ν stay fixed (mean t_end at α = 0.5: 2 375, 461, 209,
  130 for β = 0.04, 0.25, 1, 4, i.e. 11×, 2.2×, 1×, 0.62× of β = 1 where 1/β would give
  25×, 4×, 1×, 0.25×) (corrected 6 Dec after checking against results/; it said "roughly as 1/β").
- Interpolation (A3's method) spreads 0.479–0.515 on the fine N = 250 grid, 3–4× the
  logistic SE (D45).

**Preliminary (test sweep, 21 Nov — not the final sweep):** N = 50, µ = 1, ν = 1,
β ∈ {1, 4}, α = 0.30…0.70 step 0.02, M = 400 (16 800 replications, 27 s on 8 threads).

| β (µ/β) | α_c logistic (95 % CI) | k | line: α_c, slope (z vs −1) | interpolation (crossings) |
|---|---|---|---|---|
| 1 (1.0) | 0.4965 ± 0.0051 (0.487–0.507) | 4.40 | 0.4966, −1.056 (−1.29) | 0.4744 (1) |
| 4 (0.25) | 0.5036 ± 0.0055 (0.493–0.514) | 4.11 | 0.5035, −0.990 (0.22) | 0.4760 (3) |

Both α_c are within ≈ 1 SE of 0.5 and the slopes are consistent with −1 (p = 1 − α,
D21); k ≈ 4 as predicted (D44). Interpolation lies 0.02–0.03 below and is unstable on
the fine grid (D45). Correlations over all terminated runs: max cluster size with α
−0.65, outbreak size with α −0.25, time to termination with β −0.19 (faster bites and
kills relative to movement and conversion). Final numbers come from the Phase 8 sweeps.

**Note for the report (tools):** A3 listed Interpolations.jl and Bootstrap.jl; the
implementation uses neither (interpolation between two points is one line; the
bootstrap must resample within each grid point, which is hand-written, spec §12 allows
either).

## 8. Known problems and future work

Open issues, limitations (finite N, cut-offs, confounded µ/β and ν/β), things not
implemented, and possible next steps.

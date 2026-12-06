# AI use log

Short entries, one per phase or session, for the Declaration of AI in the exam report.

```
## YYYY-MM-DD — Phase n
Claude Code: what it implemented, explained, or proposed.
Gard: what he decided, changed, or reviewed.
```

## 2026-11-17 — Phase 0 (environment check, design decisions)
Claude Code: checked the installed Agents.jl 7.1.0 source (EventQueueABM queue cannot
cancel/update events; auto-generation freezes rates; run! and abmvideo step in fixed dt
chunks); read Assignments 1–5 and Alemi et al. to find inconsistencies (wrong α_c in
A4, ambiguous seed index, plan ordering for the critical scenario); proposed options
with consequences for each open question in a structured question session; recorded
decisions in DECISIONS.md, REPORT_NOTES.md and MODEL_SPEC.md; drafted the diagram/OCL
updates.
Gard: decided D1–D16. Asked for explanations before deciding D1, D2, D3, D4, D6, D7,
D9 (added the Alemi paper and had it read first), D14 (run!), D15 and D16; chose option (b) for D16 against the recommendation
(c); extended D11 to all optional diagram updates; added the scenario-probability
reporting to D15; confirmed the 5 % threshold for the critical contained run. Decided
not to commit the source papers.

## 2026-11-19 — Phase 1 (skeleton, types, configuration)
Claude Code: wrote `src/types.jl` (CellState, Mode, Params with κ = α·β, Individual
agent with the D11 fields, InvariantViolation, ConfigError), `src/config.jl` (TOML
parsing with field-by-field validation, α-grid expansion, D2 seed formula), `src/cli.jl`
and `run.jl` (ArgParse, dispatch on mode), the two example configs and 162 tests;
checked that Project.toml/Manifest.toml were in sync before resolving (no package
versions changed) and added `julia = "1.13"` to [compat]; corrected "SZR" to "SEZR" in
the README.
Gard: reviewed the result; summary below under "Gard's summary of 19 Nov".

## 2026-11-19 — Phase 2 (lattice, events, checks)
Claude Code: ran a grilling round before coding (Q20–Q22) after checking Agents.jl's
GridSpaceSingle behaviour (4 neighbours with periodic wrap at the edges, id lookup, no
id reuse); pointed out that four Phase 1 choices had been made without asking (two of
them behavioural: D18, D19); wrote `src/model.jl` (Lattice properties, neighbour table,
rates, Λ, regimes, `new_model`, test-only `model_from_state`), `src/events.jl`
(`set_cell!` guard, bite!/kill!/move!/convert! with preconditions, D4 checks),
`src/observables.jl`, and tests for the four A5 fixtures, the Fig. 1 → Fig. 3 event
sequence, all cell transitions, preconditions and runtime checks (407 tests).
Gard: decided D17 (keep both the state matrix and GridSpaceSingle, checked by the OCL
Consistency invariant), D18 (capture_snapshots controls output files only), D19 (no
snapshots in sweeps); asked for explanations of mod1 and of what Phase 2 covers before
starting; asked to use the grill-me approach for decisions from now on.

## 2026-11-19 — Phase 3 (event engine, replication)
Claude Code: ran a grilling round before coding (Q23, cut-off rules) and listed the
technical calls; wrote `src/scheduler.jl` (fire! with lazy deletion of out-of-date
queue entries, Gibson–Bruck rescaling, A4 Table 3 affected-agents logic, parking of
blocked zombies, last-events ring buffer, check_rates) and `src/replication.jl`
(run_replication / run_model! event loop with terminal checks and cut-offs); found that
add_event! recomputes the stored time and pushed entries directly instead; wrote tests
for reproducibility, a debug fuzz, cut-offs and same-seed rate scaling, and ran a
3120-run fuzz and a first-event probability check by hand.
Gard: decided D20 (cut-off rules) and added that cut-off counts are useful for choosing
N and configs; approved the technical calls (lazy deletion, rescaling, ring buffer,
empty-queue check, test list); reviewed the Phase 2 event functions; asked about `!`
in function names and the splat operator.

## 2026-11-19 — Gard's summary of the day (Phases 1–3)
Phase 1 dealt with the configuration (TOML parsing, validation and its tests) and the
main shell for running the model with `run.jl`; it also defined the core types
(cell states, agent modes, `Params` with κ = α·β, the agent type) and the seed formula.
Phase 2 constructed the model: the state matrix and the lattice (neighbours, rates,
regimes) and the events for zombies and exposed agents, which create, move and remove
agents accordingly, with the transition guard and the runtime checks.
Phase 3 implemented the scheduling of events according to the Next-Reaction method
and the handling of each agent's clock time, plus the event loop that runs a
replication to its terminal state or cut-off.
Gard reviewed the event functions (Phase 2) and the scheduler (Phase 3, added comments
to the bite/kill/move branches of `fire_zombie!`) and had the branch logic and the
clock update (`reschedule!`) explained.

## 2026-11-20 — Phase 4 (explore mode, scenarios, demo)
Claude Code: restored SSH key permissions; before coding ran scratch scans with the
Phase 3 engine and found that p̂(α) ≈ 1 − α independent of N, µ/β and µ (early
extinction, Alemi Eq. 33), tested the hypothesis (N, α ≥ 1, β, µ = 0.05) and explained
it (incl. the 1/3 + 1/6 + 1/2 breakdown at α = 0.5 when asked); checked GIF export;
found that the D28 cluster criterion cannot be met (R cells fragment clusters) and that
µ only changes cost, not p̂ or duration (µ = 0.1…100); wrote clusters.jl, recording in
the event loop (snapshots at exact τ multiples, K-event sampling, final sample),
io.jl (run folders), plots.jl (GIF, stills, state counts, p̂(α) with 1 − α), explore.jl,
scripts/scan.jl, scripts/demo.jl, the generated scenario configs, tests, and report
notes §0 and §5.
Gard: decided D21 (keep the model; main purpose = A2's threshold estimate, other
questions secondary, to be tracked for the report), D22 (GIF + stills), D23 (colours:
E and Z same hue, different intensity — his own proposal), D24 (α 0.2 / 0.8), D25
(demo parameters; demo must show the theory in practice), D26 (1 − α line), D27
(scan.jl), D28 (three scenarios + α = 1 illustration; the report should state that the
ragged cluster does not appear at α_c, backed by experiment or theory), D29 (outbreak
size criterion), D30 (µ = 1, after asking whether the behaviour holds for all µ), D31
(centred pictures, after asking whether the split occurs for any seed position);
corrected the description of the project purpose (A2's threshold estimate is the main
purpose) and questioned the claim that surviving the first event implies spanning.
Later the same day: Gard asked for readable run folder names (D33, chose
<date>-<config>-seed<seed> to avoid "." in names) and grid lines between cells (D34,
agreed with the N ≤ 60 threshold), and set the scan to M = 400 (D32) for lower standard
errors. Claude Code implemented these, set the scan defaults to µ = 1 / M = 400,
re-generated the scenario seeds and re-ran the demo; the M = 400 scan showed the earlier
"excess over 1 − α" was mostly noise, and the report notes were corrected.

## 2026-11-20 — Phase 5 (statistical verification)
Claude Code: grilling round (Q36–Q39, then the pass rule Q37 explained with z-values
and the multiple-testing argument); wrote src/reference.jl (independent Gillespie
direct-method simulator), src/verification.jl (confrontation, latent period with A4's
method and a censoring-based estimator, rate scaling with different seeds, MSD with
unwrapped walks, engine-vs-reference comparisons, the D38 pass rule), scripts/verify.jl
and light fixed-seed tests; when the confrontation check at α = 0.3 came out
inconclusive (z = −2.03, re-run −2.19), investigated instead of explaining it away:
compared with the reference simulator, used Wald's identity to show the check is
unbiased, ran 240 000 more runs (no bias, z = +1.12 and +0.47) and checked the SE
calibration in blocks; reported everything in the evidence table.
Gard: decided D35 (reference simulator), D36 (1 − α is a result, not a check), D37
(static check after Phases 6–7), D38 (pass rule, after asking for an explanation).

## 2026-11-20 — Phase 6 (batch mode)
Claude Code: grilling round (Q41–Q43) with the technical calls listed; wrote
src/batch.jl (round-robin task list, atomic task counter on all threads, locked and
flushed CSV rows, crash-safe resume, clean Ctrl-C, abort with errors.log, summary per
grid point) and --resume in the CLI; ran the plan's acceptance tests by hand (1 vs 8
threads identical; SIGINT after 25 s and resume: 6000 distinct rows) and wrote tests
(including an injected failure for D6 and the task order).
Gard: decided D40 (explicit --resume from the copied config), D41 (round-robin order),
D42 (summary incl. outbreak size and early-extinction share); approved the technical
calls; decided D39 (keep "inconclusive" and report the investigation).

## 2026-11-20 — Gard's summary of the day (Phases 4–6)
Phase 4 got the exploratory mode working: running a simulation from a config with
snapshots and cluster measurements recorded during the run, and plotting the
executions as a GIF and as snapshots at three points (first, middle, last) plus the
state counts. It also added the α scan that chooses the scenario seeds, and before
coding the scans revealed the early-extinction finding (p̂ ≈ 1 − α, D21).
Phase 5 verified the model statistically: checks that the random choices follow the
intended probabilities (bite vs kill, latent period, rate scaling, zombie movement),
and a comparison with a plain Gillespie implementation to make sure the Next-Reaction
implementation works as expected.
Phase 6 implemented batch mode, which the analysis needs: many replications over a
grid of β and α, numbers only (no visualisation), as defined in the assignments, with
results written as they finish and the possibility to resume.

## 2026-11-21 — Phase 7 (analysis and figures)
Claude Code: proposed a plan for the day; ran a test sweep and compared logistic,
straight-line and interpolation estimates before the grilling round (Q44–Q47); wrote
src/analysis.jl (logistic fit with delta-method SE, straight-line fit vs 1 − α,
interpolation with a within-grid-point bootstrap, correlations, Criterion 5),
the five figures, scripts/analyse.jl and the automatic analysis after each sweep, and
tests incl. recovery of a known logistic curve. Found and corrected its own error in
the decision round: the interpolation crossing counts (3 and 7) came from a scratch
script that grouped rows in completion order, not sorted by α (correct: 1 and 3);
D45 and the report notes were corrected.
Gard: decided D43 (plan for the day), D44 (keep the logistic fit), D45 (straight-line
fit as cross-check plus A3's interpolation reported with its weakness), D46 (figures).

## 2026-11-21 — Phase 8 setup (N mini-experiment and production sweeps)
Claude Code: wrote scripts/mini_N.jl (wall time, events and memory per replication at
the most expensive setting µ/β = 25, α = 0.5, with a predictive stop ∝ N³) and the
feasibility plot (wall time per N with the largest N whose sweeps fit 24 h on 8 cores);
asked before the run, as CLAUDE.md requires, after the first launch was blocked; wrote
the five production sweep configs and scripts/run_production.sh and launched them
under nohup/setsid so they survive a disconnect. Pointed out that N ≈ 300–340 would
also fit the budget, with little margin.
Gard: decided D47–D54 (four β values, 10-minute stop for the mini-experiment, N = 250,
fine and wide grids and M, seeds, nohup launch, feasibility plot).

## 2026-11-21 — Gard's summary of the day (Phases 7–8)
We finished the analysis, and ran the mini-experiment on N to choose a suitable N for
our model. We then ran batch sweeps on selected N values (N = 50, 100 and 250) to show
that the critical threshold does not depend on N, with a wide and a fine sweep at
N = 100 and N = 250. The results apply directly to the report, and we have most of
what the report needs: the main purpose is achieved when the N = 250 sweeps complete,
since we then have the p̂(α) curve estimates for the selected β values.

## 2026-11-22 — Phase 8 completed (results review)
Claude Code: confirmed all five production sweeps finished (199 200 runs, 0 errors,
0 cut-offs); found that the wide-grid line check failed only because of the α ≥ 1 points
(p̂ = 0) and checked p̂ against 1 − α at every wide α; explained the logistic k (k = 4 ↔
slope −1; fit-range dependence) before Gard decided; restricted the line fit to α < 1
and re-analysed the five folders from their CSVs; wrote finite_size_table,
plot_finite_size and scripts/finite_size.jl (weighted trend in log10 N) with tests;
wrote docs/RESULTS.md (commands, seven main figures, purposes) and
docs/MEETING_2026-11-23.md; updated REPORT_NOTES §1, §6, §7. Noticed that the largest
cluster collapses between α ≈ 0.35 and 0.45, near Alemi's 0.437, and flagged it as an
open question instead of interpreting it.
Gard: decided D55 (line on α < 1), D56 (finite-size figure and trend), D57 (meaning of k),
D58 (headline from fine N = 250, results guide, meeting summary).

## 2026-11-23 — Meeting feedback: animation, presentation mode, experiment-language prep
Claude Code: ran a grilling round on the meeting feedback and the experiment-language
assignment (Q1–Q23); measured small-lattice behaviour (N = 5–9: p̂ ≈ 1 − α, 90–450 events
per spanning run) before Gard chose N; built the synchronised lattice + counts animation
(MP4 for PowerPoint and GIF, `frames_per_second` / `--fps`), presentation mode (one
frame per event, event named and outlined, `events.csv`), `--N`/`--presentation` in
scan.jl and demo.jl, the N = 5 and 7 presentation configs, `run.jl --dry-run` with
`entailed_replications`, and 141 new tests (2682 pass). Found from the existing sweeps
that a spanning run ends with a share 1 − α of agent cells and proposed site
percolation (α ≈ 1 − p_c ≈ 0.407) as the explanation of the cluster collapse; wrote
scripts/cluster_collapse.jl (Figure 8). Reworded the docs so that Alemi et al. are the
inspiration, not a benchmark; updated EXPERIMENT_LANGUAGE_NOTES (new mode, dry-run,
semantics, concepts), RESULTS, REPORT_NOTES, README.
Gard: decided D62 (class diagram as .drawio via claude.ai), D63–D67 (animation, speed,
presentation mode and scenarios, what the code must cover for the assignment), D68
(static check dropped: it would be a different model), D69 (Alemi = inspiration, no
comparison), D70 (accept the percolation explanation and the figure), D71 (finish
everything 23–24 Nov).

## 2026-12-06 — Report figures: lattice stills and early-extinction legend
Claude Code: added `lattice_figure(...; report = true)` and the `still_*_report` files
(explore and presentation), a grouped legend for `early_extinction`, the same export size
for `cluster_collapse`, and tests (2703 pass).
Regenerated the demo, the presentation set, the wide N = 250 analysis and the cluster
figure; seeds and final t are unchanged (1201: t = 55.87; 8401: t = 0.3608 at N = 50
and at N = 5). Found that D72 was already taken and that the planned :rb legend position
hid the "within 5 confrontations" triangles for α ≥ 0.7, and asked.
Gard: decided D73 (Alemi §IV + §V as the base model, replaces D69), D74 (report stills),
D75 (grouped legend below the axis; cluster_collapse at the same size).

## 2026-12-06 — Code comments, README, p̂(α) figure for the report
Claude Code: added a plain-language "Purpose" header to every .jl file and a one-line
comment to every function, struct and constant without a docstring; rewrote README.md
(setup and environment, how to run each mode and script, project structure). Resized
the p̂(α) figures for half text width; the legend inside the axis covered data at the new
size, so it moved below as a grouped legend. Removed title and tick labels from the
report stills. Regenerated the wide N = 250 analysis, the demo and the presentation set
(same seeds and t; α_c = 0.502 ± 0.005 for β = 1 unchanged). Noted that the p_hat files
come from `plot_analysis`, not `plot_span_probability`, and that D75 was taken (logged as D76).
Gard: asked for the comments and README; decided D76.

## 2026-12-06 — Report numbers checked against results/
Claude Code: checked every number in the report draft against results/; found that
"no contained run at α < 1 grew beyond 18 bites" (D28) and "time scales roughly as 1/β"
did not hold, and corrected both in DECISIONS, REPORT_NOTES, RESULTS and
EXPERIMENT_LANGUAGE_CLAUDE_AI with a dated note. The v1.0-report tag is to be moved to
this commit.
Gard: asked for the corrections and the tag move.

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

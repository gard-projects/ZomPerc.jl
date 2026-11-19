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
Gard: (to be filled in after review)

# Report notes

Running notes for the exam report (due 11 Dec) and presentation (4 Dec). Claude Code
updates this file at the end of every phase. Write short, factual entries with file
paths; Gard writes the report text himself from them.

The report follows the IKT467 template (max 10 pages). The exam asks for a
**post-implementation** viewpoint: what was built, what changed relative to the
assignments and why, pros and cons of choices, alternatives, and evidence. Below, each
section lists what it needs from the implementation.

## 1. Changes from the assignments

Every place where the implementation differs from Assignments 2–5 or from
`MODEL_SPEC.md`, including resolved decisions D1–D4. The report must give "an overview
of what changes you have made during the implementation phase".

| # | What changed | Assignment reference | Why | Decided by |
|---|---|---|---|---|
| | | | | |

Also note any difference between the code and the Assignment 5 class diagram or the
Assignment 4 state diagram (for example an extra agent attribute needed by the
scheduler), so the diagrams can be updated for the report's "Structure and Behaviour"
section.

## 2. Language / tool (report §2 "Language")

Julia + Agents.jl: which parts of Agents.jl are used, which were replaced by own code
and why.

### Experience with the tool
Pain points, surprises, things that worked well, API limitations found (Phase 0 findings
go here), performance observations, ideas for improvement.

## 3. Non-obvious code (report §4 "Implementation")

The exam asks to "explain the code that is not completely obvious". For each item: file
and function, what it does, why it is done this way, and a short code excerpt
(≤ 15 lines) suitable for a `lstlisting` block. Expected candidates: the event scheduler
(D1), the rate/affected-agents update, the state-transition guard, cluster search, seed
derivation, resumable batch writing, the logistic fit and delta-method SE.

## 4. Pros, cons and alternatives (report §4)

For each major choice: what was chosen, the alternative(s), and the trade-off as
observed in practice (with numbers where available).

## 5. Scenarios: expectations vs results (report §5, presentation demo)

One entry per Assignment 2 scenario (contained, spanning, critical): expectation from
Assignment 2 (trigger, processing, output), config file and seed, how the seed was
chosen, what the run showed, paths to GIF / state-count plot / table, and any deviation
from the expectation with an explanation.

## 6. Evidence of correctness (report §6 "Discussion")

Table of checks: fixture tests, invariant/fuzz tests, reproducibility, confrontation
outcome, latent period, rate scaling, MSD, estimator behaviour. Columns: check,
expected, observed, SE / tolerance, pass, where the output is.

## 7. Main results

α_c per β (logistic and interpolation, with uncertainty), α_c vs µ/β, finite-size
comparison, correlations. Paths to figures and CSVs.

## 8. Known problems and future work

Open issues, limitations (finite N, cut-offs, confounded µ/β and ν/β), things not
implemented, and possible next steps.

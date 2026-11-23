# ZomPerc model specification

Consolidated from IKT467 Assignments 2–5 (Gard Gundersen, 2026). Where assignments
disagree, the later one wins; the places where that matters are noted. Section and table
references such as "A4 §3.1" point to the original assignments.

Items marked **OPEN (Dn)** are decisions Gard has not yet made. Do not implement past
them; ask. Resolved decisions are logged in `docs/DECISIONS.md`.

---

## 1. Purpose

**Main purpose (A2 §1):** estimate the critical threshold α_c, with uncertainty, that
separates outbreaks that are contained from outbreaks that span the lattice: the α at
which an outbreak is equally likely to span or be contained (spanning probability 0.5).
α = κ/β is the inverse virulence. For each of several bite rates β (with µ and ν fixed),
sweep α, run M independent replications per grid point, and estimate α_c as the α at
which the spanning probability equals 0.5.

**Secondary questions (A3, A4; D21):** how α_c depends on the parameters (µ/β, and
ν/β which varies with it), on the lattice size N (finite-size check) and on the cut-offs;
cluster behaviour; per-replication statistics (time to termination, maximum cluster
size, event counts) and their correlation with α and β. (A3 §3.3 called the dependence
on µ/β the "central result"; D21 makes it a secondary question.)

**Expected answer (D21, 20 Nov):** with zombie movement through R cells (A2), an
outbreak that survives its first few events is never contained later, so
p_span(α) ≈ 1 − α for α < 1 (Alemi et al. Eq. 33, extinction probability α) and
α_c ≈ 0.5, independent of N and µ/β. The sweeps estimate α_c precisely and test this
prediction.

## 2. Space

- Square N×N lattice, periodic boundaries (a torus), N ≥ 3 (for N = 2 the up and down
  neighbours coincide).
- Neighbourhood 𝒩(x): the 4 von Neumann neighbours, with wrap-around via `mod1`.
- Single occupancy: every cell holds at most one individual (Invariant 2).

## 3. State representation (A4 §2, A5 Fig. 2)

Hybrid design: only active individuals are agents.

**State matrix** `M : {1..N}² → {S, R, O}`
- `S` susceptible individual
- `R` removed = vacant cell (a killed zombie leaves a vacant cell; zombies may move into
  it). The name "removed" is kept for consistency with SZR.
- `O` occupied by an agent (E or Z); the matrix deliberately does not record which.

**Agent** (one type, two modes)
- `mode ∈ {E, Z}`
- `position ∈ {1..N}²`
- For diagnostics: the time it was created (bite time), to record the latent period.

Each piece of information has one owner: the matrix owns S/R/O, the agent owns its mode.
A conversion changes only the agent's mode, never the matrix.

**Class diagram (A5 Fig. 2), as types**

```
Environment                       Lattice
  β  : Real  {β > 0}                N     : Integer {N ≥ 3}
  κ  : Real  {κ > 0}                seed  : Integer
  µ  : Real  {µ > 0}                state : CellState[N×N]
  ν  : Real  {ν > 0}                t     : Real {t ≥ 0}
  /α : Real  {= κ/β}                /S, /E, /Z, /R : Integer      (derived counts)
     1 ── parameterises ── 1        /Λ    : Real {Λ ≥ 0}          (derived total rate)
                                    /clusterSizes : Integer[0..*] (derived)
                                    agents : Agent[0..N²]
Agent                             «enumeration» CellState = {S, R, O}
  mode     : Mode                 «enumeration» Mode      = {E, Z}
  position : (Integer, Integer) ∈ {1..N}²
  bite(target), kill(target), move(), convert()
```

**OCL invariants and contracts (A5 Fig. 2) → runtime checks**

```
context Lattice inv Consistency:
  self.agents->isUnique(position) and
  ∀(i,j): (state[i][j] = O) ⇔ ∃ a ∈ agents: a.position = (i,j)

context Agent::bite(target), Agent::kill(target), Agent::move()
  pre: self.mode = Z

context Agent::convert()
  pre:  self.mode = E
  post: self.mode = Z and self.position = self.position@pre
```

## 4. Events (A4 §2, Tables 2, 3)

For a zombie at cell x, let N_S(x) and N_R(x) be its susceptible and vacant neighbours.

| Event | Owner | Rate | Precondition | State matrix | Agents |
|---|---|---|---|---|---|
| Bite | zombie at x | β per susceptible neighbour (total β·\|N_S(x)\|) | M(y) = S, y ∈ 𝒩(x) | M(y): S→O | new exposed agent at y |
| Kill | zombie at x | κ per susceptible neighbour (total κ·\|N_S(x)\|) | M(y) = S, y ∈ 𝒩(x) | M(x): O→R | zombie at x removed |
| Move | zombie at x | µ total, if N_R(x) ≠ ∅ | M(y) = R, y ∈ 𝒩(x) | M(x): O→R, M(y): R→O | position x→y |
| Conversion | exposed at x | ν | mode = E | unchanged | mode E→Z |

- Target y of a bite or kill: uniform among N_S(x). Target of a move: uniform among
  N_R(x) **at the moment the move occurs**.
- Exposed agents are stationary and inert: they cannot be bitten, cannot kill, cannot be
  moved into. Zombies treat an `O` cell as blocked.
- Movement rate does not scale with the number of vacant neighbours.
- For a single confrontation: P(bite) = β/(β+κ) = 1/(1+α), P(kill) = α/(1+α).

**Zombie behavioural regimes (A4 Table 1, state diagram Fig. 1)**

| Regime | \|N_S(x)\| | \|N_R(x)\| | Possible events |
|---|---|---|---|
| Engaged and mobile | > 0 | > 0 | bite, kill, move |
| Engaged | > 0 | 0 | bite, kill |
| Roaming | 0 | > 0 | move |
| Blocked | 0 | 0 | none |

**State machine of one agent (A4 Fig. 1)**, as a transition list:

- initial → `Exposed`: on `bite / M(y): S→O` (agent created).
- `Exposed` → `Zombie`: on `conversion (ν)`. Entering `Zombie` goes through a choice on
  (N_S, N_R) into one of the four regimes.
- Within `Zombie`: self-loops `move (µ)` in Roaming and Engaged-and-mobile;
  `bite [N_S ≠ ∅] (β|N_S|)` in Engaged and Engaged-and-mobile. Regime changes are
  `when(...)` change events triggered by any event that changes a neighbour cell.
- `Engaged` / `Engaged and mobile` → final: on `kill (κ|N_S|) / M(x): O→R` (agent removed).
- A change caused by another agent alters one neighbour cell, so it changes at most one
  of N_S, N_R. Only the zombie's own move can change both at once.

**Which zombies are affected by each event (A4 Table 3)**

| Event | Affected agents |
|---|---|
| Bite at y | all zombies neighbouring y (including the biter): one susceptible neighbour fewer; the new exposed agent at y: schedule its conversion |
| Kill at x | the killed zombie: cancel its pending events; all zombies neighbouring x: one vacant neighbour more |
| Move x→y | the mover: entirely new neighbourhood; zombies neighbouring x gain a vacant neighbour; zombies neighbouring y lose one |
| Conversion at y | only the new zombie: schedule its first bite/kill/move; neighbours unaffected since M(y) stays O |

Exposed agents never need rescheduling. Every event changes at most two cells, so the
work per event is O(1) in N.

## 5. Time and event scheduling (A4 §3.1, A5 §3)

- Continuous time t ≥ 0, `Float64`, no unit. Only rate ratios affect the span outcome;
  absolute rates scale the time to termination.
- Total rate:
  Λ(t) = Σ_{x ∈ zombies} [ (β+κ)·|N_S(x)| + µ·1{N_R(x) ≠ ∅} ] + ν·E(t).
- Waiting time to the next event ~ Exp(Λ). Which event: proportional to its rate. One
  event per event time (Invariant 3). Nothing changes between events. When Λ = 0 no
  event is possible (consistent with Z = 0 ∧ E = 0).
- Every replication must be an **exact** sample of this continuous-time Markov chain.
  Rates of a zombie change whenever a neighbour cell changes (Table 3 above), so pending
  events must be corrected for those changes.

**DECIDED (D1, see DECISIONS.md: option C with Gibson–Bruck rescaling) — event-scheduling mechanism.** Original options, kept for reference: Agents.jl's `EventQueueABM` (by default)
draws each agent's next event from its propensities at scheduling time and, as far as
we know, offers no way to cancel or update a queued event (events of removed agents are
skipped). Rates frozen at scheduling time would make the simulation inexact. Candidate
options to present to Gard after verifying the API in Phase 0:

- **A. Thinning inside `EventQueueABM`.** Each non-blocked zombie has exactly one
  pending event with a constant upper-bound rate Λ_max = 4(β+κ) + µ. When it fires,
  choose bite / kill / move / nothing with probabilities β|N_S|/Λ_max, κ|N_S|/Λ_max,
  µ·1{N_R≠∅}/Λ_max and the remainder. This is exact (uniformisation; exponential
  clocks are memoryless). A zombie that fires while Blocked gets no new event
  ("parked"); when a neighbour change unblocks a parked zombie, schedule a fresh event
  for it with `add_event!`. Exposed agents get a single conversion event at rate ν.
  Uses `autogenerate_after_action = false` with manual scheduling. Cost: wasted
  "null" firings, worst for engaged zombies with few susceptible neighbours. Keeps the
  Assignment 3 tool choice; Table 3 is then used to decide whom to *wake*, not whom to
  reschedule.
- **B. Own Next-Reaction scheduler.** An indexed priority queue (e.g. DataStructures.jl
  `MutableBinaryMinHeap` with `update!`) holding one clock per zombie (and per exposed
  agent); after each event recompute and update the clocks of exactly the agents in
  Table 3. Matches Assignment 4 literally and wastes no firings, but uses Agents.jl only
  for the agent container/space, or not at all, which departs from Assignment 3's choice
  of `EventQueueABM`.

Whatever is chosen, record the event counts that matter for the report (bites, kills,
moves, conversions, and null firings if any).

## 6. Initial and terminal states

**Initial (A5 Fig. 1, OCL `Initial`)**: at t = 0 exactly one agent, mode Z, at a cell
drawn uniformly from the N² cells using the replication's RNG; all other cells S; R = 0.

**Terminal**, checked after every event:
- **Spanning**: S = 0. The run stops immediately even if Λ > 0 (exposed agents may
  remain; they never convert).
- **Contained**: Z = 0 ∧ E = 0, i.e. no agents; then Λ = 0.
- The two are mutually exclusive (OCL `Exclusive`) and, apart from the cut-off, exhaustive.
- **Cut-off**: stop when t exceeds `cutoff_time` or the number of (real) events exceeds
  `cutoff_events`. Outcome `cutoff`; excluded from p̂(α), counted separately per grid
  point (A4 §3.2).

Invariant 1 (termination) holds almost surely; the cut-off is a safeguard.

## 7. Invariants and runtime checks (A2 §5, A4 §1, §3.2)

Level 1 — domains (checked when the config is read; refuse to run if violated):
β, κ, µ, ν > 0; N ≥ 3 integer; M ≥ 1; snapshot interval τ > 0; cut-offs > 0. µ = 0 is
**not** allowed (A4 supersedes A3's µ = 0 validation idea).

Level 2 — consistency, must hold at all times:
- M(x) = O ⇔ an agent is at x; agent positions unique (Invariant 2).
- S + E + Z = N² − R; R = number of kills.
- S never increases; R never decreases; t never decreases.

Level 3 — legality of every change:
- Each event's precondition (Table 2) holds when it fires.
- Every state-matrix change is one of S→O, O→R, R→O (Invariant 4, cell form).
- Every individual follows S → E → Z → removed, never backwards or skipping.

Any violation throws `InvariantViolation` and stops the run; it signals a bug, not a rare
outcome.

**DECIDED (D4, see DECISIONS.md) — cost of checks.** Original proposal: Level-3 checks are O(1) per event and should always be on.
The full Level-2 consistency sweep is O(N²) and infeasible after every event in large
sweeps. Proposed: the counters-based Level-2 checks (counts, monotonicity) after every
event; the full matrix–agent sweep in tests, at every snapshot, and at the end of each
replication, with a config switch to run it after every event in debug runs.

## 8. Clusters (A2 §1)

A cluster is a connected component (von Neumann, periodic) of cells holding agents
(Z or E), containing at least one Z, with size ≥ 2. R cells are not members. Runtime-only
property computed from a snapshot of the lattice. Output per replication: maximum cluster
size over the run.

**DECIDED (D3, see DECISIONS.md: every τ in explore, every K events + end in batch) — when clusters are measured.** Original options: A full component search is
O(N²) and too expensive after every event. Options: (a) compute at a fixed
simulated-time interval τ in both modes (max cluster size is then a lower bound on the
true maximum, sampled at resolution τ); (b) compute only at the end of the run; (c) other
proposal. The choice affects what "maximum cluster size" means in the report.

## 9. Verification (A2 §5, A4 §3.3, A5 §2.2)

### 9.1 Deterministic fixtures (unit tests, from the A5 object diagrams)

N = 3, β = 1.0, κ = 0.5, µ = 25.0, ν = 1.0 (α = 0.5); coordinates (row, col), 1-based.

1. **Initial** (A5 Fig. 1): zombie at (2,2), all other cells S. Then S = 8, E = 0, Z = 1,
   R = 0, Λ = (β+κ)·4 + 0 = **6.0**, clusterSizes = [].
2. **After one bite** of the cell above, (1,2), from the initial state: S = 7, E = 1,
   Z = 1, Λ = 1.5·3 + ν = **5.5**.
3. **Contained** (A5 Fig. 3): state `[S R S; S R S; S S S]`, no agents. S = 7, E = 0, Z = 0,
   R = 2, Λ = **0.0**, contained = true, spanning = false.
4. **Spanning** (A5 Fig. 4): state `[R O O; O O O; O O R]`, zombies at (1,2), (1,3),
   (2,1), (2,2), (2,3), (3,1), exposed at (3,2). S = 0, E = 1, Z = 6, R = 2.
   Five zombies can move ((2,2) is blocked), so Λ = 5·25 + 1·1 = **126.0**;
   clusterSizes = [7]; spanning = true, contained = false.

Also test each Table 2 transition and each illegal transition (expect `InvariantViolation`),
and the regime classification of Table 1.

### 9.2 Statistical checks (accept deviations within ≈ 2 standard errors)

1. **Confrontation outcome**: fraction of bites among bite+kill events ≈ 1/(1+α).
2. **Latent period**: time from creation to conversion of exposed agents is Exp(ν),
   mean 1/ν. Use only replications that ended contained (in spanning runs unconverted
   exposed agents would bias the mean downwards). Requires `record_diagnostics = true`.
3. **Rate scaling**: multiplying β, κ, µ, ν by c > 0 leaves p̂(α) unchanged and divides
   the mean time to termination by c.
4. **Mean squared displacement** (A5 §2.2): one zombie on an otherwise vacant lattice
   (all other cells R, a test-only initial state) performs a random walk with
   MSD(t) ≈ µ·t (D = µ/4 in 2D), for times short enough that the wrap-around does not
   interfere. Measure displacement on the unwrapped path.
5. **Reproducibility**: the same seed gives an identical event sequence (compare a hash
   of the event trace).
6. **Estimator behaviour** (Criterion 5): p̂(α) ∈ [0,1]; local non-monotonicity in p̂(α)
   and the width of the α_c interval shrink as M increases.

### 9.3 Reference value

Alemi et al. report α_c = 0.43734613(57) for the 2D static lattice (§IV, Fig. 7; A4
§3.3 quoted it wrongly as 0.437344654(21), see D10). Reference point
only, **not** a verification target: our model adds movement and an exposed state, uses a
finite lattice, and defines α_c via the span crossing (A4 §3.3). D69: Alemi et al. are
the inspiration for the model, not a benchmark; no comparison is made.

## 10. Usage modes and configuration (A2 §2, A3 §2.1, A4 §1)

Command line only, configured by a TOML file:

```
julia --project=. run.jl --config configs/explore.toml
julia --project=. --threads 8 run.jl --config configs/sweep.toml
```

The same replication code runs in both modes; only what is recorded differs.

**Exploratory config**
```toml
mode = "explore"
beta = 1.0
alpha = 0.5                  # κ = α·β is derived (D16)
mu = 25.0
nu = 1.0
N = 100
seed = 42
snapshot_interval = 0.5      # τ, simulated time between snapshots
cutoff_time = 1.0e6          # either or both cut-offs
cutoff_events = 100_000_000
capture_snapshots = true
record_diagnostics = false
```

**Batch config**
```toml
mode = "sweep"
betas = [0.25, 1.0, 4.0, 16.0]   # four values (A3 §3.3), informed by µ/β ≈ 25 in Alemi et al.
alphas = { start = 0.30, stop = 0.60, step = 0.01 }   # or an explicit list
mu = 25.0
nu = 1.0
N = 100
M = 500
base_seed = 12345
cutoff_time = 1.0e6
cutoff_events = 100_000_000
capture_snapshots = false
record_diagnostics = false
```
(Values above are placeholders; Gard sets the real ones.)

κ is derived as κ = α·β so all β share one α grid. The parsed config is validated field
by field (§7 Level 1) before any simulation starts.

**Seeds** (A3 §1.3): replication k at grid point j gets s_{j,k} = s0 + j·M + k.
**DECIDED (D2, see DECISIONS.md: joint (β, α) index, base seed per sweep)**: j must index the (β, α) pairs jointly (e.g. j = (b−1)·n_α + (a−1)),
otherwise every β reuses the same seeds and the β curves are not independent. Confirm
which is intended (common random numbers across β could also be a deliberate choice).

## 11. Outputs (A3 Table 1, A4 §1)

Per replication (always): parameters (β, κ, α, µ, ν, N), grid index j, replication k,
seed, outcome ∈ {span, contained, cutoff}, time to termination (simulated), number of
events (bites, kills, moves, conversions; null firings if D1 = A), maximum cluster size,
wall-clock seconds (needed for the N mini-experiment).

Exploratory, when `capture_snapshots = true`:
- lattice snapshots every τ → PNG sequence compiled into a GIF (S, E, Z, R in four
  distinct colours; E and Z come from the agents, S and R from the matrix);
- CSV of t, S, E, Z, R and cluster sizes at each snapshot, plus a state-count plot;
- span outcome and time to termination printed to the terminal.

When `record_diagnostics = true`: a separate CSV of latent periods (creation time,
conversion time) for every converted exposed agent.

Batch:
- CSV with one row per replication, **appended as soon as each replication finishes**;
- per (β, α): number terminated, k spanning, p̂ = k/n, SE = √(p̂(1−p̂)/n), number cut off,
  mean time to termination, mean max cluster size;
- per β: α_c from the logistic fit with SE and slope, α_c from interpolation with
  bootstrap CI;
- plots: p̂ vs α per β with SE bars and a dashed vertical line at α_c with its
  uncertainty; α_c with uncertainty vs µ/β.

## 12. Estimation and analysis (A2 §4.3, A3 §1.3, §3.3)

Two-stage α grid: a coarse **pilot** sweep (wide range, large steps, few replications;
stored under `results/setup/`) locates the approximate crossing; a **fine** sweep (narrow
interval, small steps, large M) is used for the estimate.

For each β:
1. **Primary — logistic fit** on all replication outcomes of the fine sweep (cut-offs
   excluded): p(α) = 1/(1 + e^{k(α − α_c)}). Fit with GLM.jl, Binomial family, logit
   link: logit p = b0 + b1·α, so k = −b1 and α_c = −b0/b1. SE of α_c by the delta
   method from the coefficient covariance. Report k as the sharpness of the transition.
2. **Cross-check — linear interpolation** of p̂(α) between the two grid points that
   bracket 0.5; CI by bootstrap resampling of replications within each grid point
   (Bootstrap.jl or a hand-written percentile bootstrap).
3. Agreement of 1 and 2 indicates the logistic shape does not distort the result.

Further analysis: correlations (StatsBase.jl) of max cluster size and time to termination
with α and β; α_c vs µ/β; finite-size check by comparing α_c for several N.

## 13. Data protection and storage (A3 §3.1–3.2)

- `results/explore/`, `results/batch/`, `results/setup/` (mini-experiments, pilot sweeps).
- One folder per run with a readable, unique name (D33): explore runs
  `<yyyymmdd>-<config name>-seed<seed>`, scans `<yyyymmdd>-scan-M<M>`, sweeps
  `<yyyymmdd>-<config name>`; `-2`, `-3`, … is appended if the name exists, so new runs
  never overwrite old ones.
- Before simulating, copy the TOML config into the run folder and record package versions
  (`Pkg.status` output, or a copy of `Manifest.toml`).
- Resume: an interrupted sweep can be restarted on the same run folder and skips
  (j, k) pairs already in the CSV.
- Threads: replications run in parallel, each with its own model and RNG; appends to the
  CSV are serialised with a lock. A single replication is never parallelised.

## 14. Scale (A3 §2.3)

- Fixed N per experiment; the largest feasible N is found by a mini-experiment over
  N = 25, 50, 100, 250, 500, 750, 1000, 1500, …, 5000, stopping when the time or memory
  budget is exceeded.
- Budget: a full sweep must finish within 24 h on Coder (8 cores, 16 GiB) = 192
  core-hours; divide by the number of runs to get the allowed mean time per replication.
- Events per run grow at least as N², so doubling N at least quadruples sweep cost.

## 15. Out of scope

Density-dependent / well-mixed interactions; multi-occupancy; the continuous descriptions
of A5 (mean-field ODEs, Brownian motion, incubation progress) — unless Gard later asks for
a mean-field reference curve; a GUI; any interaction with a run while it executes.

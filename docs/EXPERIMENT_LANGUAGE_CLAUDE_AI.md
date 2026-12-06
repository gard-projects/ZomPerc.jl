# Instructions for claude.ai: "Reflect on Experiment Language"

Paste-ready instructions for revising Gard's draft (v1, 24 Nov 2026) and, in Part B,
for drawing the class diagram. Every number below has been checked against the
repository (configs, run folders, `docs/RESULTS.md`, `docs/REPORT_NOTES.md`,
`docs/DECISIONS.md`). Length is not a constraint: more than 5 pages is allowed, so add
detail where it helps, but do not pad.

---

## Part A: revise section 1 of the draft

**General instructions for claude.ai**
- Keep the author's style: plain, short sentences in British English, prose rather than
  bullet lists (except the numbered combining steps that already exist).
- Change only what is listed below. Do not add numbers that are not given here.
- Do not compare the model with Alemi et al.'s threshold 0.437. The paper inspired the
  model, but the core logic differs (zombies move through removed cells; spanning means
  S = 0), so it is not a benchmark (decision D69).

### Corrections (the draft says something slightly wrong or ambiguous)

**A1. §1.1, mini-experiment over N.** Replace
"A mini-experiment over N measures the cost per replication and fixes N = 250 as the
largest practical size within the compute budget."
with
"A mini-experiment over N measures the cost per replication at N = 25, 50, 100 and 250
and fixes N = 250 as the largest tested size whose sweeps fit the compute budget of 192
core-hours."
(Facts: mean 0.009 / 0.088 / 0.46 / 14.3 s per replication at N = 25 / 50 / 100 / 250, at
the most expensive setting µ/β = 25, α = 0.5, 50 runs each; N = 500 was predicted at
about 220 s per spanning run and not run.)

**A2. §1.2, presentation mode.** Replace "All scenarios also exist on a small 5×5
lattice in presentation mode" with "All three scenarios also exist on a small 5×5
lattice in presentation mode". The α = 1 run has no presentation version.

**A3. §1.3, sample 2, seed formula.** After "Replication k at grid point j gets the seed
s = s0 + jM + k", add "where j = 0, …, 43 numbers the grid points in the order of the
configuration and k = 1, …, M". Without the ranges the formula is not reproducible.

### Additions to §1.1 (experiments that were run but are missing)

**A4. Mechanism experiment.** After the sentence about the wide sweeps ("…and test the
prediction p̂(α) ≈ 1 − α."), add two sentences, for example:
"The same sweeps record how many confrontations each contained run survived. The share
of runs contained within the first five confrontations is compared with α, the
extinction probability of a branching process, to test that containment happens only
early and therefore that αc = 0.5."
(Facts: the contained share lies on the line α for every β; for α ≲ 0.45 almost every
contained run ended within 5 confrontations; on average at most 15 bites before
extinction for α ≤ 0.95.)

**A5. Why four values of β.** In "Fine sweeps estimate αc for four values of β", say
what the variation tests, for example: "for four values of β, which gives the rate
ratios µ/β = 25, 4, 1 and 0.25 and tests whether αc depends on the rate ratios". (µ = ν
= 1 are fixed, so varying β is the same as varying µ/β; only rate ratios matter.)

**A6. Per-replication outcomes.** Replace "An analysis of the largest cluster reuses the
sweep data and needs no new runs." with, for example:
"Every replication also records its outbreak size, its largest cluster and its time to
termination, so the sweeps show how these depend on α and β without new runs. One
analysis of the largest cluster compares it across N = 50, 100 and 250."
(Facts for the report, not needed here: outbreak size falls linearly with α; duration
decreases with β, but more slowly than 1/β (corrected 6 Dec after checking against results/; it said "roughly as 1/β"); the largest cluster collapses near α ≈ 0.407 = 1 − p_c, which
is site percolation of the final pattern of agent cells, D70.)

### Additions to §1.3 (more detail, as length allows)

**A7. Sample 1, reproducibility.** After the parameters, add that the snapshot interval
is τ = 0.5 and that the run stops at a cut-off of 10⁸ events at the latest (not reached).
Optionally add that the same pair also exists at N = 5 in presentation mode, where the
contained run ends after a single event: the first zombie is killed at once.

**A8. Sample 2, fixed settings.** Add "N = 250" and "a cut-off of 10⁹ events" to the
list of fixed settings ("The rates µ = ν = 1 and the base seed s0 = 103 000 000 are
fixed."). After step 2, it is fair to add that no run reached the cut-off (0 of 44 000).

**A9. Sample 2, combining across sweeps.** Move the cross-N fit from the results
paragraph into the numbered steps as step 5, for example:
"5. Across the group of three fine sweeps at N = 50, 100 and 250, a weighted fit
αc = a + b·log10 N tests whether αc depends on the lattice size."
Keep the result (slope 0.0006 ± 0.0048 per decade of N) in the paragraph after the list.
This shows that results combine at two levels: within one sweep and across sweeps.

**A10. Sample 3, the inconclusive case (optional).** If space allows, add one sentence:
a check that is still between 2 and 3 after the re-run keeps the label "inconclusive"
instead of being relabelled after the result is seen. It did not occur in this
comparison (all 12 |z| ≤ 0.81).

### Already correct (do not change)
3 120 fuzz runs at N = 3–15; the four statistical checks; the reference simulator (4 000
runs per simulator, N = 8, the three settings, all 12 |z| ≤ 0.81); the pass rule; the
fine grid (β ∈ {0.04, 0.25, 1, 4}, α = 0.40, 0.42, …, 0.60, M = 1000, 44 grid points,
44 000 runs); the wide grid (α = 0.05 to 1.2); s0 = 103 000 000; αc between 0.500 and
0.504 with SE ≈ 0.005; the trend 0.0006 ± 0.0048; the critical pair (seeds 8402 and 8401,
α = 0.48, p̂ = 0.54 ± 0.02 from 400 runs); fixtures for the initial, contained and
spanning states; cluster sizes sampled every K events in sweeps.

---

## Part B: class diagram (section 2.1)

**Instructions for claude.ai.** Draw one UML class diagram as `.drawio` from the
specification below. Implemented classes have a solid border. Proposed classes (not
implemented; they exist today as scripts) have a **dashed border** and the stereotype
«proposed». Classes from the Assignment 5 model diagram are drawn as one grey package
«from A5» and are not repeated in detail. Attributes are written `name : Type {constraint}`;
a leading `/` marks a derived attribute. Use the names exactly as given; do not add
classes, attributes or associations that are not listed.

### B1. Implemented classes

| Class | Attributes | Notes |
|---|---|---|
| `Experiment` {abstract} | `name : String` (the config file name); `category : Category` | Every experiment writes exactly one `RunFolder`. |
| `SingleRun` | `seed : Integer`; `framesPerSecond : Integer {≥ 1}` | Subclass of `Experiment`. Mode `explore` or `presentation`. |
| `Sweep` | `M : Integer {≥ 1}`; `baseSeed : Integer`; `/nReplications : Integer {= nβ·nα·M}` | Subclass of `Experiment`. Mode `sweep`. |
| `SnapshotPolicy` {abstract} | — | How often a single run records the lattice. |
| `EveryInterval` | `τ : Real {τ > 0}` | Subclass of `SnapshotPolicy`. Explore mode: snapshots at t = 0, τ, 2τ, … and at t_end. |
| `EveryEvent` | — | Subclass of `SnapshotPolicy`. Presentation mode: snapshot at t = 0 and after every event. |
| `RunOptions` | `cutoffTime : Real {> 0} [0..1]`; `cutoffEvents : Integer {≥ 1} [0..1]`; `clusterInterval : Integer {≥ 1}`; `recordDiagnostics : Boolean`; `debugChecks : Boolean` | Settings that are not model parameters (A4 Table 4: "Cut-off, snapshot interval"). |
| `Grid` | `betas : Real[1..*] {> 0, strictly increasing}`; `alphas : Real[1..*] {> 0, strictly increasing}`; `/nPoints : Integer {= nβ·nα}` | `alphas` may be written as a range {start, stop, step}. |
| `GridPoint` | `j : Integer {0 ≤ j < nβ·nα}`; `b : Integer`; `a : Integer` | j = (b − 1)·nα + (a − 1). |
| `ParameterPoint` | `β : Real {> 0}`; `α : Real {> 0}`; `µ : Real {> 0}`; `ν : Real {> 0}`; `N : Integer {≥ 3}`; `/κ : Real {= α·β}` | κ is derived here; A5's Environment derives α from κ instead (D16). |
| `Replication` | `k : Integer {≥ 1}`; `seed : Integer` | One exact sample path of the model. |
| `ReplicationResult` | `outcome : Outcome`; `tEnd : Real`; `S, E, Z, R : Integer`; `nBites, nKills, nMoves, nConversions : Integer`; `maxCluster : Integer` | One row of `replications.csv` (or `summary.toml`). |
| `Snapshot` | `t : Real {≥ 0}`; `S, E, Z, R : Integer`; `frame : CellCode[N×N]` | Single runs only. |
| `GridPointSummary` | `nTerminated : Integer`; `nSpan : Integer`; `nCutoff : Integer`; `/pHat : Real {= nSpan / nTerminated}`; `/se : Real` | One row of `summary.csv`. |
| `Estimate` | `β : Real`; `αc : Real`; `se : Real`; `ciLow, ciHigh : Real`; `k : Real` | Logistic fit per β, computed automatically after every sweep. |
| `RunFolder` | `path : String` (`<date>-<name>[-N<N>]-seed<seed>` or `<date>-<name>`) | Holds the copied config, `Manifest.toml`, `versions.txt` and all outputs. |
| «enumeration» `Outcome` | `span`, `contained`, `cutoff` | |
| «enumeration» `Category` | `explore`, `presentation`, `batch`, `setup` | Selects the folder under `results/`. |

### B2. Implemented associations (with multiplicities)

| From | Association | To | Multiplicity (from → to) |
|---|---|---|---|
| `Experiment` | writes | `RunFolder` | 1 → 1 |
| `Experiment` | has | `RunOptions` | 1 → 1 |
| `SingleRun` | uses | `SnapshotPolicy` | 1 → 1 |
| `SingleRun` | entails | `Replication` | 1 → 1 |
| `Sweep` | varies over | `Grid` | 1 → 1 |
| `Sweep` | fixes | `µ, ν, N` (show as attributes `µ : Real`, `ν : Real`, `N : Integer` on `Sweep`) | — |
| `Grid` | has (composition) | `GridPoint` | 1 → nβ·nα (write `1..*`) |
| `GridPoint` | entails (composition) | `Replication` | 1 → M (write `1..*`) |
| `GridPoint` | summarised by | `GridPointSummary` | 1 → 1 |
| `Sweep` | produces | `Estimate` | 1 → 1..* (one per β) |
| `Replication` | at | `ParameterPoint` | * → 1 |
| `Replication` | yields | `ReplicationResult` | 1 → 1 |
| `Replication` | records | `Snapshot` | 1 → 0..* |
| `ParameterPoint` | «instantiates» (dependency, dashed arrow) | package «from A5» (`Environment`, `Lattice`, `Agent`) | — |

### B3. Proposed classes (dashed border, «proposed»)

| Class | Attributes | Associations |
|---|---|---|
| `Scan` «proposed» | `alphas : Real[1..*]`; `M : Integer`; `β, µ, ν : Real`; `N : Integer` | Subclass of `Experiment`; 1 → 1..* `SeedRule` |
| `SeedRule` «proposed» | `scenario : String`; `α : Real`; `predicate : OutcomePredicate` | selects 1 `Replication` (the first matching seed in scan order) |
| `StatisticalCheck` «proposed» | `kind : CheckKind` ({confrontation, latent, rateScaling, msd}); `n : Integer`; `baseSeed : Integer` | Subclass of `Experiment`; 1 → 1 `ParameterPoint`; 1 → 1 `PassRule`; produces 1..* `CheckResult` |
| `ReferenceComparison` «proposed» | `n : Integer`; `baseSeed : Integer`; `quantities : Quantity[1..*]` ({pSpan, tEnd, bites, kills}) | Subclass of `Experiment`; 1 → 1..* `ParameterPoint`; 1 → 1 `PassRule`; produces 1..* `CheckResult` |
| `SizeExperiment` «proposed» | `Ns : Integer[1..*]`; `M : Integer`; `budgetCoreHours : Real` | Subclass of `Experiment`; 1 → 1 `ParameterPoint` (N left open) |
| `PassRule` «proposed» | `passBelow : Real = 2`; `failAt : Real = 3`; `rerunFactor : Integer = 4` | |
| `CheckResult` «proposed» | `expected, observed, se, z : Real`; `verdict : Verdict` ({pass, inconclusive, fail}) | |
| `AnalysisStep` «proposed» {abstract} | — | consumes 1..* `RunFolder` of finished sweeps |
| `FiniteSizeTrend` «proposed» | `slopePerDecade, se : Real` | Subclass of `AnalysisStep`; uses the `Estimate`s of sweeps that differ only in N |
| `ClusterAnalysis` «proposed» | `pC : Real = 0.5927` | Subclass of `AnalysisStep` |

### B4. OCL notes (attach each to the class named in its context)

```
context Sweep inv DistinctSeeds:
  self.grid.gridPoint.replication->forAll(r |
    r.seed = self.baseSeed + r.gridPoint.j * self.M + r.k)
  and self.grid.gridPoint.replication->isUnique(seed)

context RunOptions inv AtLeastOneCutoff:
  self.cutoffTime->notEmpty() or self.cutoffEvents->notEmpty()

context Sweep inv NoSnapshots:
  self.grid.gridPoint.replication.snapshot->isEmpty()

context GridPointSummary inv CutoffsExcluded:
  self.nTerminated = self.gridPoint.replication
                       ->select(r | r.result.outcome <> Outcome::cutoff)->size()
  and self.pHat = self.nSpan / self.nTerminated

context ParameterPoint inv DerivedKill:
  self.κ = self.α * self.β
```

---

## Part C: syntax (section 2.2)

**Instructions for claude.ai.** Present the grammar in two parts. C1 is the main
(abstract) grammar; it mirrors the class diagram, one rule per concept, and fixes an
order so that each element appears exactly once. C2 shows how the same sentences are
written in the implemented concrete syntax, a subset of TOML, where keys may appear in
any order (the "each required key exactly once" rule therefore moves to well-formedness,
Part D). C3 is the proposed extension, in a separate block marked as not implemented.
Use the grammar text below as is (it is checked against `src/config.jl`); explain it in
prose, do not rewrite it. EBNF conventions: `,` sequence, `|` choice, `[ ]` optional,
`{ }` zero or more repetitions, `" "` terminal, `(* *)` comment.

### C1. Abstract syntax (implemented)

```ebnf
experiment      = single_run | sweep ;

single_run      = explore_run | presentation_run ;
explore_run     = "explore" , parameter_point , seed , every_interval ,
                  run_options , [ playback ] , [ category ] ;
presentation_run= "presentation" , parameter_point , seed , every_event ,
                  run_options , [ playback ] ;
every_interval  = "snapshot_interval" , positive_real , "capture_snapshots" , boolean ;
every_event     = ;                          (* implied by the mode: no keys *)
playback        = "frames_per_second" , positive_integer ;

sweep           = "sweep" , grid , fixed_rates , lattice_size , "M" , positive_integer ,
                  "base_seed" , integer , run_options , [ cluster_interval ] ,
                  [ "capture_snapshots" , "false" ] , [ category ] ;
grid            = "betas" , value_list , "alphas" , ( value_list | range ) ;
value_list      = positive_real , { positive_real } ;
range           = "start" , positive_real , "stop" , positive_real , "step" , positive_real ;
fixed_rates     = "mu" , positive_real , "nu" , positive_real ;
cluster_interval= "cluster_interval" , positive_integer ;

parameter_point = "beta" , positive_real , "alpha" , positive_real ,
                  "mu" , positive_real , "nu" , positive_real , lattice_size ;
lattice_size    = "N" , integer ;                        (* N ≥ 3: see Part D *)
seed            = "seed" , integer ;
run_options     = cutoffs , [ "record_diagnostics" , boolean ] , [ "debug_checks" , boolean ] ;
cutoffs         = "cutoff_time" , positive_real , [ "cutoff_events" , positive_integer ]
                | "cutoff_events" , positive_integer ;
category        = "category" , "setup" ;
```

### C2. Concrete syntax (implemented; a subset of TOML)

```ebnf
config_file     = { line } ;
line            = ws , [ assignment ] , ws , [ comment ] , newline ;
assignment      = key , ws , "=" , ws , value ;
comment         = "#" , { any_char_except_newline } ;

key             = "mode" | "beta" | "alpha" | "mu" | "nu" | "N" | "seed"
                | "snapshot_interval" | "capture_snapshots" | "frames_per_second"
                | "betas" | "alphas" | "M" | "base_seed" | "cluster_interval"
                | "cutoff_time" | "cutoff_events" | "record_diagnostics"
                | "debug_checks" | "category" ;

value           = string | number | boolean | number_list | range_table ;
string          = '"' , { char } , '"' ;          (* "explore" | "presentation" | "sweep" | "setup" *)
boolean         = "true" | "false" ;
number_list     = "[" , ws , number , { ws , "," , ws , number } , ws , [ "," ] , ws , "]" ;
range_table     = "{" , ws , range_entry , ws , "," , ws , range_entry , ws , "," , ws ,
                  range_entry , ws , "}" ;
range_entry     = ( "start" | "stop" | "step" ) , ws , "=" , ws , number ;

number          = integer | float ;
integer         = [ "+" | "-" ] , digit , { [ "_" ] , digit } ;
float           = integer , ( fraction , [ exponent ] | exponent ) ;
fraction        = "." , digit , { [ "_" ] , digit } ;
exponent        = ( "e" | "E" ) , [ "+" | "-" ] , digit , { digit } ;
digit           = "0" | "1" | "2" | "3" | "4" | "5" | "6" | "7" | "8" | "9" ;
ws              = { " " | "\t" } ;
```

The mapping from C2 to C1 is by key: `mode` selects the alternative of `experiment`,
every other key fills the element of the same name. Positive reals and integers in C1
are `number`s in C2 whose value satisfies the condition (checked in Part D). Example
sentence (`configs/sweeps/fine_N250.toml`, comments shortened):

```toml
mode = "sweep"
betas = [0.04, 0.25, 1.0, 4.0]          # µ/β = 25, 4, 1, 0.25
alphas = { start = 0.40, stop = 0.60, step = 0.02 }
mu = 1.0
nu = 1.0
N = 250
M = 1000
base_seed = 103000000
cutoff_events = 1_000_000_000
```

### C3. Proposed extension (not implemented; written today as scripts)

```ebnf
(* proposed, not implemented *)
experiment      = single_run | sweep | scan | check | compare | size | analysis ;

scan            = "scan" , "alphas" , value_list , fixed_point_without_alpha ,
                  "M" , positive_integer , seed_rule , { seed_rule } ;
seed_rule       = "scenario" , name , "alpha" , positive_real , "rule" , predicate ;
predicate       = "spans" | "contained" | "contained_with_conversion"
                | "contained_with_bites_at_least" , positive_integer ;

check           = "check" , check_kind , parameter_point , "n" , positive_integer ,
                  "base_seed" , integer , [ pass_rule ] ;
check_kind      = "confrontation" | "latent" | "rate_scaling" | "msd" ;

compare         = "compare" , setting , { setting } , "n" , positive_integer ,
                  "base_seed" , integer , quantity , { quantity } , [ pass_rule ] ;
setting         = parameter_point ;
quantity        = "p_span" | "t_end" | "bites" | "kills" ;
pass_rule       = "pass_below" , positive_real , "fail_at" , positive_real ,
                  "rerun_factor" , positive_integer ;

size            = "size" , "Ns" , integer_list , fixed_point_without_N ,
                  "M" , positive_integer , "budget_core_hours" , positive_real ;

analysis        = "analysis" , analysis_kind , "folders" , folder , { folder } ;
analysis_kind   = "estimate" | "finite_size" | "cluster_collapse" ;
```

In TOML a scan's rules would be an array of tables, for example
`[[rule]]` / `scenario = "critical_span"` / `alpha = 0.48` / `rule = "spans"`.

---

## Part D: meaning (section 2.3)

**Instructions for claude.ai.** Write the meaning as one definition block per mode, each
with the same four parts: (1) well-formedness, (2) entailment, (3) execution,
(4) aggregation. Then give the worked examples. Use the formulas below as given. Explain
before the blocks that A4 Table 4 backs the definitions twice: its "fixed" rows with
their acceptable values are well-formedness group 1 ("These domains are checked when
the configuration is read, and the model refuses to run if any value lies outside its
domain", A4 §3.2), and its "During a run" column separates what a config fixes
(entailment) from what a run produces (execution: mode, position, M(y), t, counts, Λ).

### D0. Notation

- θ = (β, α, µ, ν, N) is a parameter point, with derived kill rate κ(θ) = α·β.
- o = (cutoffs, snapshot policy, cluster interval, flags) are the run options.
- A replication is a triple (θ, s, o) with seed s ∈ ℤ.
- ⟦c⟧ is the set of replications a configuration c entails. If c is not well-formed,
  ⟦c⟧ = ∅ and the program stops with a `ConfigError` naming the field, before anything
  runs.

### D1. Well-formedness (all modes)

**Group 1, from the model (A4 Table 4):** β, α, µ, ν ∈ (0, ∞) and finite; N ∈ ℤ, N ≥ 3;
seed (or base seed) any integer; cutoff_time ∈ (0, ∞); snapshot interval τ ∈ (0, ∞).
Three refinements of Table 4 to state explicitly:
- α is given and κ = α·β derived (D16); a `kappa` key is rejected. The domain of κ is
  unchanged, since α, β > 0 ⇒ κ > 0.
- There are two cut-offs, cutoff_time ∈ (0, ∞) and cutoff_events ∈ ℤ, ≥ 1, and at least
  one of them must be given.
- Booleans are not numbers: `beta = true` is rejected.

**Group 2, from the language (new):**
- every required key of the mode appears exactly once; no unknown keys;
- explore requires `snapshot_interval`, `capture_snapshots`; presentation has neither;
- betas and alphas are non-empty and strictly increasing;
- a range {start, stop, step} has step > 0, stop ≥ start and (stop − start)/step a whole
  number; it expands to [start + i·step | i = 0, …, (stop − start)/step], rounded to 12
  decimals;
- M ≥ 1; cluster_interval ≥ 1 (default N²); frames_per_second ≥ 1 (default 15 explore,
  8 presentation);
- in a sweep `capture_snapshots` is absent or false;
- the largest seed fits in a 64-bit integer: base_seed + nβ·nα·M ≤ 2⁶³ − 1;
- every grid point gives a valid θ (group 1).

### D2. Block: explore

1. **Well-formed** if D1 holds.
2. **Entailment:** ⟦c⟧ = { (θ, s, o) } with θ = (β, α, µ, ν, N) and s = seed: exactly one
   replication.
3. **Execution:** the replication is one exact sample path of the model (spec §5, D1),
   started from one zombie at a cell drawn from `Xoshiro(s)`. Because every random draw
   comes from that generator, the path, and so the outcome ω(θ, s) ∈ {span, contained,
   cutoff}, is a function of (θ, s). span ⇔ S = 0; contained ⇔ Z = 0 ∧ E = 0; cutoff ⇔
   the next event lies after cutoff_time or the number of real events reaches
   cutoff_events first (a terminal state at the limit wins, D20). Snapshots are taken at
   T = { kτ | k ∈ ℕ, kτ ≤ t_end } ∪ { t_end }.
4. **Aggregation:** none; the run is shown on its own (animation, stills, state counts).

### D3. Block: presentation

As explore, except: snapshots at T = { 0 } ∪ { t_i | i = 1, …, n_events }, where t_i is
the time of the i-th real event (frame i is the state just after event i). The
playback speed `frames_per_second` changes only how frames are shown, never ⟦c⟧ or the
run: the same seed gives the same run at any speed.

### D4. Block: sweep

1. **Well-formed** if D1 holds.
2. **Entailment:** with nβ = |betas|, nα = |alphas| and j(b, a) = (b − 1)·nα + (a − 1),

   ⟦c⟧ = { (θ_{b,a}, s0 + j(b, a)·M + k, o) | 1 ≤ b ≤ nβ, 1 ≤ a ≤ nα, 1 ≤ k ≤ M },
   θ_{b,a} = (betas_b, alphas_a, µ, ν, N),

   so |⟦c⟧| = nβ·nα·M. The seeds are pairwise distinct, since (j, k) ↦ j·M + k is a
   bijection from {0, …, nβnα − 1} × {1, …, M} onto {1, …, nβnα·M} (D2). No snapshots
   are taken; the largest cluster is sampled every K = cluster_interval real events
   and at the end.
3. **Execution:** as explore, for every element of ⟦c⟧. The results do not depend on
   the order of execution or the number of threads, because each replication depends
   only on its own (θ, s) (tested: 1 and 8 threads give identical rows).
4. **Aggregation:**
   - per grid point: n_term = #{k | ω ≠ cutoff}, p̂(β, α) = #{k | ω = span} / n_term,
     SE = √(p̂(1 − p̂)/n_term); cut-off runs are counted and excluded (D20);
   - per β: logistic regression logit P(span) = b0 + b1·α on all terminated
     replications at that β; α_c = −b0/b1; SE from the delta method with gradient
     (−1/b1, b0/b1²); 95 % CI = α_c ± 1.96·SE; sharpness k = −b1;
   - cross-checks: straight-line fit p = c0 + c1·α on α < 1 (compared with 1 − α), and
     first-crossing interpolation with a percentile bootstrap (A3's method).

### D5. Blocks for the proposed modes (entailment formal, aggregation in words)

- **scan:** ⟦c⟧ = { (θ(α_a), j_a·M + k, o) | a = 1, …, nα, k = 1, …, M } with
  j_a = a − 1 (base seed 0). Each seed rule (name, α, P) then *selects* one seed:
  σ(name) = the smallest seed in scan order with P(ω(θ(α), s)) true. This is exactly how
  the scenario seeds were found (see D6). Aggregation: p̂ per α, the 0.5 crossing by
  linear interpolation, and the share of runs matching each rule.
- **check / compare:** ⟦c⟧ = { (θ, s0 + k, o) | k = 1, …, n } for the engine and, for
  compare, a second set { (θ, s0 + n + k) | k = 1, …, n } run by the reference
  simulator. Aggregation: z = (engine − reference)/√(SE_e² + SE_r²) per quantity, judged
  by the pass rule (|z| < 2 pass, |z| ≥ 3 fail, otherwise one re-run with 4× the
  samples; still in between ⇒ "inconclusive").
- **size:** ⟦c⟧ = { (θ(N), s0 + i·M + k, o) | N_i ∈ Ns, k = 1, …, M }. Aggregation:
  mean wall time per replication, extrapolated to the cost of the planned sweeps; the
  chosen N is the largest that fits the budget.
- **analysis:** entails no replications; it maps finished run folders to new estimates
  (finite-size trend: weighted fit α_c = a + b·log10 N with weights 1/SE²; cluster
  analysis: largest-cluster share against 1 − p_c).

### D6. Worked examples ("which concrete experiments does it entail")

All checked with `julia --project=. run.jl --config <file> --dry-run`, which prints ⟦c⟧
without running it; a test checks that its seeds equal those the sweep uses.

1. `configs/sweeps/fine_N250.toml`: nβ = 4, nα = 11 (0.40, 0.42, …, 0.60), M = 1000,
   so |⟦c⟧| = 44 000. First element (j, b, a, k) = (0, 1, 1, 1): β = 0.04, α = 0.4,
   κ = 0.016, seed 103 000 001. Last element (43, 4, 11, 1000): β = 4, α = 0.6, κ = 2.4,
   seed 103 044 000. All seeds distinct.
2. `configs/scenarios/critical_span.toml`: ⟦c⟧ = { (θ = (1, 0.48, 1, 1, 50), s = 8402,
   τ = 0.5, cutoff_events = 10⁸) }: one replication; outcome span at t = 90.7.
3. `configs/presentation/N5/critical_span.toml`: ⟦c⟧ = { (θ = (1, 0.48, 1, 1, 5),
   s = 8402, every event, cutoff_events = 10⁸) }: one replication, 124 events, so 125
   frames; outcome span at t = 8.6.
4. The scan (proposed mode, run as `scripts/scan.jl`): α grid 0.05, 0.10, …, 0.95, 1.0,
   1.2 (nα = 21), M = 400, plus 400 runs at α = 0.48 with j = 21. The seed rules give
   seed = j·400 + k: spanning (α = 0.2, j = 3, k = 1) → 1201; contained (α = 0.8,
   j = 15, k = 3) → 6003; critical span (α = 0.48, j = 21, k = 2) → 8402; critical
   contained (j = 21, k = 1) → 8401. These are the seeds in the scenario configs.

---

## Part E: revisions to earlier assignments

**Instructions for claude.ai.** Add a section "Revisions to earlier assignments" (for
example as section 3, before the AI declaration). Present it as a table with columns:
*What changed*, *Earlier assignment*, *Why*. Keep each row to one or two lines. Group the
rows under the three headings below. The decision numbers (Dn) refer to the project's
decision log and may be left out of the table.

### E1. Model logic and parameters

| What changed | Earlier | Why |
|---|---|---|
| The kill rate is derived, κ = α·β; every config (explore, presentation, sweep) gives α, and `kappa` is rejected (D16) | A3 §2.1 (explore configs gave κ); A4 Table 4 and A5 Fig. 2 list κ as the parameter and α as derived | Scenarios and sweeps are defined by α relative to α_c; one input convention for all modes. The model still runs on β, κ, µ, ν. |
| Exact event scheduling: next-reaction method with one clock per agent and rescaling of pending times when rates change (Gibson–Bruck), built on Agents.jl's event queue without its automatic rate-based scheduling (D1) | A3 §2.2; A4 §3.1; A5 §1.2 | Agents.jl's automatic scheduling freezes a zombie's rates when the event is scheduled, which is not an exact sample when its neighbours change. |
| The agent has three extra attributes: `t_next` (time of its one valid pending event), `rate` (its total rate) and `t_created` (bite time) (D11) | A5 Fig. 2 (mode, position only) | Needed by the scheduler and by the latent-period check. |
| Two cut-offs, simulated time and number of real events; at least one required; a terminal state at the limit wins; cut-off runs are counted and excluded from p̂ (D20) | A3 §1.4; A4 Table 4 (one "cut-off") | Exact stopping rules were left open; the counts also show whether the cut-offs matter (none triggered). |
| Seed index j runs jointly over (β, α); every sweep has its own base seed; s = s0 + j·M + k (D2) | A3 §1.3; A4 §3.3 | A3's formula left j ambiguous; joint indexing makes every replication unique. |
| Largest cluster sampled every τ (explore) or every K real events and at the end (sweeps) (D3) | A2 §4.2; A3 Table 1 (end only) | At the end a contained run has no cluster; time-based sampling would depend on β. |
| Occupancy kept both in the state matrix and in Agents.jl's grid; the two are checked against each other after every event (D17) | A4 §2 ("one owner") | Using the A3 space type adds a second owner; checking them turns Invariant 2 into a runtime check. |
| Invariant 2 checked on the touched cells after every event and fully at the end of every replication (D4) | A2 §5.1 ("structural, no runtime check") | A full O(N²) check after every event is too slow for sweeps. |

### E2. Findings that changed the expectations

| What changed | Earlier | Why |
|---|---|---|
| p_span ≈ 1 − α and α_c = 0.5, independent of N and µ/β; containment happens only by early extinction (D21) | A2 §1, A3 §1.1, §3.3 framed α_c as a percolation-type threshold, with Alemi et al.'s static-lattice value 0.437 as reference | Zombies move through removed cells, so an outbreak that survives its first confrontations is never walled in. |
| The critical scenario shows the coin flip (same α, opposite outcomes) but not the "large, ragged, holey region"; that picture appears at α = 1 instead, shown as an extra illustration (D28, D29) | A2 §3.3 | At α ≈ 0.5 the outcome is decided in the first few events. |
| Alemi et al. are the inspiration, not a benchmark; the static-lattice check with µ = 0 is dropped (D9, D68, D69) | A3 §3.3 (validation against Alemi's α_c) | It would need a static mode, a new terminal outcome and a wrapping criterion: a different model. |
| The collapse of the largest cluster near α ≈ 0.4 is site percolation of the final pattern of agent cells, α ≈ 1 − p_c ≈ 0.407; not a threshold of spanning (D70) | A2 S4 | Found when analysing the sweeps. |

### E3. Experiments, outputs and interface

| What changed | Earlier | Why |
|---|---|---|
| Pilot + fine sweep replaced by wide sweep (whole curve vs 1 − α) + fine sweep (α_c), each at N = 100 and 250, fine also at N = 50 (D50) | A3 §1.3, §3.3 | Locating the crossing (the pilot's job) was already done by the early-extinction finding. |
| Rate ratios varied through β ∈ {0.04, 0.25, 1, 4} at µ = ν = 1 (µ/β = 25, 4, 1, 0.25) (D47) | A3 §3.3 (four β values "informed by" Alemi's µ/β ≈ 25; µ, ν fixed; values left open) | Only ratios matter; this keeps µ fixed and the cost bounded. |
| Production N = 250 from the mini-experiment (D49) | A3 §2.3 | Largest tested N whose sweeps fit 192 core-hours. |
| A coarse α scan before the sweeps chooses the scenario seeds by rules fixed in advance (D7, D15, D27) | A2 §3 | Scenarios shown without cherry-picking. |
| Correctness experiments added: independent Gillespie reference simulator and a fixed pass rule for statistical checks (D35, D38, D39) | A4 §3.3; spec §9.2 | Tests the scheduler as a whole; ≈ 10 checks at 2 SE would fail by chance too often. |
| Logistic fit primary, with a straight-line fit and A3's interpolation + bootstrap as cross-checks (D44, D45, D55) | A3 §1.3 | Interpolation is ill-defined on a fine, noisy grid. |
| A third mode `presentation` (N = 5, one frame per event) and an animation of lattice and counts in sync (MP4 + GIF, adjustable speed) (D63–D66) | A2 §2, A3 §2.1 (explore and batch only), A3 Table 1 (PNG sequence / GIF) | Feedback from the project meeting; a GIF cannot be paused, an MP4 in PowerPoint can. |
| Own event loop instead of Agents.jl's `run!`, and animations from stored snapshots instead of `abmvideo` (D12, D14) | A3 §3.1, Table 1 | `run!` advances in fixed time steps, detects termination late and cannot sample every K events. |
| `run.jl --resume` and `--dry-run`; scripts for the demo, scan, verification and analysis next to `run.jl` (D8, D40, D67) | A3 §2.1, §3.2 | Deliberate resume that cannot change the grid or seeds; the dry run shows what a config entails. |

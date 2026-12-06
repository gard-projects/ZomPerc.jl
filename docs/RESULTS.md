# ZomPerc results guide

This guide covers what the figures show, how to regenerate them, and which question each
one answers. The figures are in `results/`, which is not committed. Every figure can be
rebuilt with one command from a config file or a run folder. The decisions behind these
choices are D47–D58 in `DECISIONS.md`, and the full numbers are in `REPORT_NOTES.md` §7.

## 1. Purpose and secondary questions

**Main purpose (Assignment 2 §1):** estimate the critical threshold α_c = κ/β, with its
uncertainty, at which a single zombie is equally likely to span the lattice (every
susceptible individual is reached) or to be contained (the outbreak dies out).

**Secondary questions (Assignments 3 and 4):**
- **S1:** Does α_c depend on the rate ratios? We vary µ/β, and ν/β varies with it.
- **S2:** Does α_c depend on the lattice size N (finite-size check)?
- **S3:** Why is the threshold where it is (mechanism, early extinction)?
- **S4:** How do outbreak size, cluster size and duration change with α and β?
- **S5:** Which N is feasible within the compute budget, and do the cut-offs matter?

**Answer in one sentence:** p_span(α) = 1 − α, so **α_c = 0.500 ± 0.005**. This holds for
every µ/β (S1) and every N (S2). An outbreak that survives its first few
bite-or-kill confrontations is never contained, because zombies can also move through
removed cells (S3, decision D21).

## 2. Data

| Sweep | N | α grid | M per α | Replications | Run folder |
|---|---|---|---|---|---|
| fine | 50, 100, 250 | 0.40–0.60, step 0.02 | 1000 | 44 000 each | `results/batch/20261121-fine_N{50,100,250}` |
| wide | 100, 250 | 0.05–0.95, step 0.05, plus 1.0 and 1.2 | 400 | 33 600 each | `results/batch/20261121-wide_N{100,250}` |

- **Parameters:** all sweeps use µ = ν = 1 and β ∈ {0.04, 0.25, 1, 4}, which gives
  µ/β = 25, 4, 1 and 0.25.
- **Totals:** 199 200 replications ran with 0 errors and 0 cut-offs, in about 13.5 hours
  on 8 threads.
- **Folder contents:** each folder holds `replications.csv` (one row per replication),
  `summary.csv` (one row per β and α) and `analysis/` (estimates and figures).

## 3. Commands

```bash
# Production sweeps (≈ 13.5 h; each sweep runs its analysis at the end)
nohup setsid scripts/run_production.sh > results/setup/<date>-production.log 2>&1 < /dev/null &
julia --project=. --threads 8 run.jl --config configs/sweeps/fine_N250.toml   # one sweep
julia --project=. --threads 8 run.jl --resume results/batch/<folder>          # continue one

# Figures 1–3, 5 and 7: re-analyse a finished sweep (seconds; reads the CSVs only)
julia --project=. scripts/analyse.jl results/batch/20261121-fine_N250

# Figure 4: finite-size check over the three fine sweeps (run analyse.jl on them first)
julia --project=. scripts/finite_size.jl

# Figure 6: N mini-experiment and feasibility plot (≈ 3 min)
julia --project=. --threads 8 scripts/mini_N.jl

# Figure 8: largest-cluster collapse from the production sweeps (seconds)
julia --project=. scripts/cluster_collapse.jl

# Scenario demo: animations (MP4 + GIF), stills and state counts (≈ 45 s)
julia --project=. scripts/demo.jl
# Presentation mode: the four scenarios at N = 5, one frame per event (≈ 55 s)
julia --project=. scripts/demo.jl --presentation            # add --N 7, --fps 4
# Seeds of the presentation scenarios (D66, ≈ 20 s)
julia --project=. --threads 8 scripts/scan.jl --presentation --N 5

# Which replications a config entails, without running it (D67)
julia --project=. run.jl --config configs/sweeps/fine_N250.toml --dry-run

# Statistical verification (≈ 7 s) and the full test suite (≈ 1 min)
julia --project=. --threads 8 scripts/verify.jl
julia --project=. -e 'using Pkg; Pkg.test()'
```

Every figure is written as PDF (for the report) and PNG (for the slides).

## 4. Main figures

### Figure 1: p̂(α) near the threshold (main purpose)
- **File:** `results/batch/20261121-fine_N250/analysis/p_hat_beta{0p04,0p25,1p0,4p0}.png`,
  one file per β.
- **Axes:**
  - x is the inverse virulence α = κ/β, from 0.40 to 0.60;
  - y is the estimated spanning probability p̂(α), the fraction of terminated runs that
    spanned.
- **What it shows:**
  - the points are p̂ with ±1 SE bars, from 1000 runs each;
  - the black curve is the logistic fit;
  - the red line and band mark α_c and its 95 % CI;
  - the dashed line is the early-extinction prediction 1 − α.
- **Observed:**
  - the points scatter around 1 − α and cross 0.5 at α_c, which is between 0.500 and
    0.504 for all four β (SE ≈ 0.005);
  - the logistic curve and the line 1 − α are indistinguishable over this range;
  - A3's interpolation method is noisy here, at 0.479–0.515 (D45).

### Figure 2: the whole p̂(α) curve (main purpose and S3)
- **File:** `results/batch/20261121-wide_N250/analysis/p_hat_beta*.png`.
- **Axes:** the same as Figure 1, but with α from 0.05 to 1.2.
- **Observed:**
  - p̂ follows the straight line 1 − α from α = 0.05 to 0.95 (|z| ≤ 2.2 at all 19
    points), and drops to about 0 at α ≥ 1;
  - there is no S-shaped step anywhere, so the threshold is not a sharp phase
    transition;
  - a straight line fitted on α < 1 has slope −0.99 to −1.03, consistent with −1 (D55).

### Figure 3: α_c against µ/β (S1)
- **File:** `results/batch/20261121-fine_N250/analysis/alpha_c_vs_mu_over_beta.png`.
- **Axes:**
  - x is µ/β, how fast zombies move relative to biting, on a log scale from 0.25 to 25;
  - y is α_c with its 95 % CI, and a dashed line marks the prediction 0.5.
- **Observed:** all four estimates are within 1 SE of 0.5, so α_c does not depend on
  movement speed. Movement only reshuffles zombies behind the front (D30).

### Figure 4: α_c against N (S2)
- **File:** `results/analysis/20261122-finite_size/alpha_c_vs_N.png`.
- **Axes:**
  - x is the lattice size N (log scale: 50, 100, 250);
  - y is α_c with its 95 % CI;
  - there is one colour per µ/β, slightly offset so the bars don't overlap, and a dashed
    line marks 0.5.
- **Observed:**
  - all 12 estimates lie within 1.5 SE of 0.5;
  - the weighted trend is dα_c/dlog₁₀N = +0.0006 ± 0.0048 (z = 0.12), and the pooled
    estimate is α_c = 0.5001 ± 0.0014;
  - so α_c does not depend on N;
  - the logistic k doesn't grow with N either (3.5–4.5 at every N), which again means no
    sharpening transition (D57).

### Figure 5: early extinction (S3, the mechanism)
- **File:** `results/batch/20261121-wide_N250/analysis/early_extinction.png`.
- **Axes:**
  - x is α;
  - y is the fraction of terminated runs.
- **What it shows:**
  - circles are the fraction contained;
  - triangles are the fraction contained within the first 5 bite-or-kill
    confrontations;
  - the dashed line is α, the extinction probability of a branching process
    (Alemi et al. Eq. 33).
- **Observed:**
  - the containment fraction lies on the line α for all β;
  - for α ≲ 0.45, almost every contained run died within 5 confrontations;
  - for larger α some die slightly later, but still very early (on average at most 15
    bites before extinction for α ≤ 0.95);
  - this explains α_c = 0.5: containment = α, so spanning = 1 − α, which equals 0.5 at
    α = 0.5.

### Figure 6: feasible lattice size (S5)
- **File:** `results/setup/20261121-mini_N/feasibility.png`.
- **Axes:**
  - x is the lattice size N (log scale);
  - y is the predicted wall time of a full sweep on 8 cores, in hours (log scale).
- **What it shows:**
  - the points are measured at N = 25, 50, 100 and 250 (most expensive case,
    µ/β = 25, α = 0.5);
  - the lines are a power-law fit (time ∝ N^3.2) for the wide and the fine sweep;
  - the dashed horizontal line is the 24 h budget;
  - the solid vertical line is the largest feasible N (about 379), and the dotted line
    is the chosen N = 250.
- **Observed:**
  - the prediction for N = 250 was 7.4 h (fine) and 5.6 h (wide);
  - the actual times were 7.8 h and 4.9 h, so the model of the cost held;
  - none of the 199 200 production runs hit a cut-off.

### Figure 7: per-replication outcomes (S4)
- **File:** `results/batch/20261121-wide_N250/analysis/correlates_vs_alpha.png` (three
  panels), with the coefficients in `correlations.csv`.
- **Axes:** x is α in all three panels. The y axes, one per panel, are:
  - the mean outbreak size (number of bites);
  - the mean largest cluster of exposed and zombie cells seen during the run;
  - the mean time to termination.
  Each panel has one line per β.
- **Observed:**
  - **Outbreak size:** falls linearly with α, with no difference between β (r = −0.60
    with α).
  - **Largest cluster:** falls from about 57 000 cells at α = 0.05 to about 25 000 at
    0.35, then collapses to about 750 at 0.45 and about 220 at 0.5 (r = −0.74 with α).
  - **Duration:** decreases with β, but more slowly than 1/β, because µ and ν stay
    fixed (mean t_end at α = 0.5 is 2 375, 461, 209 and 130 for β = 0.04, 0.25, 1 and 4;
    1/β would give 25× and not 11× from β = 1 to 0.04) and barely depends on α
    (corrected 6 Dec after checking against results/; it said "scales roughly as 1/β"). Only duration correlates
    with β (r = −0.17).
- **Cluster collapse:** explained in Figure 8 (D70).

### Figure 8: collapse of the largest cluster (S4, D70)
- **File:** `results/analysis/<date>-cluster_collapse/cluster_collapse.png`, with the
  numbers in `cluster_collapse.csv`. Made by `scripts/cluster_collapse.jl` from the fine
  (N = 50, 100, 250) and wide (N = 100, 250) sweeps, spanning runs only.
- **Axes:** x is α; y is a share of the lattice (N²).
- **What it shows:** per N, the median largest cluster of exposed and zombie cells, with
  an interquartile band; the dashed line is the final share of agent cells 1 − α; the
  dotted line is α = 1 − p_c ≈ 0.407, with p_c = 0.5927 the site-percolation threshold of
  the square lattice.
- **Observed:**
  - the final share of agent cells is 1 − α to three decimals: every confrontation is a
    bite (rate β) or a kill (rate κ), so kills ≈ α·bites, and a spanning run bites every
    S cell;
  - for α ≤ 0.35 the largest cluster holds almost all agent cells;
  - near α ≈ 0.4 it collapses, and the collapse sharpens with N (at α = 0.44 the median
    share is 0.24, 0.11 and 0.03 for N = 50, 100 and 250).
- **Explanation:** the final pattern of agent cells is close to random site percolation
  with occupation 1 − α, which has a giant cluster only for 1 − α > p_c, i.e.
  α < 0.407. It is a geometric transition of the final pattern, separate from the
  spanning threshold 0.5, and the spanning probability does not change there.
  "Close to" because removed cells are not placed fully independently.

## 5. Scenarios (presentation demo)

`scripts/demo.jl` runs the scenario configs in `configs/scenarios/` and writes them to
`results/explore/<date>-<scenario>-seed<seed>/`. Each folder contains `lattice.gif`,
`animation.mp4` and `animation.gif` (lattice and state counts in sync, D63), three
stills (`still_first`, `still_middle` and `still_last`, each also as `still_*_report`
without legend and footnote for the report's 2×2 grid, D74), `state_counts.png` (S, E, Z and
R over time) and `cluster_sizes.csv`.

**Presentation mode (D65, D66).** `scripts/demo.jl --presentation` runs
`configs/presentation/N5/` (or `--N 7`) and writes to
`results/presentation/<date>-<scenario>-N<N>-seed<seed>/`. Every real event is one frame:
the title names the event, the changed cells are outlined in blue, and the counts are
drawn up to that event. The MP4 is for PowerPoint (click to pause, scrub bar); speed is
set by `frames_per_second` (default 8) or `--fps`. The final frame is held for 1 s.
The seeds come from the same rules as at N = 50 (D15) and turned out to be the same
seeds. At N = 5 and α = 0.48, p̂ = 0.56 ± 0.02, so the 1 − α behaviour already holds.
The contained and critical-contained runs are short (3 and 1 events): early extinction
(D21) is exactly what a contained run at these α looks like.

| Scenario (A2) | Config | α | Outcome |
|---|---|---|---|
| Contained | `contained.toml` (seed 6003) | above α_c | outbreak dies out |
| Spanning | `spanning.toml` (seed 1201) | below α_c | every S reached |
| Critical | `critical_span.toml` (seed 8402) and `critical_contained.toml` (seed 8401) | 0.48 | same α, opposite outcomes |
| Critical, large contained outbreak | `critical_branching.toml` (seed 7651) | 1.0 | many bites, then extinction |

## 6. Conclusions

1. **Main purpose:** α_c = 0.500 ± 0.005 at N = 250 for every tested µ/β. Pooled over
   N and µ/β, it is 0.5001 ± 0.0014.
2. **S1, S2:** no dependence on µ/β (0.25–25) or on N (50–250).
3. **S3:** the threshold is set by early extinction, p_span = 1 − α. It is not a
   percolation transition. Alemi et al. inspired the model, but its core logic differs
   (movement through removed cells), so their static-lattice threshold is not a target
   (D69).
4. **S4:** outbreak size falls linearly with α. The largest cluster collapses near
   α ≈ 0.407 = 1 − p_c: the final pattern of agent cells behaves like site percolation
   with occupation 1 − α (Figure 8, D70). Duration is set by β.
5. **S5:** N = 250 was feasible, and N ≈ 340–380 would have been the limit. The
   cut-offs never triggered.
6. **Correctness:** see `REPORT_NOTES.md` §6. That covers the fixtures, fuzz runs,
   statistical checks against theory, the independent reference simulator, and the
   estimator behaviour (CI width shrinks as 1/√M).

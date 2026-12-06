# Time log

For the report's "Plan and reflection" section (plan vs time spent) and the
presentation's project-management part. One line per work session. Claude Code adds a
line at the end of each session; Gard corrects the hours.

| Date | Phase | Planned | Done | Hours (Gard) | Deviation from plan / notes |
|---|---|---|---|---|---|
| 2026-11-17 | Setup | Claude Code instructions, spec, plan | done | | |
| 2026-11-17 | Phase 0 | Env check, decisions D1–D4 (plan: 17–19 Nov, incl. Phase 1) | done; D1–D16 decided (12 more than planned), spec/report notes updated | 2-3 hours | Decision round grew from 4 to 16 questions; Phase 1 not started yet, still within the 17–19 Nov window |
| 2026-11-17 | Planning | Schedule from IMPLEMENTATION_PLAN.md | replaced fixed schedule by a progress table; project meetings 23 and 30 Nov added | | Meetings on 23 and 30 Nov require showable code earlier than planned (demo was planned for 25–27 Nov); goal: all code (Phases 1–7) by 22 Nov, minimum Phases 1–4 |
| 2026-11-19 | Phase 1 | Skeleton, types, config parsing/validation, seeds, run.jl (planned 18 Nov) | done; 162 tests pass | (in the 1 h below) | Started 19 Nov instead of 18 Nov; no code change to the plan |
| 2026-11-19 | Phase 2 | Lattice, neighbours, regimes, events with guard, counters, Λ, D4 checks | done; 407 tests pass; D17–D19 decided in a grilling round | (in the 1 h below) | Same day as Phase 1 (ahead of the original 20–24 Nov window) |
| 2026-11-19 | Phase 3 | Next-Reaction scheduler (D1), event loop (D14), run_replication, cut-offs, trace | done; 2110 tests pass; 3120-run fuzz with all checks clean | 1 (Phases 1–3 together) | Same day as Phases 1–2; originally planned 20–24 Nov |
| 2026-11-20 | Phase 4 | Explore mode, clusters, snapshots, GIF/plots, run folders, scan.jl, scenario configs, demo.jl | done; 2282 tests; demo of all scenarios with one command | (in the 3 h below) | Pre-coding scans revealed the early-extinction finding (D21); 11 decisions (D21–D31) taken in grilling rounds; on track for the 23 Nov meeting |
| 2026-11-20 | Phase 5 | Statistical checks (spec §9.2) | done; independent reference simulator, verify.jl (11 checks, 7 s), 2490 tests; one inconclusive check investigated (no bias) | (in the 3 h below) | Same day as Phase 4; originally planned 28 Nov–1 Dec |
| 2026-11-20 | Phase 6 | Batch mode: threaded sweeps, append-per-row CSV, resume, abort on error, summary | done; acceptance (tiny sweep, 1 vs 8 threads identical, interrupt + resume without duplicates) passed; 2515 tests | 3 (Phases 4–6 together) | Same day; originally planned 28 Nov–1 Dec |
| 2026-11-21 | Phase 7 | Analysis: α_c estimation, figures, analyse.jl, auto-analysis after sweeps | done; test sweep (16 800 runs, 27 s) used to choose the estimator; 2536 tests | (in the 2 h below) | Planned 1–3 Dec; done 21 Nov |
| 2026-11-21 | Phase 8 | N mini-experiment, production sweeps (planned 1–7 Dec) | mini-experiment and feasibility plot done (N = 250 chosen, D47–D54); production sweeps launched under nohup: N = 50 and 100 finished, N = 250 running (expected done ~02:30 22 Nov) | 2 (Phases 7–8 together) | About 2 weeks ahead of the original plan; pilot sweep replaced by the M = 400 scan (D50) |
| 2026-11-22 | Phase 8 | Review of the production sweeps, finite-size check, results guide | done; D55–D58; α_c = 0.500 ± 0.005, no N or µ/β dependence; docs/RESULTS.md and meeting summary | | Phase 8 completed 22 Nov (planned 4–7 Dec) |
| 2026-11-23 | After meeting | Animation (MP4/GIF, synced counts), presentation mode, --dry-run, cluster-collapse figure, experiment-language notes | done; D62–D71; 2682 tests pass | 1 hour | Assignment due 27 Nov; code side complete before writing |
| 2026-12-06 | Report | Report variant of the lattice stills, compact early-extinction legend, matching cluster-collapse size | done; D73–D75; figures regenerated | | |
| 2026-12-06 | Report | Code comments and README; p̂(α) figure sized for the report, bare report stills | done; D76; figures regenerated | | |

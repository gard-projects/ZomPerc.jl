# Purpose: light, deterministic versions of the statistical checks and of
# the pass rule.
#
# Light versions of the Phase 5 checks with fixed seeds, so the suite is deterministic
# (it cannot fail by chance) and fast. The full checks with the D38 pass rule run in
# scripts/verify.jl.
@testset "reference simulator (D35)" begin
    p = Params(1.0, 0.4, 1.0, 1.0, 6)
    for seed in 1:50
        r = reference_replication(p, seed)
        @test r.outcome in (:span, :contained)
        @test reference_replication(p, seed) == r                     # reproducible
        @test r.n_bites >= r.n_conversions
        r.outcome == :span && @test r.n_bites == p.N^2 - 1            # every S was bitten
    end
    @test reference_replication(p, 3; cutoff_events = 2).outcome in (:cutoff, :contained)
end

@testset "statistical checks (fixed seeds)" begin
    for c in (check_confrontation(0.5, 200; seed0 = 11),
              check_latent(1.0, 400; seed0 = 12),
              check_latent(1.0, 200; seed0 = 13, method = :censored),
              check_msd(1.0, 10.0, 2000; seed0 = 14),
              check_rate_scaling(2.0, 400; seed0 = 15)...,
              check_against_reference(Params(1.0, 0.5, 1.0, 1.0, 6), 600; seed0 = 16)...)
        @test abs(zvalue(c)) < 3
        @test c.n > 0 && c.se > 0
    end
    # The MSD helper unwraps steps across the boundary: on a 5×5 lattice the walk
    # must still reach distances beyond the lattice size for long times.
    d2 = msd_displacements(5.0, 40.0, 200; seed0 = 17, N = 5)
    @test maximum(d2) > 25
end

@testset "pass rule (D38)" begin
    # A fake check that always returns the given z-value.
    fixed(z) = (s, o) -> CheckResult("synthetic", 0.0, z, 1.0, 1)
    @test apply_pass_rule(fixed(1.5)).verdict == "pass"
    @test apply_pass_rule(fixed(-3.5)).verdict == "FAIL"
    # 2 ≤ |z| < 3 triggers exactly one re-run with scale 4 and new seeds.
    calls = Tuple{Int, Int}[]
    rerun = (s, o) -> (push!(calls, (s, o)); CheckResult("synthetic", 0.0, s == 1 ? 2.4 : 0.5, 1.0, 1))
    out = apply_pass_rule(rerun)
    @test out.verdict == "pass after re-run" && calls == [(1, 0), (4, 10_000_000)]
    @test length(out.results) == 1 && length(out.rerun) == 1
    @test apply_pass_rule((s, o) -> CheckResult("x", 0.0, 2.5, 1.0, 1)).verdict ==
          "inconclusive after re-run"
end

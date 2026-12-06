# Purpose: tests of whole runs: same seed gives the same run, random small runs
# with every check switched on, cut-offs, rate scaling and the agents' stored clocks.

@testset "replication" begin
    generous = RunOptions(cutoff_events = 10^7)

    @testset "reproducibility: same seed ⇒ identical event sequence (spec §9.2 item 5)" begin
        p = Params(1.0, 0.4, 5.0, 2.0, 12)
        for seed in (1, 7, 123)
            r1 = run_replication(p, seed, generous; trace = true)
            r2 = run_replication(p, seed, generous; trace = true)
            @test r1.trace == r2.trace
            @test hash(r1.trace) == hash(r2.trace)
            @test (r1.outcome, r1.t_end, n_events(r1)) == (r2.outcome, r2.t_end, n_events(r2))
            @test length(r1.trace) == n_events(r1)
        end
        a = run_replication(p, 1, generous; trace = true)
        b = run_replication(p, 2, generous; trace = true)
        @test a.trace != b.trace
    end

    @testset "fuzz: N = 3…10, all checks after every event (D4 debug_checks)" begin
        # check_consistency, the counter checks and check_rates run after every event;
        # any inconsistency in the affected-agents logic throws InvariantViolation.
        opts = RunOptions(cutoff_events = 10^6, debug_checks = true)
        outcomes = Dict(:span => 0, :contained => 0, :cutoff => 0)
        for N in 3:10, α in (0.2, 0.5, 1.2), μ in (0.5, 25.0), seed in 1:6
            r = run_replication(Params(1.0, α, μ, 1.0, N), 1000N + seed, opts)
            outcomes[r.outcome] += 1
            @test r.outcome in (:span, :contained)        # small lattices terminate
            @test r.S + r.E + r.Z == N^2 - r.R
            @test r.outcome == :span ? r.S == 0 : (r.Z == 0 && r.E == 0)
        end
        @test outcomes[:span] > 20 && outcomes[:contained] > 20   # both outcomes exercised
        @test outcomes[:cutoff] == 0
    end

    @testset "events are well-formed" begin
        p = Params(1.0, 0.3, 3.0, 1.0, 8)
        r = run_replication(p, 5, generous; trace = true)
        times = [e.t for e in r.trace]
        @test issorted(times)                              # Invariant 3: t never decreases
        @test count(e -> e.kind == BiteEvent, r.trace) == r.n_bites
        @test count(e -> e.kind == KillEvent, r.trace) == r.n_kills
        @test count(e -> e.kind == MoveEvent, r.trace) == r.n_moves
        @test count(e -> e.kind == ConversionEvent, r.trace) == r.n_conversions
        @test r.t_end == last(times)
        N = p.N
        for e in r.trace
            e.kind == ConversionEvent ? (@test e.y == e.x) :
                (@test e.y in neighbour_table(N)[e.x...])
        end
    end

    @testset "cut-offs (D20)" begin
        p = Params(1.0, 0.05, 25.0, 1.0, 30)   # α small: runs are long
        # Event cut-off: undecided runs stop at exactly the limit.
        r = run_replication(p, 1, RunOptions(cutoff_events = 25))
        @test r.outcome == :cutoff && n_events(r) == 25
        @test r.S > 0 && r.Z + r.E > 0
        # Time cut-off: stop before an event past cutoff_time; clock set to it.
        seed = findfirst(s -> n_events(run_replication(p, s, generous)) > 100, 1:100)
        full = run_replication(p, seed, generous; trace = true)
        τc = full.trace[40].t + 1e-9                     # just after the 40th event
        rt = run_replication(p, seed, RunOptions(cutoff_time = τc); trace = true)
        @test rt.outcome == :cutoff
        @test rt.t_end ≈ τc
        @test rt.trace == full.trace[1:40]                # same path up to the cut-off
        @test all(e -> e.t <= τc, rt.trace)
        # The event that reaches the limit also terminates: terminal outcome wins.
        q = Params(1.0, 0.5, 25.0, 1.0, 4)
        for seed in 1:20
            done = run_replication(q, seed, generous)
            again = run_replication(q, seed, RunOptions(cutoff_events = n_events(done)))
            @test again.outcome == done.outcome
            @test n_events(again) == n_events(done)
        end
    end

    @testset "rate scaling, same seed (D13a)" begin
        p = Params(1.0, 0.4, 5.0, 2.0, 10)
        for seed in 1:10
            base = run_replication(p, seed, generous; trace = true)
            # c = 2 is exact in binary floating point: identical events, times halved.
            r2 = run_replication(Params(2.0, 0.4, 10.0, 4.0, 10), seed, generous; trace = true)
            @test [(e.kind, e.agent, e.x, e.y) for e in r2.trace] ==
                  [(e.kind, e.agent, e.x, e.y) for e in base.trace]
            @test [e.t for e in r2.trace] == [e.t / 2 for e in base.trace]
            @test r2.outcome == base.outcome
            # c = 3: same events (rounding could in principle flip a branch), times / 3.
            r3 = run_replication(Params(3.0, 0.4, 15.0, 6.0, 10), seed, generous; trace = true)
            @test [(e.kind, e.x, e.y) for e in r3.trace] == [(e.kind, e.x, e.y) for e in base.trace]
            @test r3.t_end ≈ base.t_end / 3
        end
    end

    @testset "run_model! from an A5 object diagram" begin
        # From A5 Fig. 4 (S = 0) the run is already terminal: no event happens. The
        # counters keep the values the diagram state starts with (8 + 2 + 7 = 17).
        r = run_model!(fig4(), 0, generous)
        @test r.outcome == :span && n_events(r) == 17 && r.t_end == 0.0
        @test r.n_moves == 0
        # From A5 Fig. 3 (no agents) it is already contained.
        @test run_model!(model_from_state(FIX, FIG3_STATE, []), 0, generous).outcome == :contained
        # From A5 Fig. 1 a full run follows.
        r1 = run_model!(model_from_state(FIX, FIG1_STATE, [((2, 2), Zombie)]; seed = 42,
                                         debug_checks = true), 42, generous)
        @test r1.outcome in (:span, :contained)
    end

    @testset "last-events buffer (D6)" begin
        p = Params(1.0, 0.3, 25.0, 1.0, 10)
        m = new_model(p, 9; record_trace = true)
        r = run_model!(m, 9, generous)
        recent = recent_events(m)
        @test length(recent) == min(50, n_events(r))
        @test recent == abmproperties(m).trace[end-length(recent)+1:end]
        m2 = model_from_state(FIX, FIG1_STATE, [((2, 2), Zombie)])
        @test isempty(recent_events(m2))
    end

    @testset "stored clocks match the neighbourhood (OCL RateZombie, Pending)" begin
        m = fig4()
        start_clocks!(m)
        check_rates(m)
        z = agent_at(m, (2, 2))
        @test z.rate == 0.0 && z.t_next == Inf             # Blocked: parked
        abmproperties(m)                                    # corrupt one stored rate
        agent_at(m, (1, 2)).rate = 1.0
        @test_throws InvariantViolation check_rates(m)
    end
end

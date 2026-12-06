# Purpose: tests of the four events: their effect, the legal and illegal cell
# changes, and that broken preconditions throw InvariantViolation.

@testset "events" begin
    @testset "set_cell!: legal and illegal changes (Invariant 4, cell form)" begin
        # set_cell! itself only looks at the one cell, so the cell is set up directly.
        function try_change(from, to)
            m = model_from_state(FIX, FIG3_STATE, [])
            abmproperties(m).state[1, 1] = from
            set_cell!(m, (1, 1), from, to)
            return abmproperties(m).state[1, 1]
        end
        for (from, to) in ((Susceptible, Occupied), (Occupied, Removed), (Removed, Occupied))
            @test try_change(from, to) == to
        end
        for from in instances(CellState), to in instances(CellState)
            (from, to) in ((Susceptible, Occupied), (Occupied, Removed), (Removed, Occupied)) &&
                continue
            @test_throws InvariantViolation try_change(from, to)   # S→R, R→S, O→S, X→X
        end
        m = model_from_state(FIX, FIG3_STATE, [])
        @test_throws InvariantViolation set_cell!(m, (1, 1), Removed, Occupied)  # cell is S
        @test abmproperties(m).state[1, 1] == Susceptible   # rejected change not applied
    end

    @testset "fixture 2: one bite from the initial state (A5 §3 example)" begin
        m = fig1()
        z = agent_at(m, (2, 2))
        e = bite!(m, z, (1, 2))
        l = abmproperties(m)
        @test (l.S, l.E, l.Z, l.R) == (7, 1, 1, 0)
        @test total_rate(m) == 5.5               # 1.5 · 3 + ν
        @test e.mode == Exposed && e.pos == (1, 2) && e.t_created == 0.0
        @test cell(m, (1, 2)) == Occupied
        @test l.n_bites == 1
        @test z.mode == Zombie && z.pos == (2, 2)   # the biter is unchanged
    end

    @testset "Fig. 1 → Fig. 3 by events: bite, convert, kill, kill" begin
        m = fig1()
        z = agent_at(m, (2, 2))
        e = bite!(m, z, (1, 2))
        convert!(m, e)
        @test e.mode == Zombie && e.pos == (1, 2) && cell(m, (1, 2)) == Occupied
        kill!(m, z, (2, 1))                      # killed by its left neighbour
        kill!(m, e, (1, 1))                      # killed by its left neighbour
        l = abmproperties(m)
        @test l.state == FIG3_STATE
        @test (l.S, l.E, l.Z, l.R) == (7, 0, 0, 2)
        @test (l.n_bites, l.n_conversions, l.n_kills, l.n_moves) == (1, 1, 2, 0)
        @test nagents(m) == 0 && total_rate(m) == 0.0 && is_contained(m)
        check_consistency(m)
    end

    @testset "move changes neighbourhoods (A4 Table 3)" begin
        m = fig4()
        z1 = agent_at(m, (1, 2))
        move!(m, z1, (1, 1))
        l = abmproperties(m)
        @test z1.pos == (1, 1) && cell(m, (1, 1)) == Occupied && cell(m, (1, 2)) == Removed
        @test (l.S, l.E, l.Z, l.R) == (0, 1, 6, 2) && l.n_moves == 1   # counts unchanged
        @test id_in_position((1, 2), m) == 0
        # (2,2) gains a vacant neighbour (1,2) and is no longer blocked;
        # (2,1) loses its only vacant neighbour (1,1) and becomes blocked.
        @test regime(m, agent_at(m, (2, 2))) == Roaming
        @test regime(m, agent_at(m, (2, 1))) == Blocked
        @test total_rate(m) == 126.0
        check_consistency(m)
    end

    @testset "preconditions (spec §4 Table 2, A5 OCL contracts)" begin
        m = fig4()
        e = agent_at(m, (3, 2))
        z = agent_at(m, (1, 2))
        @test_throws InvariantViolation move!(m, e, (3, 3))      # exposed cannot move
        @test_throws InvariantViolation convert!(m, z)           # zombie cannot convert
        @test_throws InvariantViolation move!(m, z, (1, 3))      # target occupied
        @test_throws InvariantViolation move!(m, z, (3, 3))      # not a neighbour
        @test_throws InvariantViolation bite!(m, z, (1, 1))      # target not susceptible
        @test_throws InvariantViolation kill!(m, z, (1, 1))      # target not susceptible
        m1 = fig1()
        z1 = agent_at(m1, (2, 2))
        @test_throws InvariantViolation bite!(m1, z1, (1, 1))    # diagonal: not a neighbour
        @test_throws InvariantViolation move!(m1, z1, (1, 2))    # target susceptible
        e1 = bite!(m1, z1, (1, 2))
        @test_throws InvariantViolation bite!(m1, e1, (1, 1))    # exposed cannot bite
        @test_throws InvariantViolation kill!(m1, e1, (1, 1))    # exposed cannot be killed
        # A failed precondition changes nothing.
        l = abmproperties(m1)
        @test (l.S, l.E, l.Z, l.R) == (7, 1, 1, 0)
        check_consistency(m1)
    end

    @testset "runtime checks (D4, D17)" begin
        # Corrupt a cell far from the next event: only the full check sees it.
        m = fig1()
        abmproperties(m).state[3, 3] = Removed
        bite!(m, agent_at(m, (2, 2)), (1, 2))       # touched-cell check passes
        @test_throws InvariantViolation check_consistency(m)
        md = model_from_state(FIX, FIG1_STATE, [((2, 2), Zombie)]; debug_checks = true)
        abmproperties(md).state[3, 3] = Removed
        @test_throws InvariantViolation bite!(md, agent_at(md, (2, 2)), (1, 2))
        # Corrupt a touched cell: the per-event check sees it.
        m = fig1()
        abmproperties(m).state[1, 2] = Occupied     # occupied without an agent
        @test_throws InvariantViolation ZomPerc.after_event_checks(m, ((1, 2),))
        m = fig1()
        abmproperties(m).state[2, 2] = Removed      # agent on a cell marked vacant
        @test_throws InvariantViolation ZomPerc.after_event_checks(m, ((2, 2),))
        # Corrupt a counter: the O(1) counter check sees it.
        m = fig1()
        abmproperties(m).S += 1
        @test_throws InvariantViolation bite!(m, agent_at(m, (2, 2)), (1, 2))
    end

    @testset "agent ids are never reused" begin
        m = fig1()
        z = agent_at(m, (2, 2))
        e = bite!(m, z, (1, 2))
        convert!(m, e)
        kill!(m, z, (2, 1))
        e2 = bite!(m, e, (1, 3))
        @test e2.id ∉ (z.id, e.id)
    end
end

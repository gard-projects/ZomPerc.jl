# Purpose: the four events (bite, kill, move, conversion) and what each one does to
# the lattice, the agents and the counters. Every change of the state matrix goes through
# set_cell!, and every event is checked before and after it is applied.
#
# The four events and their effect on the state matrix, the agents and the counters
# (spec §4 Table 2, A4 Tables 2, 5), with the transition guard and the runtime checks
# of spec §7 / decision D4. No randomness here: the caller passes the target cell.
# Scheduling (which event, when) is added in Phase 3 (D1).

"""
    set_cell!(model, pos, from, to)

The only function that changes the state matrix. Throws `InvariantViolation` unless the
cell currently holds `from` and `from → to` is one of the legal changes S→O, O→R, R→O
(spec §7 Level 3, A4 Invariant 4).
"""
function set_cell!(model, pos::NTuple{2, Int}, from::CellState, to::CellState)
    state = abmproperties(model).state
    current = state[pos...]
    current == from || throw(InvariantViolation(
        "cell $pos is $current, expected $from before changing it to $to"))
    (from, to) in LEGAL_CELL_CHANGES ||
        throw(InvariantViolation("illegal cell change $from → $to at $pos"))
    state[pos...] = to
    return nothing
end

# Precondition helpers (spec §4 Table 2, A5 OCL contracts).
function require_zombie(agent::Individual, event)
    agent.mode == Zombie || throw(InvariantViolation(
        "$event by agent $(agent.id) at $(agent.pos), which is exposed, not a zombie"))
end

# Throws unless y is a neighbour of the agent and its cell is in state s.
function require_neighbour_in(model, agent::Individual, y::NTuple{2, Int},
                              s::CellState, event)
    y in neighbours(model, agent.pos) || throw(InvariantViolation(
        "$event target $y is not a neighbour of $(agent.pos)"))
    cell(model, y) == s || throw(InvariantViolation(
        "$event target $y is $(cell(model, y)), expected $s"))
end

"""
    bite!(model, zombie, y) -> Individual

A zombie at x bites the susceptible neighbour at y: M(y) S→O and a new exposed agent is
created at y with `t_created` = current time (spec §4 Table 2). Returns the new agent.
"""
function bite!(model, zombie::Individual, y::NTuple{2, Int})
    require_zombie(zombie, "bite")
    require_neighbour_in(model, zombie, y, Susceptible, "bite")
    lat = abmproperties(model)
    set_cell!(model, y, Susceptible, Occupied)
    exposed = add_agent!(y, model, Exposed, Inf, lat.params.ν, abmtime(model))
    lat.S -= 1
    lat.E += 1
    lat.n_bites += 1
    after_event_checks(model, (y,))
    return exposed
end

"""
    kill!(model, zombie, y)

The susceptible neighbour at y kills the zombie at x: M(x) O→R and the zombie is removed
(spec §4 Table 2). The cell y is unchanged; it is passed so that the precondition
M(y) = S is checked and the target appears in the event trace.
"""
function kill!(model, zombie::Individual, y::NTuple{2, Int})
    require_zombie(zombie, "kill")
    require_neighbour_in(model, zombie, y, Susceptible, "kill")
    lat = abmproperties(model)
    x = zombie.pos
    set_cell!(model, x, Occupied, Removed)
    remove_agent!(zombie, model)
    lat.Z -= 1
    lat.R += 1
    lat.n_kills += 1
    after_event_checks(model, (x,))
    return nothing
end

"""
    move!(model, zombie, y)

The zombie at x moves to the vacant neighbour y: M(x) O→R, M(y) R→O, position x→y
(spec §4 Table 2). No count changes (A4 Table 5).
"""
function move!(model, zombie::Individual, y::NTuple{2, Int})
    require_zombie(zombie, "move")
    require_neighbour_in(model, zombie, y, Removed, "move")
    x = zombie.pos
    set_cell!(model, x, Occupied, Removed)
    set_cell!(model, y, Removed, Occupied)
    move_agent!(zombie, y, model)
    abmproperties(model).n_moves += 1
    after_event_checks(model, (x, y))
    return nothing
end

"""
    convert!(model, agent)

An exposed agent becomes a zombie at the same position; the state matrix is unchanged
(spec §4 Table 2, A5 OCL contract of `convert()`).
"""
function convert!(model, agent::Individual)
    agent.mode == Exposed || throw(InvariantViolation(
        "conversion of agent $(agent.id) at $(agent.pos), which is already a zombie"))
    lat = abmproperties(model)
    agent.mode = Zombie
    lat.E -= 1
    lat.Z += 1
    lat.n_conversions += 1
    after_event_checks(model, (agent.pos,))
    return nothing
end

# --- runtime checks (spec §7, D4, D17) ----------------------------------------------

"""
    after_event_checks(model, touched)

Checks run after every event (D4): the touched cells agree with the agent positions
(OCL `Consistency`, D17) and the O(1) counter invariants hold. With
`debug_checks = true` the full O(N²) `check_consistency` runs as well.
"""
function after_event_checks(model, touched)
    for pos in touched
        check_cell(model, pos)
    end
    check_counters(model)
    abmproperties(model).debug_checks && check_consistency(model)
    return nothing
end

# M(x) = O ⇔ an agent is at x (D17: state matrix vs GridSpaceSingle).
function check_cell(model, pos::NTuple{2, Int})
    occupied = cell(model, pos) == Occupied
    has_agent = id_in_position(pos, model) != 0
    occupied == has_agent || throw(InvariantViolation(
        "cell $pos is $(cell(model, pos)) but " *
        (has_agent ? "holds agent $(id_in_position(pos, model))" : "holds no agent")))
    return nothing
end

"""
    check_counters(model)

O(1) counter invariants (spec §7 Level 2, OCL `Counters` in REPORT_NOTES §1):
S + E + Z = N² − R, R = kills, S = N² − 1 − bites, E = bites − conversions,
Z = 1 + conversions − kills, and E + Z = number of agents.
"""
function check_counters(model)
    l = abmproperties(model)
    N2 = l.params.N^2
    ok = l.S + l.E + l.Z == N2 - l.R &&
         l.R == l.n_kills &&
         l.S == N2 - 1 - l.n_bites &&
         l.E == l.n_bites - l.n_conversions &&
         l.Z == 1 + l.n_conversions - l.n_kills &&
         l.E + l.Z == nagents(model) &&
         min(l.S, l.E, l.Z, l.R) >= 0
    ok || throw(InvariantViolation(
        "counters inconsistent: S=$(l.S) E=$(l.E) Z=$(l.Z) R=$(l.R) agents=$(nagents(model)) " *
        "bites=$(l.n_bites) kills=$(l.n_kills) conversions=$(l.n_conversions) (N²=$N2)"))
    return nothing
end

"""
    check_consistency(model)

Full O(N²) check (spec §7 Level 2, D4): every cell agrees with the agent positions
(OCL `Consistency`), every agent's cell is `Occupied`, the counts S, E, Z, R match the
state matrix and the agents, and the counter invariants hold.
"""
function check_consistency(model)
    l = abmproperties(model)
    N = l.params.N
    for i in 1:N, j in 1:N
        check_cell(model, (i, j))
    end
    nE = nZ = 0
    for a in allagents(model)
        cell(model, a.pos) == Occupied || throw(InvariantViolation(
            "agent $(a.id) at $(a.pos) but the cell is $(cell(model, a.pos))"))
        a.mode == Zombie ? (nZ += 1) : (nE += 1)
    end
    nS = count(==(Susceptible), l.state)
    nR = count(==(Removed), l.state)
    (nS, nE, nZ, nR) == (l.S, l.E, l.Z, l.R) || throw(InvariantViolation(
        "counts S,E,Z,R = $((l.S, l.E, l.Z, l.R)) but the lattice holds $((nS, nE, nZ, nR))"))
    check_counters(model)
    return nothing
end

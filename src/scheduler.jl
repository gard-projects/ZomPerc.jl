# Purpose: decides which event happens next and when. Each agent has one
# clock; when a neighbour changes a zombie's rate, its clock is rescaled so every run is
# an exact sample of the continuous-time Markov chain (Next-Reaction method).
#
# Next-Reaction scheduling inside Agents.jl's EventQueueABM (decision D1).
#
# Every agent owns one clock: `agent.rate` is its current total rate and
# `agent.t_next` the absolute time of its one valid queue entry (`Inf` when parked,
# i.e. rate 0). The queue cannot cancel or update entries, so an "update" pushes a new
# entry and overwrites `t_next`; the old entry stays in the queue and is skipped when it
# comes up, because the model time then differs from the agent's `t_next`.
#
# When a zombie's rate changes from a_old to a_new because a neighbouring cell changed,
# its pending time is rescaled (Gibson & Bruck 2000):  t_new = t + (a_old/a_new)(t_old − t).
# A fresh exponential is drawn only for the agent whose event just fired, a new agent,
# and a parked zombie that becomes active again.

"""
    fire!(agent, model)

The action of the single `AgentEvent` (D1). Skips out-of-date queue entries; otherwise
performs the agent's event: an exposed agent converts; a zombie bites, is killed or
moves with probabilities β|N_S|/a, κ|N_S|/a, µ·1{N_R ≠ ∅}/a, with a uniformly chosen
target (spec §4). Then reschedules exactly the agents of A4 Table 3.
"""
function fire!(agent::Individual, model)
    t = abmtime(model)
    lat = abmproperties(model)
    if t != agent.t_next
        lat.n_stale += 1
        return nothing
    end
    t >= lat.t_last || throw(InvariantViolation(
        "time went backwards: event at t = $t after an event at t = $(lat.t_last)"))
    lat.t_last = t
    agent.t_next = Inf                  # this entry is used up
    if agent.mode == Exposed
        fire_conversion!(model, agent, t)
    else
        fire_zombie!(model, agent, t)
    end
    lat.debug_checks && check_rates(model)
    return nothing
end

# An exposed agent converts and gets a new clock at its zombie rate.
function fire_conversion!(model, agent::Individual, t)
    lat = abmproperties(model)
    lat.record_latent && push!(lat.latent, (agent.t_created, t))
    convert!(model, agent)
    record_event!(model, EventRecord(t, ConversionEvent, agent.id, agent.pos, agent.pos))
    # A conversion leaves M(y) = O, so no neighbour is affected (A4 Table 3).
    schedule_fresh!(model, agent, zombie_rate(model, agent.pos))
    return nothing
end

# A zombie's clock rang: choose bite, kill or move by their rates, apply it and update the affected clocks.
function fire_zombie!(model, zombie::Individual, t)
    p = abmproperties(model).params
    rng = abmrng(model)
    x = zombie.pos
    nS = count_neighbours(model, x, Susceptible)
    nR = count_neighbours(model, x, Removed)
    a = (p.β + p.κ) * nS + (nR > 0 ? p.μ : 0.0)
    # The stored rate must equal the rate implied by the neighbourhood; if not, the
    # affected-agents logic below missed a change and the run is not exact.
    zombie.rate == a || throw(InvariantViolation(
        "zombie $(zombie.id) at $x fired with stored rate $(zombie.rate), " *
        "but its neighbourhood gives $a"))
    u = rand(rng) * a
    if u < p.β * nS # bite event
        y = nth_neighbour(model, x, Susceptible, rand(rng, 1:nS))
        exposed = bite!(model, zombie, y)
        record_event!(model, EventRecord(t, BiteEvent, zombie.id, x, y))
        schedule_fresh!(model, exposed, p.ν)
        schedule_fresh!(model, zombie, zombie_rate(model, x))
        reschedule_zombies_around!(model, y, zombie.id)   # one susceptible neighbour fewer
    elseif u < (p.β + p.κ) * nS # kill event
        y = nth_neighbour(model, x, Susceptible, rand(rng, 1:nS))
        id = zombie.id
        kill!(model, zombie, y)
        record_event!(model, EventRecord(t, KillEvent, id, x, y))
        reschedule_zombies_around!(model, x, id)          # one vacant neighbour more
    else # move event
        y = nth_neighbour(model, x, Removed, rand(rng, 1:nR))
        move!(model, zombie, y)
        record_event!(model, EventRecord(t, MoveEvent, zombie.id, x, y))
        schedule_fresh!(model, zombie, zombie_rate(model, y))
        reschedule_zombies_around!(model, x, zombie.id)   # gain a vacant neighbour
        reschedule_zombies_around!(model, y, zombie.id)   # lose a vacant neighbour
    end
    return nothing
end

"""
    schedule_fresh!(model, agent, rate)

Give the agent a new clock with a fresh exponential waiting time at `rate`, or park it
(`rate = 0`, `t_next = Inf`, no queue entry) when the rate is zero (Blocked).
"""
function schedule_fresh!(model, agent::Individual, rate::Float64)
    agent.rate = rate
    if rate == 0.0
        agent.t_next = Inf
        return nothing
    end
    push_entry!(model, agent, abmtime(model) + randexp(abmrng(model)) / rate)
    return nothing
end

"""
    reschedule!(model, zombie)

Update a zombie whose neighbourhood changed by another agent's event (A4 Table 3):
unchanged rate → nothing; new rate 0 → park; parked → fresh draw; otherwise rescale
the pending time by a_old/a_new (Gibson–Bruck).
"""
function reschedule!(model, zombie::Individual)
    a_new = zombie_rate(model, zombie.pos)
    a_old = zombie.rate
    a_new == a_old && return nothing
    if a_new == 0.0
        zombie.rate = 0.0
        zombie.t_next = Inf             # its queue entry becomes out of date
    elseif a_old == 0.0
        schedule_fresh!(model, zombie, a_new)
    else
        t = abmtime(model)
        zombie.rate = a_new
        push_entry!(model, zombie, t + (a_old / a_new) * (zombie.t_next - t))
    end
    return nothing
end

# Zombies on the four neighbours of `pos`, except the acting agent `exclude`.
function reschedule_zombies_around!(model, pos::NTuple{2, Int}, exclude::Int)
    for y in neighbours(model, pos)
        id = id_in_position(y, model)
        (id == 0 || id == exclude) && continue
        other = model[id]
        other.mode == Zombie && reschedule!(model, other)
    end
    return nothing
end

# Store the absolute time on the agent and push the same Float64 into the queue, so the
# staleness test in `fire!` is an exact comparison. (`add_event!` would recompute the
# time as Δt + now, which need not round to the same value.)
function push_entry!(model, agent::Individual, t_abs::Float64)
    agent.t_next = t_abs
    push!(abmqueue(model), (agent.id, 1) => t_abs)
    return nothing
end

# The one event type given to EventQueueABM: every queue entry calls fire!.
const EVENTS = (AgentEvent(action! = fire!, types = Individual),)

# --- event records (D6) ---------------------------------------------------------------

# Stores an event in the recent-events ring buffer and, if enabled, in the full trace.
function record_event!(model, rec::EventRecord)
    lat = abmproperties(model)
    lat.n_recorded += 1
    lat.recent[mod1(lat.n_recorded, RECENT_EVENTS)] = rec
    lat.record_trace && push!(lat.trace, rec)
    return nothing
end

"""
    recent_events(model) -> Vector{EventRecord}

The last (up to 50) real events, oldest first; written to `errors.log` when a sweep
aborts (D6).
"""
function recent_events(model)
    lat = abmproperties(model)
    n = min(lat.n_recorded, RECENT_EVENTS)
    return [lat.recent[mod1(lat.n_recorded - n + i, RECENT_EVENTS)] for i in 1:n]
end

"""
    check_rates(model)

Every agent's stored clock agrees with its neighbourhood (OCL `RateExposed`,
`RateZombie`, `Pending` in REPORT_NOTES §1): `rate` equals the current rate,
`t_next` is finite and ≥ t when the rate is positive and `Inf` when it is zero.
"""
function check_rates(model)
    t = abmtime(model)
    for a in allagents(model)
        r = agent_rate(model, a)
        a.rate == r || throw(InvariantViolation(
            "agent $(a.id) at $(a.pos) stores rate $(a.rate), but its rate is $r"))
        ok = r > 0 ? (isfinite(a.t_next) && a.t_next >= t) : a.t_next == Inf
        ok || throw(InvariantViolation(
            "agent $(a.id) has rate $r but pending time $(a.t_next) at t = $t"))
    end
    return nothing
end

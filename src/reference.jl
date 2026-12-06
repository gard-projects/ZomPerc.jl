# Purpose: a second, deliberately simple simulator of the same model
# (Gillespie direct method), written independently of the main engine. It is only used to
# check that the main engine gives the same statistics.
#
# Independent reference simulator (decision D35): a deliberately simple Gillespie
# direct method for the same model, used only to cross-check the D1 engine.
#
# It shares no simulation code with the engine: own cell codes (one matrix holding
# S/E/Z/R per cell, no agents, no Agents.jl), own neighbour arithmetic, and after every
# event the list of all possible events and their rates is rebuilt from scratch by
# scanning the whole lattice — no event queue, no rescaling, no out-of-date entries.
# Slow (O(N²) per event), so only for small N.

# Own cell codes of the reference simulator: S, E, Z, R in one matrix.
const REF_S, REF_E, REF_Z, REF_R = Int8(0), Int8(1), Int8(2), Int8(3)

"""
    reference_replication(params, seed; cutoff_events = 10^7)
        -> (outcome, t_end, n_bites, n_kills, n_moves, n_conversions)

One replication with the Gillespie direct method (Gillespie et al. 2013): list every
possible event with its rate, wait Exp(Λ) with Λ the sum, pick an event with probability
rate/Λ, pick its target uniformly among the eligible neighbours. Same model and terminal
conditions as the engine (spec §4–§6), independent code.
"""
function reference_replication(p::Params, seed::Integer; cutoff_events::Int = 10^7)
    rng = Xoshiro(seed)
    N = p.N
    cells = fill(REF_S, N, N)
    cells[rand(rng, 1:N*N)] = REF_Z
    # The four periodic neighbours of (i, j).
    nbrs(i, j) = ((mod1(i - 1, N), j), (mod1(i + 1, N), j), (i, mod1(j - 1, N)), (i, mod1(j + 1, N)))
    # Number of neighbours of (i, j) with the given cell code.
    count_nb(i, j, code) = count(y -> cells[y...] == code, nbrs(i, j))
    t, bites, kills, moves, convs = 0.0, 0, 0, 0, 0
    events = Tuple{Int, Int, Symbol}[]           # (i, j, kind)
    cumrate = Float64[]
    # The result tuple for the current counters.
    result(outcome) = (outcome = outcome, t_end = t, n_bites = bites, n_kills = kills,
                       n_moves = moves, n_conversions = convs)
    while true
        count(==(REF_S), cells) == 0 && return result(:span)
        any(c -> c == REF_Z || c == REF_E, cells) || return result(:contained)
        bites + kills + moves + convs >= cutoff_events && return result(:cutoff)
        # All possible events and their rates, from scratch (spec §4–§5).
        empty!(events); empty!(cumrate)
        Λ = 0.0
        # Adds one possible event (if its rate is positive) to the event list.
        add(i, j, kind, rate) = rate > 0 && (Λ += rate; push!(events, (i, j, kind)); push!(cumrate, Λ))
        for j in 1:N, i in 1:N
            if cells[i, j] == REF_E
                add(i, j, :convert, p.ν)
            elseif cells[i, j] == REF_Z
                nS = count_nb(i, j, REF_S)
                add(i, j, :bite, p.β * nS)
                add(i, j, :kill, p.κ * nS)
                add(i, j, :move, count_nb(i, j, REF_R) > 0 ? p.μ : 0.0)
            end
        end
        Λ > 0 || error("reference simulator: Λ = 0 in a non-terminal state")
        t += randexp(rng) / Λ
        k = min(searchsortedfirst(cumrate, rand(rng) * Λ), length(events))
        i, j, kind = events[k]
        if kind == :convert
            cells[i, j] = REF_Z; convs += 1
        elseif kind == :kill
            cells[i, j] = REF_R; kills += 1
        else
            code = kind == :bite ? REF_S : REF_R
            choices = [y for y in nbrs(i, j) if cells[y...] == code]
            y = choices[rand(rng, 1:length(choices))]
            if kind == :bite
                cells[y...] = REF_E; bites += 1
            else
                cells[y...] = REF_Z; cells[i, j] = REF_R; moves += 1
            end
        end
    end
end

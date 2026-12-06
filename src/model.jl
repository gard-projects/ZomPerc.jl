# Purpose: the model state and the questions asked about it. It defines the
# lattice (state matrix, counts, event counters), builds the initial model with one zombie,
# and computes neighbours, event rates and a zombie's behavioural regime.
#
# Model state: the lattice, its neighbourhoods, rates and regimes (spec §2–§5, A4
# Tables 1, 4; A5 Fig. 2; decisions D1, D11, D17).

"""
    Lattice

The model properties of one replication (A5 Fig. 2 class `Lattice`): parameters, the
state matrix `M` (`state[i, j]`, row i, column j), a precomputed neighbour table,
the counts S, E, Z, R and the event counters (D11). Agents live in Agents.jl's
`GridSpaceSingle`; `M` marks their cells `Occupied` (D17).
"""
mutable struct Lattice
    const params::Params
    const state::Matrix{CellState}
    const neighbours::Matrix{NTuple{4, NTuple{2, Int}}}
    const debug_checks::Bool
    S::Int
    E::Int
    Z::Int
    R::Int
    n_bites::Int
    n_kills::Int
    n_moves::Int
    n_conversions::Int
    # Scheduler bookkeeping (D1, D4, D6), see scheduler.jl.
    t_last::Float64                       # time of the last real event (Invariant 3)
    n_stale::Int                          # out-of-date queue entries skipped
    const recent::Vector{EventRecord}     # ring buffer of the last RECENT_EVENTS events
    n_recorded::Int                       # real events recorded so far
    const record_trace::Bool
    const trace::Vector{EventRecord}      # full trace, only if record_trace
    # Latent periods (A4 §1, record_diagnostics): (t_created, t_conversion) per conversion.
    const record_latent::Bool
    const latent::Vector{NTuple{2, Float64}}
    # Reusable buffers of the cluster search (clusters.jl): a cell is visited in the
    # current search iff cluster_mark[i, j] == cluster_stamp, so nothing is cleared.
    const cluster_mark::Matrix{UInt32}
    cluster_stamp::UInt32
    const cluster_queue::Vector{NTuple{2, Int}}
end

# Number of recent events kept for the error log of a failed run.
const RECENT_EVENTS = 50

"""
    neighbour_table(N) -> Matrix{NTuple{4, NTuple{2, Int}}}

The four von Neumann neighbours of every cell of an N×N torus, in the order
up, down, left, right, with periodic wrap via `mod1` (spec §2). Precomputed once so that
neighbourhood queries during a run allocate nothing.
"""
function neighbour_table(N::Int)
    N >= 3 || throw(ArgumentError("N must be ≥ 3 so the four neighbours are distinct"))
    return [((mod1(i - 1, N), j), (mod1(i + 1, N), j), (i, mod1(j - 1, N)), (i, mod1(j + 1, N)))
            for i in 1:N, j in 1:N]
end

# The only allowed changes of a cell: S→O (bite), O→R (kill or move away), R→O (move in).
const LEGAL_CELL_CHANGES = ((Susceptible, Occupied), (Occupied, Removed), (Removed, Occupied))

# --- construction --------------------------------------------------------------------

# Creates the Agents.jl model with the given state matrix and no agents yet.
function empty_model(params::Params, state::Matrix{CellState}, rng::AbstractRNG,
                     debug_checks::Bool, record_trace::Bool, record_latent::Bool)
    N = params.N
    size(state) == (N, N) || throw(ArgumentError("state must be $N×$N"))
    recent = Vector{EventRecord}(undef, RECENT_EVENTS)
    lattice = Lattice(params, state, neighbour_table(N), debug_checks,
                      count(==(Susceptible), state), 0, 0, count(==(Removed), state),
                      0, 0, 0, 0,
                      0.0, 0, recent, 0, record_trace, EventRecord[],
                      record_latent, NTuple{2, Float64}[],
                      zeros(UInt32, N, N), UInt32(0), NTuple{2, Int}[])
    space = GridSpaceSingle((N, N); periodic = true, metric = :manhattan)
    # Automatic event generation is off: the D1 scheduler places every event itself.
    return EventQueueABM(Individual, EVENTS, space; properties = lattice, rng,
                         autogenerate_on_add = false, autogenerate_after_action = false)
end

"""
    new_model(params, seed; debug_checks = false, record_trace = false)

The initial state of a replication (A5 Fig. 1, OCL `Initial`): one zombie at a cell drawn
uniformly from the N² cells with the replication's own `Xoshiro(seed)`, every other
cell susceptible, t = 0.
"""
function new_model(params::Params, seed::Integer; debug_checks::Bool = false,
                   record_trace::Bool = false, record_latent::Bool = false)
    N = params.N
    model = empty_model(params, fill(Susceptible, N, N), Xoshiro(seed), debug_checks,
                        record_trace, record_latent)
    pos = Tuple(CartesianIndices((N, N))[rand(abmrng(model), 1:N * N)])
    lat = abmproperties(model)
    set_cell!(model, pos, Susceptible, Occupied)
    lat.S -= 1
    lat.Z += 1
    zombie = add_agent!(pos, model, Zombie, Inf, 0.0, 0.0)
    zombie.rate = agent_rate(model, zombie)
    check_consistency(model)
    return model
end

"""
    model_from_state(params, state, agents; seed = 0, debug_checks = false, kwargs...)

Test-only constructor for an arbitrary state, e.g. the A5 object diagrams (Figs. 3, 4)
or the all-vacant lattice of the MSD check (spec §9.2 item 4). `agents` is a list of
`(position, mode)` pairs; their cells must be `Occupied` in `state`. Event counters
default to the values implied by the state (`n_kills = R`, `n_bites = N² − 1 − S`,
`n_conversions = n_bites − E`), so the counter invariants hold; they can be overridden
by keyword (`n_moves = 0` by default). Checks the `Consistency` invariant but not the
OCL `Initial` invariant.
"""
function model_from_state(params::Params, state::AbstractMatrix{CellState},
                          agents::AbstractVector; seed::Integer = 0,
                          debug_checks::Bool = false, record_trace::Bool = false,
                          record_latent::Bool = false,
                          n_bites = nothing, n_kills = nothing,
                          n_conversions = nothing, n_moves = 0)
    model = empty_model(params, Matrix{CellState}(state), Xoshiro(seed), debug_checks,
                        record_trace, record_latent)
    lat = abmproperties(model)
    for (pos, mode) in agents
        add_agent!(Tuple(pos), model, mode, Inf, 0.0, 0.0)
        mode == Zombie ? (lat.Z += 1) : (lat.E += 1)
    end
    N2 = params.N^2
    lat.n_kills = something(n_kills, lat.R)
    lat.n_bites = something(n_bites, N2 - 1 - lat.S)
    lat.n_conversions = something(n_conversions, lat.n_bites - lat.E)
    lat.n_moves = n_moves
    min(lat.n_bites, lat.n_kills, lat.n_conversions, lat.n_moves) >= 0 ||
        throw(ArgumentError("state implies negative event counts"))
    for agent in allagents(model)
        agent.rate = agent_rate(model, agent)
    end
    check_consistency(model)
    return model
end

# --- neighbourhoods, rates, regimes (A4 §2, Table 1; spec §5) ---------------------------

"""
    cell(model, pos) -> CellState

Value of the state matrix at `pos = (i, j)`.
"""
cell(model, pos::NTuple{2, Int}) = abmproperties(model).state[pos...]

"""
    neighbours(model, pos) -> NTuple{4, NTuple{2, Int}}

The four von Neumann neighbours of `pos` (up, down, left, right; periodic).
"""
neighbours(model, pos::NTuple{2, Int}) = abmproperties(model).neighbours[pos...]

"""
    count_neighbours(model, pos, s::CellState) -> Int

Number of neighbours of `pos` whose cell is `s`, e.g. |N_S(x)| for `s = Susceptible`
and |N_R(x)| for `s = Removed`.
"""
function count_neighbours(model, pos::NTuple{2, Int}, s::CellState)
    state = abmproperties(model).state
    n = 0
    for y in neighbours(model, pos)
        n += state[y...] == s
    end
    return n
end

"""
    nth_neighbour(model, pos, s::CellState, k) -> NTuple{2, Int}

The k-th neighbour of `pos` (in up, down, left, right order) whose cell is `s`. With k
drawn uniformly from 1:count_neighbours(model, pos, s), this picks the target of a
bite, kill or move uniformly without allocating (spec §4).
"""
function nth_neighbour(model, pos::NTuple{2, Int}, s::CellState, k::Integer)
    state = abmproperties(model).state
    for y in neighbours(model, pos)
        if state[y...] == s
            k -= 1
            k == 0 && return y
        end
    end
    throw(ArgumentError("cell $pos has fewer than the requested neighbours in state $s"))
end

"""
    Regime

Behavioural regime of a zombie (A4 Table 1): `EngagedMobile` (|N_S| > 0, |N_R| > 0),
`Engaged` (|N_S| > 0, |N_R| = 0), `Roaming` (|N_S| = 0, |N_R| > 0), `Blocked` (both 0).
"""
@enum Regime::UInt8 EngagedMobile Engaged Roaming Blocked

"""
    regime(model, zombie) -> Regime

The behavioural regime of a zombie (A4 Table 1).
"""
function regime(model, agent::Individual)
    agent.mode == Zombie ||
        throw(InvariantViolation("regime of agent $(agent.id) requested, but it is exposed"))
    nS = count_neighbours(model, agent.pos, Susceptible)
    nR = count_neighbours(model, agent.pos, Removed)
    return nS > 0 ? (nR > 0 ? EngagedMobile : Engaged) : (nR > 0 ? Roaming : Blocked)
end

"""
    zombie_rate(model, pos) -> Float64

Total event rate of a zombie at `pos`: a(x) = (β+κ)|N_S(x)| + µ·1{N_R(x) ≠ ∅}
(spec §5). Zero means Blocked.
"""
function zombie_rate(model, pos::NTuple{2, Int})
    p = abmproperties(model).params
    nS = count_neighbours(model, pos, Susceptible)
    nR = count_neighbours(model, pos, Removed)
    return (p.β + p.κ) * nS + (nR > 0 ? p.μ : 0.0)
end

"""
    agent_rate(model, agent) -> Float64

Current total event rate of an agent: ν for an exposed agent, a(x) for a zombie.
"""
agent_rate(model, agent::Individual) =
    agent.mode == Exposed ? abmproperties(model).params.ν : zombie_rate(model, agent.pos)

"""
    total_rate(model) -> Float64

Λ = Σ over agents of their current rate (spec §5, A4 §3.1), computed from scratch from
the neighbourhoods (not from the stored `rate` fields).
"""
total_rate(model) = sum((agent_rate(model, a) for a in allagents(model)); init = 0.0)

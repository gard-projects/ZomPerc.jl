# Purpose: the basic building blocks used everywhere else: the cell states S/R/O,
# the agent modes E/Z, the parameter set, the two error types, the event record and the
# single agent type `Individual`.
#
# Core types of the model (spec §3, A5 Fig. 2, decisions D11, D16).

"""
    CellState

Value of one cell of the state matrix `M` (spec §3): `Susceptible` (S), `Removed`
(R, a vacant cell) or `Occupied` (O, holds an exposed or zombie agent; the matrix does
not record which).
"""
@enum CellState::UInt8 Susceptible Removed Occupied

"""
    Mode

Behavioural mode of an agent (spec §3): `Exposed` (E) or `Zombie` (Z).
"""
@enum Mode::UInt8 Exposed Zombie

"""
    InvariantViolation(msg)

Thrown when a model invariant or an event precondition is violated (spec §7). It
signals a bug, never a rare model outcome, and stops the run (D6: a sweep is aborted).
"""
struct InvariantViolation <: Exception
    msg::String
end
# How an InvariantViolation is printed.
Base.showerror(io::IO, e::InvariantViolation) = print(io, "InvariantViolation: ", e.msg)

"""
    ConfigError(msg)

Thrown when a configuration is missing a field or has an invalid value (spec §7
Level 1, A3 §3.2 "integrity"). The model refuses to run.
"""
struct ConfigError <: Exception
    msg::String
end
# How a ConfigError is printed.
Base.showerror(io::IO, e::ConfigError) = print(io, "ConfigError: ", e.msg)

"""
    Params(β, α, μ, ν, N)

Model parameters of one replication (A4 Table 4). The kill rate is derived as
κ = α·β (D16); α is stored as given. All rates must be positive and N ≥ 3
(spec §7 Level 1); otherwise a `ConfigError` is thrown, so every `Params` value that
exists is valid.
"""
struct Params
    β::Float64
    κ::Float64
    μ::Float64
    ν::Float64
    α::Float64
    N::Int
    function Params(β::Real, α::Real, μ::Real, ν::Real, N::Integer)
        for (name, v) in (("beta", β), ("alpha", α), ("mu", μ), ("nu", ν))
            (isfinite(v) && v > 0) ||
                throw(ConfigError("$name must be a finite number > 0, got $v"))
        end
        N >= 3 || throw(ConfigError("N must be an integer ≥ 3, got $N"))
        return new(Float64(β), Float64(α) * Float64(β), Float64(μ), Float64(ν),
                   Float64(α), Int(N))
    end
end

"""
    EventKind

The four event types (spec §4 Table 2): `BiteEvent`, `KillEvent`, `MoveEvent`,
`ConversionEvent`.
"""
@enum EventKind::UInt8 BiteEvent KillEvent MoveEvent ConversionEvent

"""
    EventRecord(t, kind, agent, x, y)

One real event in the event trace: time, type, id of the acting agent, its cell x and
the target cell y (for a conversion y = x). Used for reproducibility checks and for the
last-events log of a failed run (D6).
"""
struct EventRecord
    t::Float64
    kind::EventKind
    agent::Int
    x::NTuple{2, Int}
    y::NTuple{2, Int}
end

"""
    Individual

The single agent type (A4 §2, D11): an exposed or zombie individual on the lattice.
`id` and `pos = (i, j)` (row, column) come from `GridAgent{2}`. Implementation
attributes: `t_next` is the absolute time of the agent's one valid pending event
(`Inf` when parked), `rate` is the rate that event was drawn or rescaled with (D1),
`t_created` is the bite time (0 for the initial zombie).
"""
@agent struct Individual(GridAgent{2})
    mode::Mode
    t_next::Float64
    rate::Float64
    t_created::Float64
end

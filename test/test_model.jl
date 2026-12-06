# Purpose: tests of the model state: neighbours, rates, regimes and the
# initial state, using the small object diagrams of Assignment 5 as fixtures.

# A5 fixture parameters: β = 1.0, κ = 0.5 (α = 0.5), µ = 25.0, ν = 1.0, N = 3.
const FIX = Params(1.0, 0.5, 25.0, 1.0, 3)

# Build a state matrix from rows of letters, e.g. "RSS".
function state_from(rows::AbstractString...)
    letter = Dict('S' => Susceptible, 'R' => Removed, 'O' => Occupied)
    return permutedims(reduce(hcat, [[letter[c] for c in r] for r in rows]))
end

# State matrices of the Assignment 5 object diagrams (Figs. 1, 3, 4).
const FIG1_STATE = state_from("SSS", "SOS", "SSS")
const FIG3_STATE = state_from("SRS", "SRS", "SSS")
const FIG4_STATE = state_from("ROO", "OOO", "OOR")
const FIG4_AGENTS = [((1, 2), Zombie), ((1, 3), Zombie), ((2, 1), Zombie),
                     ((2, 2), Zombie), ((2, 3), Zombie), ((3, 1), Zombie),
                     ((3, 2), Exposed)]

# Models of Figs. 1 and 4.
fig1() = model_from_state(FIX, FIG1_STATE, [((2, 2), Zombie)])
fig4() = model_from_state(FIX, FIG4_STATE, FIG4_AGENTS)
# The agent standing on cell pos.
agent_at(model, pos) = model[id_in_position(pos, model)]

@testset "model" begin
    @testset "neighbour table = Agents.jl nearby_positions (periodic, Manhattan)" begin
        for N in (3, 4, 7)
            table = neighbour_table(N)
            space_model = StandardABM(Individual,
                GridSpaceSingle((N, N); periodic = true, metric = :manhattan);
                agent_step! = (_, _) -> nothing, warn = false)
            for i in 1:N, j in 1:N
                ours = table[i, j]
                @test length(unique(ours)) == 4
                @test Set(ours) == Set(nearby_positions((i, j), space_model, 1))
            end
        end
        t = neighbour_table(3)
        @test t[1, 1] == ((3, 1), (2, 1), (1, 3), (1, 2))   # up, down, left, right
        @test t[3, 3] == ((2, 3), (1, 3), (3, 2), (3, 1))
        @test_throws ArgumentError neighbour_table(2)
    end

    @testset "fixture 1: initial state (A5 Fig. 1)" begin
        m = fig1()
        l = abmproperties(m)
        @test (l.S, l.E, l.Z, l.R) == (8, 0, 1, 0)
        @test total_rate(m) == 6.0
        z = agent_at(m, (2, 2))
        @test z.mode == Zombie && regime(m, z) == Engaged
        @test z.rate == 6.0                      # D11: rate = (β+κ)·4
        @test !is_spanning(m) && !is_contained(m)
    end

    @testset "new_model: OCL Initial, seeded position" begin
        p = Params(1.0, 0.5, 25.0, 1.0, 20)
        m = new_model(p, 42)
        l = abmproperties(m)
        @test (l.S, l.E, l.Z, l.R) == (399, 0, 1, 0)
        @test nagents(m) == 1 && abmtime(m) == 0.0
        z = only(allagents(m))
        @test z.mode == Zombie && z.t_created == 0.0 && z.t_next == Inf
        @test total_rate(m) == 6.0               # four susceptible neighbours
        @test only(allagents(new_model(p, 42))).pos == z.pos    # same seed, same cell
        positions = Set(only(allagents(new_model(p, s))).pos for s in 1:50)
        @test length(positions) > 30             # different seeds spread over cells
        @test (l.n_bites, l.n_kills, l.n_moves, l.n_conversions) == (0, 0, 0, 0)
    end

    @testset "fixture 3: contained (A5 Fig. 3)" begin
        m = model_from_state(FIX, FIG3_STATE, [])
        l = abmproperties(m)
        @test (l.S, l.E, l.Z, l.R) == (7, 0, 0, 2)
        @test total_rate(m) == 0.0
        @test is_contained(m) && !is_spanning(m)
        @test (l.n_bites, l.n_conversions, l.n_kills) == (1, 1, 2)   # diagram updates
    end

    @testset "fixture 4: spanning (A5 Fig. 4)" begin
        m = fig4()
        l = abmproperties(m)
        @test (l.S, l.E, l.Z, l.R) == (0, 1, 6, 2)
        @test total_rate(m) == 126.0             # 5 movers · µ + ν
        @test is_spanning(m) && !is_contained(m)
        @test regime(m, agent_at(m, (2, 2))) == Blocked
        for pos in ((1, 2), (1, 3), (2, 1), (2, 3), (3, 1))
            @test regime(m, agent_at(m, pos)) == Roaming
            @test agent_at(m, pos).rate == 25.0
        end
        @test agent_at(m, (2, 2)).rate == 0.0
        @test agent_at(m, (3, 2)).rate == 1.0    # exposed: ν
        @test_throws InvariantViolation regime(m, agent_at(m, (3, 2)))
        @test (l.n_bites, l.n_conversions, l.n_kills) == (8, 7, 2)   # diagram updates
    end

    @testset "regime classification (A4 Table 1)" begin
        # Zombie at (2,2) with chosen neighbourhoods; (1,2) up, (3,2) down, (2,1) left, (2,3) right.
        cases = [("SSS", "SOS", "SSS") => Engaged,
                 ("SRS", "SOS", "SSS") => EngagedMobile,
                 ("SRS", "ROR", "SRS") => Roaming,
                 ("SOS", "OOO", "SOS") => Blocked]
        for (rows, expected) in cases
            st = state_from(rows...)
            agents = [(Tuple(c), Zombie) for c in findall(==(Occupied), st)]
            m = model_from_state(FIX, st, agents)
            @test regime(m, agent_at(m, (2, 2))) == expected
        end
        m = model_from_state(FIX, state_from("SRS", "SOS", "SSS"), [((2, 2), Zombie)])
        @test zombie_rate(m, (2, 2)) == 1.5 * 3 + 25.0
        @test count_neighbours(m, (2, 2), Susceptible) == 3
        @test count_neighbours(m, (2, 2), Removed) == 1
        @test nth_neighbour(m, (2, 2), Susceptible, 1) == (3, 2)   # down, left, right
        @test nth_neighbour(m, (2, 2), Susceptible, 3) == (2, 3)
        @test nth_neighbour(m, (2, 2), Removed, 1) == (1, 2)
        @test_throws ArgumentError nth_neighbour(m, (2, 2), Removed, 2)
    end

    @testset "model_from_state rejects inconsistent states" begin
        # Occupied cell without agent, agent on a non-occupied cell.
        @test_throws InvariantViolation model_from_state(FIX, FIG1_STATE, [])
        @test_throws InvariantViolation model_from_state(FIX, FIG3_STATE, [((1, 1), Zombie)])
        @test_throws ArgumentError model_from_state(FIX, fill(Susceptible, 3, 3), [])
        @test_throws ArgumentError model_from_state(FIX, fill(Susceptible, 4, 4), [])
    end
end

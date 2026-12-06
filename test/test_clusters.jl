# Purpose: tests of the cluster search on small hand-drawn lattices.

@testset "clusters (spec §8)" begin
    # Small helper: N×N lattice from rows of letters; Z and E are agents (cells O).
    function lattice_from(rows::AbstractString...)
        N = length(rows)
        st = fill(Susceptible, N, N)
        agents = Tuple{NTuple{2, Int}, Mode}[]
        for (i, r) in enumerate(rows), (j, c) in enumerate(r)
            c == 'R' && (st[i, j] = Removed)
            if c in ('Z', 'E')
                st[i, j] = Occupied
                push!(agents, ((i, j), c == 'Z' ? Zombie : Exposed))
            end
        end
        p = Params(1.0, 0.5, 1.0, 1.0, N)
        nE = count(a -> a[2] == Exposed, agents)
        return model_from_state(p, st, agents; n_bites = N^2 - 1 - count(==(Susceptible), st),
                                n_kills = count(==(Removed), st),
                                n_conversions = N^2 - 1 - count(==(Susceptible), st) - nE)
    end

    @test cluster_sizes(fig4()) == [7]                                  # A5 Fig. 4
    @test cluster_sizes(fig1()) == Int[]                                # single zombie: size 1
    @test cluster_sizes(model_from_state(FIX, FIG3_STATE, [])) == Int[] # no agents
    @test cluster_sizes(lattice_from("ZSSSS", "SSSSS", "SSSSS", "SSSSS", "ZSSSS")) == [2]   # wraps
    @test cluster_sizes(lattice_from("EESSR", "SSSSS", "SSSSS", "SSSSS", "SSSSS")) == Int[] # no zombie (biter killed: R)
    @test cluster_sizes(lattice_from("EZSSS", "SSSSS", "SSSSS", "SSSSS", "SSSSS")) == [2]
    @test cluster_sizes(lattice_from("ZRZSS", "SSSSS", "SSSSS", "SSSSS", "SSSSS")) == Int[] # R is no member
    @test cluster_sizes(lattice_from("ZZZSS", "SSSSS", "SSSZS", "SSSES", "SSSSS")) == [3, 2]
    # Repeated searches agree, also across the marker wrap-around.
    m = lattice_from("ZZZSS", "SSSSS", "SSSZS", "SSSES", "SSSSS")
    @test cluster_sizes(m) == cluster_sizes(m)
    abmproperties(m).cluster_stamp = typemax(UInt32) - 1
    @test cluster_sizes(m) == [3, 2] && cluster_sizes(m) == [3, 2]
end

@testset "recording: snapshots, clusters, latent periods (D3, D14, D18)" begin
    p = Params(1.0, 0.3, 1.0, 1.0, 20)
    seed = findfirst(s -> run_replication(p, s, RunOptions(cutoff_events = 10^7)).outcome == :span, 1:50)
    τ = 0.5
    opts = RunOptions(cutoff_events = 10^7, snapshot_interval = τ, capture_snapshots = true,
                      record_diagnostics = true)
    r = run_replication(p, seed, opts; trace = true, series = true)
    s = r.series
    n = length(s.t)
    @test s.t[1:end-1] == (0:n-2) .* τ          # exact multiples of τ (A4 §3.1)
    @test last(s.t) == r.t_end                  # plus the final state
    @test length(s.frames) == n
    # Each snapshot shows the state left by the events before its time.
    N2 = p.N^2
    for k in 1:n-1
        before = filter(e -> e.t < s.t[k], r.trace)
        bites = count(e -> e.kind == BiteEvent, before)
        kills = count(e -> e.kind == KillEvent, before)
        convs = count(e -> e.kind == ConversionEvent, before)
        @test (s.S[k], s.E[k], s.Z[k], s.R[k]) ==
              (N2 - 1 - bites, bites - convs, 1 + convs - kills, kills)
        f = s.frames[k]
        @test (count(==(0x00), f), count(==(0x01), f), count(==(0x02), f), count(==(0x03), f)) ==
              (s.S[k], s.E[k], s.Z[k], s.R[k])
    end
    @test r.max_cluster == maximum(s.max_cluster)
    @test length(s.cluster_size) == sum(s.n_clusters)
    # Latent periods: one per conversion, each ≥ 0.
    @test length(r.latent) == r.n_conversions
    @test all(((a, b),) -> b >= a, r.latent)
    # Capturing changes nothing about the run (D18): same seed, flag off, no series.
    r0 = run_replication(p, seed, RunOptions(cutoff_events = 10^7, snapshot_interval = τ))
    @test (r0.outcome, r0.t_end, n_events(r0), r0.max_cluster) ==
          (r.outcome, r.t_end, n_events(r), r.max_cluster)
    # Sweep-style sampling every K events: finer sampling can only find larger maxima,
    # and never changes the run.
    rK1 = run_replication(p, seed, RunOptions(cutoff_events = 10^7, cluster_interval = 1))
    rKbig = run_replication(p, seed, RunOptions(cutoff_events = 10^7, cluster_interval = 10^6))
    @test (rK1.outcome, rK1.t_end, n_events(rK1)) == (r.outcome, r.t_end, n_events(r))
    @test rK1.max_cluster >= r.max_cluster && rK1.max_cluster >= rKbig.max_cluster
    # The origin is the initial zombie's cell.
    @test r.origin == only(allagents(new_model(p, seed))).pos
end

@testset "centred view (D31)" begin
    f = zeros(UInt8, 5, 5)
    f[1, 1] = 0x02
    c = ZomPerc.centred(f, (1, 1))
    @test c[3, 3] == 0x02 && count(==(0x02), c) == 1
    g = rand(UInt8(0):UInt8(3), 6, 6)
    @test sort(vec(ZomPerc.centred(g, (2, 5)))) == sort(vec(g))   # only a shift
    @test ZomPerc.centred(g, (4, 4)) == g                            # already centred (6 ÷ 2 + 1 = 4)
end

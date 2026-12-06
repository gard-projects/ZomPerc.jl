# Purpose: measures the clusters of exposed and zombie cells (connected groups
# that contain at least one zombie), used for the largest-cluster statistics.
#
# Clusters (spec §8, A2 §1 Definition (Cluster), decision D3).
#
# A cluster is a connected component, under von Neumann adjacency with periodic wrap, of
# cells holding agents (exposed or zombie), containing at least one zombie, with at
# least two cells. Removed (R) cells are not members. The search starts only from
# agent cells, so its cost is O(E + Z) rather than O(N²). It reads the model and never
# draws random numbers, so measuring clusters cannot change a run (D18).

"""
    cluster_sizes(model) -> Vector{Int}

Sizes of all clusters in the current state, largest first (spec §8). Empty if there is
no cluster (e.g. a single zombie, or only exposed agents).
"""
function cluster_sizes(model)
    lat = abmproperties(model)
    mark, queue = lat.cluster_mark, lat.cluster_queue
    lat.cluster_stamp += one(UInt32)
    if lat.cluster_stamp == typemax(UInt32)      # wrap-around after 4·10⁹ searches
        fill!(mark, zero(UInt32))
        lat.cluster_stamp = one(UInt32)
    end
    stamp = lat.cluster_stamp
    sizes = Int[]
    for agent in allagents(model)
        start = agent.pos
        mark[start...] == stamp && continue      # already in a found component
        mark[start...] = stamp
        empty!(queue)
        push!(queue, start)
        size, has_zombie, head = 0, false, 1
        while head <= length(queue)              # breadth-first search
            pos = queue[head]
            head += 1
            size += 1
            has_zombie |= model[id_in_position(pos, model)].mode == Zombie
            for y in neighbours(model, pos)
                if lat.state[y...] == Occupied && mark[y...] != stamp
                    mark[y...] = stamp
                    push!(queue, y)
                end
            end
        end
        (has_zombie && size >= 2) && push!(sizes, size)
    end
    return sort!(sizes; rev = true)
end

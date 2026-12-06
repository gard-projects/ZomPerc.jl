# Purpose: the questions "has the outbreak spanned?" and "is it contained?",
# and the current S, E, Z, R counts.
#
# Quantities read off the model state (spec §6, A5 OCL `spanning` / `contained`).
# Cluster sizes (spec §8, D3) are added in Phase 4.

"""
    is_spanning(model) -> Bool

The outbreak spans: no susceptible remains (S = 0), even if exposed agents remain and
Λ > 0 (spec §6, A5 Fig. 4).
"""
is_spanning(model) = abmproperties(model).S == 0

"""
    is_contained(model) -> Bool

The outbreak is contained: no zombie and no exposed agent remains (Z = 0 ∧ E = 0),
so Λ = 0 (spec §6, A5 Fig. 3).
"""
is_contained(model) = (l = abmproperties(model); l.Z == 0 && l.E == 0)

"""
    counts(model) -> NamedTuple

The state counts `(S, E, Z, R)`.
"""
counts(model) = (l = abmproperties(model); (S = l.S, E = l.E, Z = l.Z, R = l.R))

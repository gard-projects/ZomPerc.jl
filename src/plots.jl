# Figures (A3 §2.1, Table 1; decisions D12, D22, D23, D26). Every figure is written as
# PNG (slides) and PDF (report), except the GIF.

# D23: S white, E light red, Z intense red (same hue: the same individual before and
# after conversion), R black. Index = cell code of `frame` + 1.
const STATE_COLOURS = [colorant"#FFFFFF", colorant"#F4A3A3", colorant"#B2182B",
                       colorant"#000000"]
const STATE_LABELS = ["susceptible (S)", "exposed (E)", "zombie (Z)", "removed (R)"]
const GRID_MAX_N = 60          # D34: grid lines between cells only up to this lattice size

"""
    centred(frame, origin) -> Matrix{UInt8}

The frame shifted periodically so that cell `origin` (the initial zombie) is drawn at
the centre cell (c, c), c = N ÷ 2 + 1 (D31). A change of view only: on the torus every
cell has the same neighbourhood, so nothing about the state changes.
"""
function centred(frame::Matrix{UInt8}, origin::NTuple{2, Int})
    c = size(frame, 1) ÷ 2 + 1
    return circshift(frame, (c - origin[1], c - origin[2]))
end

function lattice_figure(f::Observable{Matrix{UInt8}}, title::Observable{String})
    N = size(f[], 1)
    c = N ÷ 2 + 1
    # Ticks show offsets from the initial zombie, which is drawn at the centre (D31).
    ticks = ([1, c, N], string.([1 - c, 0, N - c]))
    fig = Figure(size = (620, 580), fontsize = 14)
    ax = Axis(fig[1, 1]; title, aspect = DataAspect(), yreversed = true,
              xlabel = "columns from the initial zombie", ylabel = "rows from the initial zombie",
              xticks = ticks, yticks = ticks)
    # Row i of the matrix is drawn at height i (row 1 at the top), column j at x = j.
    heatmap!(ax, 1:N, 1:N, @lift(permutedims($f));
             colormap = cgrad(STATE_COLOURS, 4; categorical = true),
             colorrange = (-0.5, 3.5))
    if N <= GRID_MAX_N             # cell borders lie at half-integers (D34)
        vlines!(ax, 0.5:1:N+0.5; color = colorant"#D9D9D9", linewidth = 0.5)
        hlines!(ax, 0.5:1:N+0.5; color = colorant"#D9D9D9", linewidth = 0.5)
    end
    Legend(fig[1, 2],
           [PolyElement(color = c, strokecolor = :grey60, strokewidth = 1)
            for c in STATE_COLOURS], STATE_LABELS; framevisible = false)
    Label(fig[2, 1:2], "View centred on the cell of the initial zombie (periodic lattice).";
          fontsize = 11, color = :grey40)
    return fig
end

frame_title(label, t) = string(label, "    t = ", round(t; digits = 2))

"""
    write_gif(path, frames, times, label, origin; framerate = 15, max_frames = 300)

Animated GIF of the lattice snapshots (D12), centred on `origin` (D31), with the
current simulated time in the title. Long runs are thinned to at most `max_frames`
evenly spaced snapshots (always including the last); the CSV keeps every snapshot.
"""
function write_gif(path, frames::Vector{Matrix{UInt8}}, times, label,
                   origin::NTuple{2, Int}; framerate = 15, max_frames = 300)
    stride = cld(length(frames), max_frames)
    picks = unique([collect(1:stride:length(frames)); length(frames)])
    f = Observable(centred(frames[1], origin))
    title = Observable(frame_title(label, times[1]))
    fig = lattice_figure(f, title)
    record(fig, path, picks; framerate) do k
        f[] = centred(frames[k], origin)
        title[] = frame_title(label, times[k])
    end
    return path
end

"""
    write_stills(dir, frames, times, label, origin)

The first, middle and last snapshot as `still_first`, `still_middle`, `still_last`
(PNG and PDF), D22, centred on `origin` (D31).
"""
function write_stills(dir, frames::Vector{Matrix{UInt8}}, times, label,
                      origin::NTuple{2, Int})
    picks = (first = 1, middle = cld(length(frames), 2), last = length(frames))
    for (name, k) in pairs(picks)
        fig = lattice_figure(Observable(centred(frames[k], origin)),
                             Observable(frame_title(label, times[k])))
        for ext in ("png", "pdf")
            save(joinpath(dir, "still_$(name).$(ext)"), fig)
        end
    end
    return nothing
end

"""
    plot_state_counts(dir, s::Series, label)

Counts S, E, Z, R over simulated time (A3 §1.4, Table 1) as `state_counts.png/.pdf`.
"""
function plot_state_counts(dir, s::Series, label)
    fig = Figure(size = (700, 420), fontsize = 14)
    ax = Axis(fig[1, 1]; title = label, xlabel = "simulated time t", ylabel = "count")
    for (v, c, name) in zip((s.S, s.E, s.Z, s.R), STATE_COLOURS, STATE_LABELS)
        # White would be invisible on a white background: draw S in grey.
        stairs!(ax, s.t, v; step = :post, label = name,
                color = c == colorant"#FFFFFF" ? colorant"#7F7F7F" : c, linewidth = 2)
    end
    axislegend(ax; position = :lc)
    for ext in ("png", "pdf")
        save(joinpath(dir, "state_counts.$(ext)"), fig)
    end
    return nothing
end

"""
    plot_span_probability(path_base, α, p̂, se; α_c = nothing, title = "")

p̂(α) with ±1 SE bars, the early-extinction prediction 1 − α (dashed, D26) and, if
given, a vertical line at the estimated α_c. Writes `path_base.png` and `.pdf`.
"""
function plot_span_probability(path_base, α, p̂, se; α_c = nothing, title = "")
    fig = Figure(size = (700, 460), fontsize = 14)
    ax = Axis(fig[1, 1]; title, xlabel = "inverse virulence α = κ/β",
              ylabel = "spanning probability p̂(α)", limits = (nothing, (-0.02, 1.02)))
    αs = range(0, max(1.0, maximum(α)); length = 200)
    lines!(ax, αs, max.(0, 1 .- αs); linestyle = :dash, color = :grey40,
           label = "1 − α: early extinction (Alemi et al. Eq. 33)")
    errorbars!(ax, α, p̂, se; whiskerwidth = 6, color = :black)
    scatter!(ax, α, p̂; color = :black, label = "simulation (±1 SE)")
    if α_c !== nothing
        vlines!(ax, [α_c]; color = colorant"#B2182B",
                label = "α_c ≈ $(round(α_c; digits = 3)) (p̂ = 0.5)")
        hlines!(ax, [0.5]; color = :grey70, linestyle = :dot)
    end
    axislegend(ax; position = :rt)
    for ext in ("png", "pdf")
        save("$(path_base).$(ext)", fig)
    end
    return nothing
end

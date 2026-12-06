# Purpose: all figures and animations: lattice pictures, GIFs and MP4s, stills,
# state-count plots and the analysis figures of a sweep.
#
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

"""
    lattice_figure(f, title; report = false) -> Figure

The lattice view of the state codes in `f` (D23, D31, D34). The default has legend,
axis labels and footnote, and is used by the GIFs and animations. `report = true` (D74,
D76) draws only the lattice in its frame, with the cell grid lines: no title, legend,
axis labels, tick labels or footnote (the report caption and subcaptions carry colours,
centring, α, seed and t), on a square figure for a 2×2 grid of stills at half text
width.
"""
function lattice_figure(f::Observable{Matrix{UInt8}}, title::Observable{String};
                        report::Bool = false)
    N = size(f[], 1)
    c = N ÷ 2 + 1
    # Ticks show offsets from the initial zombie, which is drawn at the centre (D31).
    ticks = ([1, c, N], string.([1 - c, 0, N - c]))
    fig = report ? Figure(size = (500, 500)) : Figure(size = (620, 580), fontsize = 14)
    decorations = report ?
        (title = "", xlabel = "", ylabel = "", xticklabelsvisible = false,
         yticklabelsvisible = false, xticksvisible = false, yticksvisible = false) :
        (title, xlabel = "columns from the initial zombie",
         ylabel = "rows from the initial zombie")
    ax = Axis(fig[1, 1]; aspect = DataAspect(), yreversed = true,
              decorations..., xticks = ticks, yticks = ticks)
    # Row i of the matrix is drawn at height i (row 1 at the top), column j at x = j.
    heatmap!(ax, 1:N, 1:N, @lift(permutedims($f));
             colormap = cgrad(STATE_COLOURS, 4; categorical = true),
             colorrange = (-0.5, 3.5))
    if N <= GRID_MAX_N             # cell borders lie at half-integers (D34)
        vlines!(ax, 0.5:1:N+0.5; color = colorant"#D9D9D9", linewidth = 0.5)
        hlines!(ax, 0.5:1:N+0.5; color = colorant"#D9D9D9", linewidth = 0.5)
    end
    report && return fig
    Legend(fig[1, 2],
           [PolyElement(color = c, strokecolor = :grey60, strokewidth = 1)
            for c in STATE_COLOURS], STATE_LABELS; framevisible = false)
    Label(fig[2, 1:2], "View centred on the cell of the initial zombie (periodic lattice).";
          fontsize = 11, color = :grey40)
    return fig
end

# Title of a lattice frame: run label and simulated time.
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
    write_animation(paths, s::Series, label, origin; framerate = 15, max_frames = 300,
                    events = nothing)

The lattice (left) and the S, E, Z, R counts (right) animated in sync (D63): the count
curves are drawn up to the current snapshot on fixed axes, with a vertical line at the
current time; the last frame is held for one second. One file per path in `paths`; the extension picks the format (`.mp4` for
PowerPoint, which can pause it; `.gif`). Explore runs are thinned like `write_gif`. In
presentation mode `events` is the event trace: frame k > 1 shows the state after
`events[k-1]`, whose kind goes in the title and whose cells are outlined (D65).
"""
function write_animation(paths, s::Series, label, origin::NTuple{2, Int};
                         framerate = 15, max_frames = 300,
                         events::Union{Nothing, Vector{EventRecord}} = nothing)
    n = length(s.frames)
    # One event per frame after the first; a time cut-off adds one final frame without.
    events === nothing || length(events) in (n - 1, n - 2) || throw(ArgumentError(
        "presentation animation needs one event per frame after the first"))
    stride = events === nothing ? cld(n, max_frames) : 1
    # The final frame is held for one second, so short runs stay readable when looping.
    picks = [unique([collect(1:stride:n); n]); fill(n, framerate)]
    N = size(s.frames[1], 1)
    c = N ÷ 2 + 1

    f = Observable(centred(s.frames[1], origin))
    title = Observable("")
    fig = Figure(size = (1180, 560), fontsize = 14)
    Label(fig[0, 1:3], label; fontsize = 14, color = :grey30)
    ticks = ([1, c, N], string.([1 - c, 0, N - c]))
    ax = Axis(fig[1, 1]; title, aspect = DataAspect(), yreversed = true,
              xlabel = "columns from the initial zombie",
              ylabel = "rows from the initial zombie", xticks = ticks, yticks = ticks)
    heatmap!(ax, 1:N, 1:N, @lift(permutedims($f));
             colormap = cgrad(STATE_COLOURS, 4; categorical = true),
             colorrange = (-0.5, 3.5))
    if N <= GRID_MAX_N
        vlines!(ax, 0.5:1:N+0.5; color = colorant"#D9D9D9", linewidth = 0.5)
        hlines!(ax, 0.5:1:N+0.5; color = colorant"#D9D9D9", linewidth = 0.5)
    end
    # Cells changed by the shown event, in view coordinates (x = column, y = row).
    changed = Observable(Rect2f[])
    events === nothing || poly!(ax, changed; color = :transparent,
                                strokecolor = EVENT_OUTLINE, strokewidth = 4)

    t_max = max(last(s.t), eps())
    count_ax = Axis(fig[1, 2]; title = "state counts", xlabel = "simulated time t",
                    ylabel = "count", limits = ((0, t_max), (0, N * N)))
    upto = Observable(1)
    for (v, col, name) in zip((s.S, s.E, s.Z, s.R), STATE_COLOURS, STATE_LABELS)
        pts = @lift(Point2f.(view(s.t, 1:$upto), view(v, 1:$upto)))
        stairs!(count_ax, pts; step = :post, linewidth = 2, label = name,
                color = col == colorant"#FFFFFF" ? colorant"#7F7F7F" : col)
    end
    vlines!(count_ax, @lift([s.t[$upto]]); color = :grey50, linestyle = :dash)
    Legend(fig[1, 3],
           [PolyElement(color = col, strokecolor = :grey60, strokewidth = 1)
            for col in STATE_COLOURS], STATE_LABELS; framevisible = false)
    colsize!(fig.layout, 1, Aspect(1, 1.0))

    for path in paths
        record(fig, path, picks; framerate) do k
            f[] = centred(s.frames[k], origin)
            upto[] = k
            if events === nothing
                title[] = "t = $(round(s.t[k]; digits = 2))"
            else
                title[] = event_title(events, k, n)
                changed[] = (k == 1 || k - 1 > length(events)) ? Rect2f[] :
                    [Rect2f(x[2] - 0.5, x[1] - 0.5, 1, 1)
                     for x in unique(view_cell.((events[k-1].x, events[k-1].y), Ref(origin), N))]
            end
        end
    end
    return paths
end

const EVENT_OUTLINE = colorant"#2166AC"     # blue: distinct from white, reds and black
const EVENT_NAMES = Dict(BiteEvent => "bite", KillEvent => "kill", MoveEvent => "move",
                         ConversionEvent => "conversion")

# Title of a presentation frame: which event it shows and when.
function event_title(events, k, n)
    k == 1 && return "initial state    t = 0"
    k - 1 > length(events) && return "stopped at the cut-off"
    e = events[k-1]
    return "event $(k - 1)/$(n - 1): $(EVENT_NAMES[e.kind])    t = $(round(e.t; digits = 2))"
end

# Where lattice cell (i, j) is drawn after `centred` (D31): the same periodic shift.
function view_cell(x::NTuple{2, Int}, origin::NTuple{2, Int}, N::Int)
    c = N ÷ 2 + 1
    return (mod1(x[1] + c - origin[1], N), mod1(x[2] + c - origin[2], N))
end

"""
    write_stills(dir, frames, times, label, origin)

The first, middle and last snapshot as `still_first`, `still_middle`, `still_last`
(PNG and PDF), D22, centred on `origin` (D31). Each is written a second time as
`still_<name>_report` with `lattice_figure(...; report = true)` (D74, D76).
"""
function write_stills(dir, frames::Vector{Matrix{UInt8}}, times, label,
                      origin::NTuple{2, Int})
    picks = (first = 1, middle = cld(length(frames), 2), last = length(frames))
    for (name, k) in pairs(picks)
        f = Observable(centred(frames[k], origin))
        fig = lattice_figure(f, Observable(frame_title(label, times[k])))
        rfig = lattice_figure(f, Observable(""); report = true)
        for ext in ("png", "pdf")
            save(joinpath(dir, "still_$(name).$(ext)"), fig)
            save(joinpath(dir, "still_$(name)_report.$(ext)"), rfig)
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

# --- sweep analysis figures (D46) -------------------------------------------------------

beta_tag(β) = replace(string(β), "." => "p")        # 0.25 → "0p25" (D33: no "." in names)

# Saves a figure as PNG (slides) and PDF (report).
function save_both(path_base, fig)
    for ext in ("png", "pdf")
        save("$(path_base).$(ext)", fig)
    end
end

"""
    plot_analysis(out, df, summary, est)

The five analysis figures of D46, each as PNG and PDF in `out`:
`p_hat_beta<β>` (one per β), `alpha_c_vs_mu_over_beta`, `slope_k_vs_mu_over_beta`,
`correlates_vs_alpha`, `early_extinction`.
"""
function plot_analysis(out, df::DataFrame, summary::DataFrame, est::DataFrame)
    palette = Makie.wong_colors()
    αgrid = range(0, 1; length = 201)
    # (1) p̂(α) per β with the logistic fit, α_c band and 1 − α.
    for r in eachrow(est)
        s = summary[summary.beta .== r.beta, :]
        # Sized for half text width in the report (D76): ≈ 8.5 pt printed text.
        fig = Figure(size = (600, 520), fontsize = 23)
        lw = 2.5                                   # line width, scaled with the font
        ax = Axis(fig[1, 1]; xlabel = "inverse virulence α = κ/β",
                  ylabel = "spanning probability p̂(α)", limits = (nothing, (-0.02, 1.02)),
                  title = "β = $(r.beta), µ/β = $(round(r.mu_over_beta; sigdigits = 3)), " *
                          "N = $(first(df.N)), M = $(first(s.n)) per α")
        vspan!(ax, [r.ci_lo], [r.ci_hi]; color = (colorant"#B2182B", 0.15),
               label = "95 % CI of α_c")
        vlines!(ax, [r.alpha_c]; color = colorant"#B2182B", linewidth = lw,
                label = "α_c = $(round(r.alpha_c; digits = 3)) ± $(round(r.se; digits = 3))")
        αs = range(minimum(s.alpha), maximum(s.alpha); length = 200)
        lines!(ax, αs, 1 ./ (1 .+ exp.(r.k .* (αs .- r.alpha_c))); color = :black,
               linewidth = lw, label = "logistic fit (k = $(round(r.k; digits = 2)))")
        lines!(ax, αgrid, max.(0, 1 .- αgrid); linestyle = :dash, color = :grey50,
               linewidth = lw, label = "1 − α: early extinction (Alemi et al. Eq. 33)")
        errorbars!(ax, s.alpha, s.p_hat, s.se; whiskerwidth = 8, linewidth = lw,
                   color = :grey20)
        scatter!(ax, s.alpha, s.p_hat; color = :grey20, markersize = 11,
                 label = "simulation (±1 SE)")
        hlines!(ax, [0.5]; color = :grey80, linestyle = :dot, linewidth = lw)
        xlims!(ax, minimum(s.alpha) - 0.02, maximum(s.alpha) + 0.02)
        # The legend inside the axis hid data at this font size, so it goes below (D76).
        red = colorant"#B2182B"
        Legend(fig[2, 1],
            [[PolyElement(color = (red, 0.15)), LineElement(color = red, linewidth = lw),
              LineElement(color = :black, linewidth = lw)],
             [MarkerElement(marker = :circle, color = :grey20, markersize = 11),
              LineElement(linestyle = :dash, color = :grey50, linewidth = lw)]],
            [["95 % CI of α_c",
              "α_c = $(round(r.alpha_c; digits = 3)) ± $(round(r.se; digits = 3))",
              "logistic fit (k = $(round(r.k; digits = 2)))"],
             ["simulation (±1 SE)", "1 − α (Alemi et al. Eq. 33)"]],
            ["Estimate", "Data and prediction"];
            orientation = :horizontal, titleposition = :top, nbanks = 3,
            framevisible = false, labelsize = 19, titlesize = 20, colgap = 12,
            groupgap = 24, padding = (0, 0, 0, 0))
        save_both(joinpath(out, "p_hat_beta$(beta_tag(r.beta))"), fig)
    end
    # (2) α_c and (3) k against µ/β.
    for (col, secol, ref, ylabel, name) in
            ((:alpha_c, :se, 0.5, "α_c (95 % CI)", "alpha_c_vs_mu_over_beta"),
             (:k, :se_k, 4.0, "logistic slope k (95 % CI)", "slope_k_vs_mu_over_beta"))
        fig = Figure(size = (620, 420), fontsize = 14)
        ax = Axis(fig[1, 1]; xlabel = "µ/β (movement relative to bites)", ylabel,
                  xscale = log10, xticks = LogTicks(-1:3))
        hlines!(ax, [ref]; linestyle = :dash, color = :grey50,
                label = ref == 0.5 ? "early-extinction prediction 0.5" :
                                     "prediction k = 4 (p = 1 − α)")
        errorbars!(ax, est.mu_over_beta, est[!, col], 1.96 .* est[!, secol];
                   whiskerwidth = 8, color = :black)
        scatter!(ax, est.mu_over_beta, est[!, col]; color = colorant"#B2182B",
                 markersize = 10, label = "sweep estimate")
        axislegend(ax; position = :rb, labelsize = 11)
        save_both(joinpath(out, name), fig)
    end
    # (4) correlates of α per β (means over terminated runs).
    fig = Figure(size = (1100, 380), fontsize = 13)
    for (i, (col, label)) in enumerate(((:mean_outbreak_size, "mean outbreak size (bites)"),
                                        (:mean_max_cluster, "mean max cluster size"),
                                        (:mean_t_end, "mean time to termination")))
        ax = Axis(fig[1, i]; xlabel = "α", ylabel = label)
        for (c, β) in enumerate(sort(unique(summary.beta)))
            s = summary[summary.beta .== β, :]
            scatterlines!(ax, s.alpha, s[!, col]; color = palette[mod1(c, end)],
                          markersize = 6, label = "β = $β")
        end
        i == 1 && axislegend(ax; position = :rt, labelsize = 11)
    end
    save_both(joinpath(out, "correlates_vs_alpha"), fig)
    # (5) early extinction: contained, and contained within 5 confrontations, vs α.
    # Grouped legend below the axis (D75): marker shape = measure, colour = β. Same size
    # and font as p_hat_beta (D76); at this font the groups do not fit in one row, so
    # Prediction and Measure are stacked on the left and β is a 2×2 block on the right.
    fig = Figure(size = (600, 520), fontsize = 23)
    ms, lw = 13, 2.5                               # marker size and line width
    ax = Axis(fig[1, 1]; xlabel = "α", ylabel = "fraction of terminated runs",
              limits = (nothing, (-0.02, 1.02)))
    lines!(ax, αgrid, min.(1, αgrid); linestyle = :dash, color = :grey50, linewidth = lw)
    βs = sort(unique(summary.beta))
    for (c, β) in enumerate(βs)
        s = summary[summary.beta .== β, :]
        scatter!(ax, s.alpha, 1 .- s.p_hat; color = palette[mod1(c, end)], markersize = ms)
        scatter!(ax, s.alpha, s.frac_contained_within_5; color = palette[mod1(c, end)],
                 marker = :utriangle, markersize = ms)
    end
    xlims!(ax, minimum(summary.alpha) - 0.02, maximum(summary.alpha) + 0.02)
    legends = fig[2, 1] = GridLayout()
    style = (framevisible = false, labelsize = 19, titlesize = 20, padding = (0, 0, 0, 0),
             rowgap = 0, groupgap = 8, tellheight = true, tellwidth = false)
    Legend(legends[1, 1],
        [[LineElement(linestyle = :dash, color = :grey50, linewidth = lw)],
         [MarkerElement(marker = :circle, color = :grey50, markersize = ms),
          MarkerElement(marker = :utriangle, color = :grey50, markersize = ms)]],
        [["α (Alemi et al. Eq. 33)"],
         ["contained", "contained within 5 confrontations"]],
        ["Prediction", "Measure"]; titleposition = :top, gridshalign = :left,
        style...)
    Legend(legends[1, 2],
        [MarkerElement(marker = :circle, color = palette[mod1(c, end)], markersize = ms)
         for c in eachindex(βs)],
        ["$β" for β in βs], "β"; orientation = :horizontal, nbanks = 2,
        titleposition = :top, valign = :top, style...)
    colgap!(legends, 30)
    save_both(joinpath(out, "early_extinction"), fig)
    return nothing
end

"""
    plot_sweep_feasibility(path_base, N, mean_wall; sweeps, beta_factor = 1.357,
                           threads = 8, budget_hours = 24, chosen = nothing) -> Float64

Choice of N (spec §14, D48, D54): predicted wall-clock time of each planned sweep
against N, from the measured mean time per replication at the most expensive setting
(`mean_wall`, seconds, one core), a power law t ∝ N^b fitted to N ≥ 50 and
extrapolated, `beta_factor` (cost of all β relative to the most expensive one) and the
number of replications per β of each sweep (`sweeps = ["fine" => 11_000, …]`), on
`threads` cores. Horizontal line: the budget; vertical line: the largest N at which the
most expensive sweep still fits. Returns that N.
"""
function plot_sweep_feasibility(path_base, N, mean_wall; sweeps, beta_factor = 1.357,
                                threads = 8, budget_hours = 24.0, chosen = nothing)
    keep = N .>= 50
    X = hcat(ones(count(keep)), log.(N[keep]))
    a, b = X \ log.(mean_wall[keep])                       # log t = a + b log N
    t_rep(n) = exp(a + b * log(n))
    hours(n, reps) = reps * beta_factor * t_rep(n) / threads / 3600
    worst = maximum(last, sweeps)
    N_max = exp((log(budget_hours * 3600 * threads / (worst * beta_factor)) - a) / b)
    Ns = exp10.(range(log10(minimum(N)), log10(2000); length = 200))
    fig = Figure(size = (760, 480), fontsize = 14)
    ax = Axis(fig[1, 1]; xscale = log10, yscale = log10, xlabel = "lattice size N",
              ylabel = "predicted sweep time on $threads cores (hours)",
              title = "Feasible lattice size: fitted t per replication ∝ N^$(round(b; digits = 2))")
    for (i, (name, reps)) in enumerate(sweeps)
        lines!(ax, Ns, hours.(Ns, reps); color = Makie.wong_colors()[i],
               label = "$name sweep ($(reps) replications per β, 4 β)")
        scatter!(ax, N, [hours(n, reps) * mean_wall[j] / t_rep(n) for (j, n) in enumerate(N)];
                 color = Makie.wong_colors()[i], markersize = 8)
    end
    hlines!(ax, [budget_hours]; color = :black, linestyle = :dash,
            label = "budget: $(Int(budget_hours)) h per sweep (192 core-hours)")
    vlines!(ax, [N_max]; color = colorant"#B2182B",
            label = "largest feasible N ≈ $(round(Int, N_max))")
    if chosen !== nothing
        vlines!(ax, [chosen]; color = colorant"#B2182B", linestyle = :dot,
                label = "chosen N = $chosen")
    end
    axislegend(ax; position = :lt, labelsize = 11)
    Label(fig[2, 1], "Points: measured (µ/β = 25, α = 0.5, scaled by the cost of all four β); " *
          "lines: power-law fit, extrapolated beyond the largest measured N.";
          fontsize = 11, color = :grey40)
    save_both(path_base, fig)
    return N_max
end

"""
    plot_finite_size(path_base, table)

α_c (95 % CI) against N, one colour per µ/β (slightly offset so the bars do not
overlap), with the early-extinction prediction 0.5 (D21, D56). PNG and PDF.
"""
function plot_finite_size(path_base, table::DataFrame)
    palette = Makie.wong_colors()
    Ns = sort(unique(table.N))
    fig = Figure(size = (620, 470), fontsize = 14)
    ax = Axis(fig[1, 1]; xlabel = "lattice size N", ylabel = "α_c (95 % CI)",
              xscale = log10, xticks = (Ns, string.(Ns)))
    hlines!(ax, [0.5]; linestyle = :dash, color = :grey50,
            label = "early-extinction prediction 0.5")
    mbs = sort(unique(table.mu_over_beta); rev = true)
    for (c, mb) in enumerate(mbs)
        t = table[table.mu_over_beta .== mb, :]
        x = t.N .* 10^(0.02 * (c - (length(mbs) + 1) / 2))
        errorbars!(ax, x, t.alpha_c, 1.96 .* t.se; whiskerwidth = 6,
                   color = palette[mod1(c, end)])
        scatterlines!(ax, x, t.alpha_c; color = palette[mod1(c, end)], markersize = 9,
                      label = "µ/β = $(round(mb; sigdigits = 3))")
    end
    Legend(fig[2, 1], ax; orientation = :horizontal, nbanks = 2, labelsize = 11,
           framevisible = false)
    save_both(path_base, fig)
    return nothing
end

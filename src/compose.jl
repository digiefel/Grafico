using Makie: Makie, Figure
import Makie.SpecApi as S

# Non-macro composition of settings, layers, and multi-panel figures.

"""
    coord([f]; x=(;), y=(;), aspect=nothing)
    coord(axis; settings...)

The *coordinate system* of a plot: the rule that turns the positions of a row into a place on the
page. `x` and `y` accept `scale`, `limits`, and `reversed`, and `f` is a function that moves each
point, such as `coord((x, y) -> (y, x))`.

`axis` is the Makie axis type that draws the plot. `Axis` is the default, and `Axis3` the default
for three positions. `PolarAxis` reads x as an angle in radians and y as a distance from the
centre, as in `coord(PolarAxis; direction = -1, theta_0 = π / 2)`, which starts at the top and
turns clockwise. Each type takes its own settings: `PolarAxis` takes `rlimits`, `thetalimits`,
`direction`, `theta_0` and `radius_at_origin`, and `Axis3` takes `azimuth`, `elevation`,
`perspectiveness`, `aspect` and `viewmode`.

Labels belong in `mapping` or `scales`; appearance belongs in a Makie `Theme`, as
`plot * Theme(...)`, or `Theme(PolarAxis = (; rgridcolor = :grey))` for a polar axis. Can be used
inside [`@plot`](@ref), or multiplied with a plot, as in `plot * coord(...)`.
Observable axis settings update the display without repeating analyses. An Observable point
transformation updates the plotted coordinates after the analyses.
"""
struct CoordSpec
    step::NamedTuple
end

coord(points=nothing; kwargs...) = CoordSpec(_coord_step(points; kwargs...))
coord(axis::Type{<:Makie.Block}; kwargs...) = CoordSpec(_coord_step(axis; kwargs...))

_coord_step(::Nothing = nothing; kwargs...) = _validated_coord(NamedTuple(kwargs))
_coord_step(points; kwargs...) = _validated_coord((; points, kwargs...))
_coord_step(axis::Type{<:Makie.Block}; kwargs...) = _validated_coord((; axis, kwargs...))
_validated_coord(step) = (_validate_coord(step); step)

# The settings that each axis type takes in `coord`, besides `x`, `y` and a function of the points.
coord_settings(::Type{Makie.Axis}) = (:aspect,)
coord_settings(::Type{Makie.Axis3}) = (:azimuth, :elevation, :perspectiveness, :aspect, :viewmode)
coord_settings(::Type{Makie.PolarAxis}) = (:rlimits, :thetalimits, :direction, :theta_0, :radius_at_origin)
coord_settings(axis::Type) = throw(ArgumentError("coord takes the axis types Axis, Axis3 and PolarAxis, not $axis."))

function _validate_coord(step)
    allowed = coord_settings(get(step, :axis, Makie.Axis))
    for (key, value) in pairs(step)
        key in allowed && continue
        if key in (:x, :y)
            for setting in keys(value)
                setting in (:scale, :limits, :reversed) && continue
                owner = setting === :label ? "mapping or scales" : "a Theme"
                throw(ArgumentError("coord does not set $key.$setting; use $owner."))
            end
        elseif key ∉ (:points, :axis)
            throw(ArgumentError("coord with $(get(step, :axis, Makie.Axis)) accepts a function of the points, x and y, and $(join(allowed, ", ")), not $key; use mapping or scales for labels and a Theme for appearance."))
        end
    end
    nothing
end

"""
    legend(; show=true, position=:right, merge=nothing, roles...)

Legend settings and role entry templates for a plot. Can be used inside [`@plot`](@ref), or multiplied with a
plot, as in `plot * legend(...)`.
"""
struct LegendSpec
    texts::Vector{Pair{Symbol,Any}}
    settings::NamedTuple
end

function legend(; kwargs...)
    texts = Pair{Symbol,Any}[]
    settings = Pair{Symbol,Any}[]
    for (k, v) in pairs(kwargs)
        if k in LEGEND_ROLES
            push!(texts, k => v)
        else
            push!(settings, k => v)
        end
    end
    return LegendSpec(texts, (; settings...))
end

# A Makie theme multiplies a plot, as `plot * Theme(fontsize = 18)`, and sets its appearance. Makie
# merges two themes with `merge(a, b)`.
PlotTheme(theme::Makie.Attributes) = PlotTheme(nothing, theme_settings(theme))
theme_settings(theme::Makie.Attributes) = (; (Symbol(k) => theme_settings(v) for (k, v) in theme)...)
theme_settings(value) = Makie.to_value(value)
Base.:*(plot::Union{Graphic,AbstractAlgebraic,Result}, theme::Makie.Attributes) = Graphic(plot) * PlotTheme(theme)
Base.:*(theme::Makie.Attributes, plot::Union{Graphic,AbstractAlgebraic,Result}) = PlotTheme(theme) * Graphic(plot)

const PlotModifier = Union{Scales, CoordSpec, LegendSpec, PlotTheme, InspectorSpec, AnnotationSpec, InsetSpec, LayoutSpec, ColorbarSpec}
const PlotSpecObject = Union{AbstractAlgebraic, Result, Graphic}

# The plot of one line that draws `plot`, such as `data(df) * mapping(:x, :y)`, as a plot without a
# block does.
Graphic(plot::Graphic) = plot
Graphic(plot::Union{AbstractAlgebraic, Result}) = Graphic([PlotLine(InputLine(plot, nothing, ()), Symbol[], true)])

function apply_modifier(plot::Graphic, s::Scales)
    scales = copy(plot.scales)
    for (k, v) in pairs(s.dict)
        push!(scales, k => NamedTuple(pairs(v)))
    end
    return Accessors.@set plot.scales = scales
end

apply_modifier(plot::Graphic, c::CoordSpec) = Accessors.@set plot.coords = [plot.coords; c.step]
apply_modifier(plot::Graphic, l::LegendSpec) =
    Accessors.setproperties(plot; texts = [plot.texts; l.texts], legend = merge(plot.legend, l.settings))
apply_modifier(plot::Graphic, t::PlotTheme) = Accessors.@set plot.theme = t
apply_modifier(plot::Graphic, ins::InspectorSpec) = Accessors.@set plot.inspector = ins
apply_modifier(plot::Graphic, ann::AnnotationSpec) = Accessors.@set plot.annotations = vcat(plot.annotations, Any[ann])
apply_modifier(plot::Graphic, ins::InsetSpec) = Accessors.@set plot.insets = vcat(plot.insets, InsetSpec[ins])
apply_modifier(plot::Graphic, lay::LayoutSpec) =
    Accessors.@set plot.layout = plot.layout === nothing ? lay : LayoutSpec(merge(plot.layout.settings, lay.settings))
apply_modifier(plot::Graphic, cb::ColorbarSpec) = Accessors.@set plot.colorbar = merge(plot.colorbar, cb.settings)

Base.:*(plot::PlotSpecObject, mod::PlotModifier) = apply_modifier(Graphic(plot), mod)
Base.:*(mod::PlotModifier, plot::PlotSpecObject) = apply_modifier(Graphic(plot), mod)

# A layer times a plot, such as `data(items) * plot`: the layer joins the header of the plot, which
# every line takes, or, in a plot without a header, each of its lines.
Base.:*(layer::Layer, plot::Graphic) = joined(plot, header -> layer * header)
Base.:*(plot::Graphic, layer::Layer) = joined(plot, header -> header * layer)

function joined(plot::Graphic, join::Function)::Graphic
    plot.header === nothing || return Accessors.@set plot.header = join(plot.header)
    join_line(line::InputLine) = line.result === nothing && line.layer isa Union{Layer,Layers} ?
        InputLine(join(line.layer), nothing, line.yroles) : line
    join_line(line::PlotLine) = line.layers isa InputLine ?
        PlotLine(join_line(line.layers), line.shared, line.drawn, line.name) : line
    return Accessors.setproperties(plot; lines = map(join_line, plot.lines),
        steps = Pair{Symbol,InputLine}[name => join_line(line) for (name, line) in plot.steps])
end

"""
A multi-panel figure built by composing plots with `|` (`hcat`), `/` (`vcat`), or `[a b; c d]`
(`hvcat`). Draw it with `figure(composed, [input])` or compile it with `spec(composed, [input])`.
"""
struct ComposedFigure
    cells::Vector{Pair{Tuple{Int,Int},Any}}
end

abstract type AbstractMark end
abstract type _SpatialPlot end

const WholePlot = Union{_SpatialPlot, AbstractAlgebraic, Result, Graphic, ComposedFigure, Makie.GridLayoutSpec}
const ComposablePlot = Union{AbstractMark, WholePlot}

function Base.hcat(plots::ComposablePlot...)
    return ComposedFigure([(1, j) => p for (j, p) in enumerate(plots)])
end

function Base.vcat(plots::ComposablePlot...)
    return ComposedFigure([(i, 1) => p for (i, p) in enumerate(plots)])
end

function Base.hvcat(rows::Tuple{Vararg{Int}}, plots::ComposablePlot...)
    cells = Pair{Tuple{Int,Int},Any}[]
    idx = 1
    for (r, ncols) in enumerate(rows)
        for c in 1:ncols
            push!(cells, (r, c) => plots[idx])
            idx += 1
        end
    end
    return ComposedFigure(cells)
end

Base.:|(a::ComposablePlot, b::ComposablePlot) = hcat(a, b)
Base.:/(a::ComposablePlot, b::ComposablePlot) = vcat(a, b)

child_spec(child::Makie.GridLayoutSpec, _...; _...) = child
child_spec(child::Graphic, args...; options...) = takes_input(child) ? spec(child, args...; options...) : spec(child; options...)
child_spec(child::ComposedFigure, args...; options...) = spec(child, args...; options...)
child_spec(child, _...; options...) = spec(child; options...)

function spec(composed::ComposedFigure, args...; layout=(;), options...)
    grid = S.GridLayout([pos => child_spec(child, args...; options...) for (pos, child) in composed.cells])
    return _layout_spec(grid, layout)
end

function figure(composed::ComposedFigure, args...; figure_kw=(;), options...)
    return _reactive_figure(composed,args...;figure_kw,options...)
end

# A plot that has all it needs to draw displays as its Makie figure: in the REPL, in a notebook and
# in documents. A plot that reads paths of an input, such as `:data.day`, still needs its items, as
# in `data(items) * plot`, and displays as its code. So does a layer without data or positions, such
# as `visual(Lines)`, which is a piece of a plot.
const DisplayedPlot = Union{Graphic, ComposedFigure, Layer, Layers, AbstractMark}

draws_alone(plot::Graphic) = !takes_input(plot)
draws_alone(plot::ComposedFigure) = all(((_, child),) -> child === nothing || draws_alone(child), plot.cells)
draws_alone(layer::Layer) = layer.data !== nothing && !isempty(layer.positional) || fixes_all(layer)
draws_alone(layers::Layers) = !isempty(layers.layers) && all(draws_alone, layers.layers)
draws_alone(::AbstractMark) = true
draws_alone(_) = true

Base.showable(mime::MIME, plot::DisplayedPlot) = draws_alone(plot) && showable(mime, Makie.Figure())
Base.showable(::MIME"text/plain", ::DisplayedPlot) = true
Base.show(io::IO, mime::MIME, plot::DisplayedPlot) = show(io, mime, figure(plot))
Base.show(io::IO, ::MIME"text/plain", plot::DisplayedPlot) = show(io, plot)
Base.display(plot::DisplayedPlot; options...) =
    draws_alone(plot) ? display(figure(plot); options...) : invoke(display, Tuple{Any}, plot)

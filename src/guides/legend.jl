using Makie: Makie, ABLines, Annotation, Arrows2D, Band, BarPlot, BoxPlot, Contour, CrossBar, Density, ECDFPlot, Errorbars, Heatmap, Hist, HLines, HSpan, Legend, LegendElement, LineElement, Lines, LineSegments, MarkerElement, Point2, Point2f, Poly, PolyElement, QQNorm, QQPlot, RainClouds, Rangebars, Scatter, ScatterLines, Stairs, Stem, Violin, VLines, VSpan, Wireframe, to_value

function legendable_scales(kind::Val, scales)
    in_principle_legendable = filterkeys(channel -> scale_is_legendable(kind, channel), scales)
    disabled_legends_filtered = OrderedDict{Type{<:VisualChannel}, valtype(scales)}(
        channel => filter(((_, scale),) -> scale.props.legend && !(channel === ColorChannel && should_use_colorbar(scale)), dict)
        for (channel, dict) in pairs(in_principle_legendable)
    )
    remaining = filter(((_, dict),) -> !isempty(dict), disabled_legends_filtered)
    return remaining
end

scale_is_legendable(kind::Union{Val{:categorical}, Val{:continuous}}, _) = false
scale_is_legendable(kind::Val{:categorical}, ::Type{ColorChannel}) = true
scale_is_legendable(kind::Val{:categorical}, ::Type{MarkerChannel}) = true
scale_is_legendable(kind::Val{:categorical}, ::Type{LineStyleChannel}) = true
scale_is_legendable(kind::Val{:categorical}, ::Type{SizeChannel}) = true
scale_is_legendable(kind::Val{:continuous}, ::Type{SizeChannel}) = true
scale_is_legendable(kind::Val{:categorical}, ::Type{LineWidthChannel}) = true
scale_is_legendable(kind::Val{:continuous}, ::Type{LineWidthChannel}) = true

datavalues_plotvalues_datalabels(channel, scale::CategoricalScale) = datavalues(scale), plotvalues(scale), datalabels(scale)
function datavalues_plotvalues_datalabels(channel::Type{SizeChannel}, scale::ContinuousScale)
    props = scale.props.channelprops::SizeContinuousProps
    s_extrema = collect(nonsingular_limits(scale.extrema))
    tickvalues, ticklabels = Makie.get_ticks(props.ticks, identity, props.tickformat, s_extrema...)
    t_extrema = extrema(tickvalues)
    if t_extrema[1] < s_extrema[1] || t_extrema[2] > s_extrema[2]
        error("Range of tick values for Size scale $(t_extrema) exceeds data range $(s_extrema)")
    end
    markersizes = values_to_markersizes(tickvalues, props.sizerange, s_extrema)
    return tickvalues, markersizes, ticklabels
end
function datavalues_plotvalues_datalabels(channel::Type{LineWidthChannel}, scale::ContinuousScale)
    props = scale.props.channelprops::LineWidthContinuousProps
    s_extrema = collect(nonsingular_limits(scale.extrema))
    tickvalues, ticklabels = Makie.get_ticks(props.ticks, identity, props.tickformat, s_extrema...)
    t_extrema = extrema(tickvalues)
    if t_extrema[1] < s_extrema[1] || t_extrema[2] > s_extrema[2]
        error("Range of tick values for LineWidth scale $(t_extrema) exceeds data range $(s_extrema)")
    end
    linewidths = values_to_linewidth(tickvalues, props.sizerange, s_extrema)
    return tickvalues, linewidths, ticklabels
end

function _legend_elements(processedlayer, scale_args::MixedArguments)
    legend_kw = get(processedlayer.attributes, :legend, nothing)
    if legend_kw !== nothing && get(legend_kw, :visible, true) == false
        return LegendElement[]
    end

    els = legend_elements(processedlayer, scale_args)
    if legend_kw !== nothing
        d = Dict{Symbol, Any}(pairs(legend_kw))
        delete!(d, :visible)
        if !isempty(d)
            override = Makie.LegendOverride(d)
            for el in els
                Makie.apply_legend_override!(el, override)
            end
        end
    end
    return els
end

function legend_elements(p::ProcessedLayer, scale_args::MixedArguments)
    els = legend_elements(p.plottype, p.attributes, scale_args)
    for el in els
        el.attributes[:alpha] = _get(p.plottype, p.attributes, scale_args, :alpha, 1.0)
    end
    return els
end

function _get(plottype, scale_args, attributes, key)
    return get(scale_args, key) do
        get(attributes, key) do
            to_value(Makie.default_theme(nothing, plottype)[key])
        end
    end
end
function _get(plottype, scale_args, attributes, key, fallback)
    return get(scale_args, key) do
        get(attributes, key) do
            to_value(get(Makie.default_theme(nothing, plottype), key, fallback))
        end
    end
end

function legend_elements(T::Type{Scatter}, attributes, scale_args::MixedArguments)
    return [
        MarkerElement(
            color = _get(T, scale_args, attributes, :color),
            markerpoints = [Point2f(0.5, 0.5)],
            marker = _get(T, scale_args, attributes, :marker),
            markerstrokewidth = _get(T, scale_args, attributes, :strokewidth),
            markersize = _get(T, scale_args, attributes, :markersize),
            markerstrokecolor = _get(T, scale_args, attributes, :strokecolor),
        ),
    ]
end

function legend_elements(T::Type{<:Union{QQPlot, QQNorm}}, attributes, scale_args::MixedArguments)
    return [
        MarkerElement(
            color = _get(T, scale_args, attributes, :color),
            markerpoints = [Point2f(0.5, 0.5)],
            marker = _get(T, scale_args, attributes, :marker),
            markerstrokewidth = _get(T, scale_args, attributes, :strokewidth),
            markersize = _get(T, scale_args, attributes, :markersize),
            markerstrokecolor = _get(T, scale_args, attributes, :strokecolor),
        ),
    ]
end

function legend_elements(T::Type{ScatterLines}, attributes, scale_args::MixedArguments)
    color = _get(T, scale_args, attributes, :color)
    markercolor = _get(T, scale_args, attributes, :markercolor)
    return [
        LineElement(
            color = color,
            linestyle = _get(T, scale_args, attributes, :linestyle),
            linewidth = _get(T, scale_args, attributes, :linewidth),
            linepoints = [Point2f(0, 0.5), Point2f(1, 0.5)],
        ),
        MarkerElement(
            color = markercolor === Makie.automatic ? color : markercolor,
            markerpoints = [Point2f(0.5, 0.5)],
            marker = _get(T, scale_args, attributes, :marker),
            markerstrokewidth = _get(T, scale_args, attributes, :strokewidth),
            markersize = _get(T, scale_args, attributes, :markersize),
            markerstrokecolor = _get(T, scale_args, attributes, :strokecolor),
        ),
    ]
end

function legend_elements(T::Type{<:Union{BarPlot, Violin, BoxPlot, Choropleth, Poly, Density, Hist, CrossBar}}, attributes, scale_args::MixedArguments)
    return [
        PolyElement(
            color = _get(T, scale_args, attributes, :color),
            polystrokecolor = _get(T, scale_args, attributes, :strokecolor),
            polystrokewidth = _get(T, scale_args, attributes, :strokewidth),
        ),
    ]
end

function legend_elements(T::Type{RainClouds}, attributes, scale_args::MixedArguments)
    return [
        PolyElement(
            color = _get(T, scale_args, attributes, :color),
        ),
    ]
end

function legend_elements(T::Type{Heatmap}, attributes, scale_args::MixedArguments)
    return [
        PolyElement(
            color = _get(T, scale_args, attributes, 3),
        ),
    ]
end

function legend_elements(T::Type{<:Union{HLines, VLines, Lines, LineSegments, Errorbars, Rangebars, Wireframe, ABLines, ECDFPlot, Stairs}}, attributes, scale_args::MixedArguments)

    is_vertical = T === VLines || (T <: Union{Errorbars, Rangebars} && _get(T, scale_args, attributes, :direction) === :y)
    # TODO: seems errorbars and rangebars are missing linestyle in Makie, once this is fixed, remove this
    kwargs = T <: Union{Errorbars, Rangebars} ? (;) : (; linestyle = _get(T, scale_args, attributes, :linestyle))
    return [
        LineElement(;
            color = _get(T, scale_args, attributes, :color),
            linewidth = _get(T, scale_args, attributes, :linewidth),
            linepoints = is_vertical ? [Point2f(0.5, 0), Point2f(0.5, 1)] : [Point2f(0, 0.5), Point2f(1, 0.5)],
            kwargs...
        ),
    ]
end

# Text labels the other marks of a plot, and adds nothing to the legend's sample of an entry.
legend_elements(::Type{<:Union{Makie.Text, Annotation}}, attributes, scale_args::MixedArguments) = Makie.LegendElement[]

function legend_elements(T::Type{<:Makie.TextLabel}, attributes, scale_args::MixedArguments)
    colorkey = haskey(scale_args, :text_color) && !haskey(scale_args, :background_color) ? :text_color : :background_color
    return [
        PolyElement(
            color = _get(T, scale_args, attributes, colorkey),
        ),
    ]
end

function legend_elements(T::Type{Contour}, attributes, scale_args::MixedArguments)
    return [
        LineElement(
            color = _get(T, scale_args, attributes, :color),
            linestyle = _get(T, scale_args, attributes, :linestyle),
            linewidth = _get(T, scale_args, attributes, :linewidth),
        ),
    ]
end

function legend_elements(T::Type{<:Union{Band, VSpan, HSpan}}, attributes, scale_args::MixedArguments)
    return [
        PolyElement(
            color = _get(T, scale_args, attributes, :color),
        ),
    ]
end

function legend_elements(T::Type{Arrows2D}, attributes, scale_args::MixedArguments)
    return [
        LineElement(
            color = _get(T, scale_args, attributes, :color),
            linepoints = [Point2(0.5, 0), Point2(0.5, 0.75)]
        ),
        MarkerElement(;
            marker = :utriangle, # Makie handles this internally due to the 2d/3d combination. This should probably be fixed in Makie,
            color = _get(T, scale_args, attributes, :color),
            markerpoints = [Point2(0.5, 0.75)],
        ),
    ]
end

function legend_elements(T::Type{Stem}, attributes, scale_args::MixedArguments)
    return legend_elements(Makie.Scatter, attributes, scale_args) # same legend as Scatter
end

# Notes

# TODO: correctly handle composite plot types (now fall back to poly)
# TODO: make legend updateable?
# TODO: allow custom attributes in legend elements?

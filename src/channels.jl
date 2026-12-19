# Automatic channel mapping from Makie plot types and their attributes.

using Dictionaries: dictionary
using Makie: Makie, ABLines, Annotation, Arrows2D, Band, BarPlot, BoxPlot, Contour, Contourf, CrossBar, Density, ECDFPlot, Errorbars, Heatmap, Hist, HLines, HSpan, Plot, RainClouds, Rangebars, Surface, Violin, VLines, VSpan

function mandatory_attributes(T::Type{<:Plot})
    attrs = Makie.attribute_names(T)
    pairs = Pair{Symbol,Any}[]
    if T <: Union{BarPlot, Rangebars, Errorbars, Hist}
        push!(pairs, :direction => :y)
    elseif T <: Union{Density, Band}
        push!(pairs, :direction => :x)
    elseif T <: Union{Violin, RainClouds, BoxPlot, CrossBar}
        push!(pairs, :orientation => :vertical)
    elseif T === Contour
        push!(pairs, :colormap => [Makie.current_default_theme()[:linecolor][]])
    elseif T === Annotation
        push!(pairs, :labelspace => :relative_pixel)
    end
    return dictionary(pairs)
end

function channel_mapping end

function positional_scientific_types(p::ProcessedLayer)::Vector{ScientificType}
    return map(p.positional) do pos
        if pos isa AbstractArray{<:AbstractArray}
            return scientific_type(eltype(eltype(pos)))
        else
            return scientific_eltype(pos)
        end
    end
end

channel_mapping(p::ProcessedLayer) = channel_mapping(p.plottype, p.attributes, positional_scientific_types(p))

function channel_mapping(plottype, attributes, scitypes::Vector{ScientificType})::ChannelMapping
    mapping = channel_mapping(plottype, scitypes...)
    for (key, value) in pairs(mapping)
        if value isa Pair
            attrkey, dict = value
            if !haskey(attributes, attrkey)
                error("Channel mapping lookup for $plottype failed with key $(repr(key)), could not find $(repr(attrkey)) in plot attributes. Consider adding `mandatory_attributes(::$plottype)` to define a default for $(repr(attrkey)).")
            end
            attrvalue = attributes[attrkey]
            if !haskey(dict, attrvalue)
                error("Channel mapping lookup for $plottype failed with key $(repr(key)), no entry for attribute $(repr(attrkey)) with value $(repr(attrvalue)). Existing variants are $(dict)")
            end
            channel = dict[attrvalue]
            mapping[key] = channel
        end
    end
    return mapping
end

function pointlike_positionals(N::Int)
    1 <= N <= 3 || error("Point-like plot types take 1 to 3 positional arguments, got $N")
    return N == 1 ? [1 => YChannel] : N == 2 ? [1 => XChannel, 2 => YChannel] : [1 => XChannel, 2 => YChannel, 3 => ZChannel]
end

# Named Makie attributes that map to Grafico channels across plot types.
const ATTRIBUTE_AESTHETICS = Pair{Symbol,Any}[
    :color => ColorChannel,
    :strokecolor => ColorChannel,
    :textcolor => ColorChannel,
    :background_color => ColorChannel,
    :text_color => ColorChannel,
    :whiskercolor => ColorChannel,
    :mediancolor => ColorChannel,
    :stemcolor => ColorChannel,
    :trunkcolor => ColorChannel,
    :marker => MarkerChannel,
    :markersize => SizeChannel,
    :linestyle => LineStyleChannel,
    :stemlinestyle => LineStyleChannel,
    :trunklinestyle => LineStyleChannel,
    :linewidth => LineWidthChannel,
    :whiskerwidth => LineWidthChannel,
    :medianlinewidth => LineWidthChannel,
    :trunkwidth => LineWidthChannel,
    :stack => StackChannel,
    :side => ViolinSideChannel,
]

function plot_attribute_channels(T::Type{<:Plot})
    T === Surface && return Pair{Any,Any}[]
    attrs = Makie.attribute_names(T)
    pairs = Pair{Any,Any}[attr => channel for (attr, channel) in ATTRIBUTE_AESTHETICS if attr in attrs]
    if T === BarPlot
        push!(pairs,
            :width => (:direction => dictionary([:y => DeltaXChannel, :x => DeltaYChannel])),
            :dodge => (:direction => dictionary([:y => DodgeXChannel, :x => DodgeYChannel])),
            :fillto => (:direction => dictionary([:y => YChannel, :x => XChannel])),
        )
    elseif :dodge in attrs
        if :orientation in attrs
            push!(pairs, :dodge => (:orientation => dictionary([:horizontal => DodgeYChannel, :vertical => DodgeXChannel])))
        elseif :direction in attrs
            push!(pairs, :dodge => (:direction => dictionary([:y => DodgeXChannel, :x => DodgeYChannel])))
        else
            push!(pairs, :dodge => DodgeXChannel)
        end
    end
    return pairs
end

# Default positional mapping for any Makie plot type: (y), (x, y), or (x, y, z) for Normal data,
# and a geometry placeholder for Geometrical data.
positional_channels(::Type{<:Plot}, args::Normal...) = pointlike_positionals(length(args))
positional_channels(::Type{<:Plot}, args::Geometrical...) = [i => PlaceholderChannel for i in eachindex(args)]
positional_channels(::Type{<:Plot}) = Pair{Int,Any}[]

positional_channels(::Type{BarPlot}, ::Normal) =
    [1 => (:direction => dictionary([:y => YChannel, :x => XChannel]))]
positional_channels(::Type{BarPlot}, ::Normal, ::Normal) = [
    1 => (:direction => dictionary([:y => XChannel, :x => YChannel])),
    2 => (:direction => dictionary([:y => YChannel, :x => XChannel])),
]

positional_channels(::Type{<:Union{Violin, RainClouds, BoxPlot}}, ::Normal, ::Normal) = [
    1 => (:orientation => dictionary([:horizontal => YChannel, :vertical => XChannel])),
    2 => (:orientation => dictionary([:horizontal => XChannel, :vertical => YChannel])),
]

positional_channels(::Type{CrossBar}, ::Normal, ::Normal, ::Normal, ::Normal) = [
    1 => (:orientation => dictionary([:horizontal => YChannel, :vertical => XChannel])),
    2 => (:orientation => dictionary([:horizontal => XChannel, :vertical => YChannel])),
    3 => (:orientation => dictionary([:horizontal => XChannel, :vertical => YChannel])),
    4 => (:orientation => dictionary([:horizontal => XChannel, :vertical => YChannel])),
]

positional_channels(::Type{HLines}, ::Normal) = [1 => YChannel]
positional_channels(::Type{VLines}, ::Normal) = [1 => XChannel]
positional_channels(::Type{HSpan}, ::Normal, ::Normal) = [1 => YChannel, 2 => YChannel]
positional_channels(::Type{VSpan}, ::Normal, ::Normal) = [1 => XChannel, 2 => XChannel]
positional_channels(::Type{Heatmap}, ::Normal, ::Normal, ::Normal) = [1 => XChannel, 2 => YChannel, 3 => ColorChannel]

positional_channels(::Type{Rangebars}, ::Normal, ::Normal, ::Normal) = [
    1 => (:direction => dictionary([:x => YChannel, :y => XChannel])),
    2 => (:direction => dictionary([:x => XChannel, :y => YChannel])),
    3 => (:direction => dictionary([:x => XChannel, :y => YChannel])),
]

positional_channels(::Type{Errorbars}, ::Normal, ::Normal, ::Normal) = [
    1 => XChannel,
    2 => YChannel,
    3 => (:direction => dictionary([:x => DeltaXChannel, :y => DeltaYChannel])),
]
positional_channels(::Type{Errorbars}, ::Normal, ::Normal, ::Normal, ::Normal) = [
    1 => XChannel,
    2 => YChannel,
    3 => (:direction => dictionary([:x => DeltaXChannel, :y => DeltaYChannel])),
    4 => (:direction => dictionary([:x => DeltaXChannel, :y => DeltaYChannel])),
]

positional_channels(::Type{<:Union{Contour, Contourf}}, ::Normal, ::Normal, ::Normal) = [1 => XChannel, 2 => YChannel, 3 => ContourColorChannel]
positional_channels(::Type{Arrows2D}, ::Normal, ::Normal, ::Normal, ::Normal) = [1 => XChannel, 2 => YChannel, 3 => DeltaXChannel, 4 => DeltaYChannel]
positional_channels(::Type{Band}, ::Normal, ::Normal, ::Normal) = [
    1 => (:direction => dictionary([:x => XChannel, :y => YChannel])),
    2 => (:direction => dictionary([:x => YChannel, :y => XChannel])),
    3 => (:direction => dictionary([:x => YChannel, :y => XChannel])),
]

positional_channels(::Type{ABLines}, ::Normal, ::Normal) = [1 => ABInterceptChannel, 2 => ABSlopeChannel]
positional_channels(::Type{Density}, ::Normal) = [1 => (:direction => dictionary([:x => XChannel, :y => YChannel]))]
positional_channels(::Type{ECDFPlot}, ::Normal) = [1 => XChannel]
positional_channels(::Type{Hist}, ::Normal) = [1 => (:direction => dictionary([:y => XChannel, :x => YChannel]))]

positional_channels(::Type{Annotation}, ::Normal, ::Normal) = [1 => XChannel, 2 => YChannel]
positional_channels(::Type{Annotation}, ::Normal, ::Normal, ::Normal, ::Normal) = [
    1 => (:labelspace => dictionary([:data => XChannel, :relative_pixel => AnnotationOffsetXChannel])),
    2 => (:labelspace => dictionary([:data => YChannel, :relative_pixel => AnnotationOffsetYChannel])),
    3 => XChannel,
    4 => YChannel,
]

function channel_mapping(T::Type{<:Plot}, scitypes::ScientificType...)
    return dictionary([positional_channels(T, scitypes...)..., plot_attribute_channels(T)...])
end

channelname(T::Type{<:VisualChannel}) = string(scale_key(T))

"""
    show_channels(T::Type{<:Makie.Plot})

Print the positional and named channel mappings inferred for Makie plot type `T`.
"""
show_channels(T::Type{<:Makie.Plot}) = show_channels(stdout, T)

function show_channels(io::IO, T::Type{<:Makie.Plot})
    println(io, "Channel mappings for `$(Makie.plotsym(T))` (attributes from `Makie.attribute_names($T)`):")
    for nargs in 1:3
        scitypes = ntuple(_ -> Continuous(), nargs)
        dict = try
            channel_mapping(T, scitypes...)
        catch
            continue
        end
        println(io)
        printstyled(io, "With $nargs positional argument$(nargs == 1 ? "" : "s"):\n"; bold=true)
        for (key, value) in pairs(dict)
            if value isa Pair
                println(io, " - ", key, " depends on ", value[1], ": ",
                    join(("$k → $(channelname(v))" for (k, v) in pairs(value[2])), ", "))
            else
                println(io, " - ", key, " → ", channelname(value))
            end
        end
    end
    return nothing
end

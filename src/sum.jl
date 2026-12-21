# Adding plots. `*` gives settings to the layers it multiplies, and `+` draws plots in one panel, each
# with the settings it already has:
#
#     (t + r) * s          one scale, which both share
#     t * s + r * s        the same plot, because the settings are equal
#     t * warm + r * rain  two scales, each with its own colorbar, legend or axis
#
# A sum is a `Graphic` whose lines are its *terms*, the plots that were added. Each term computes its
# `apply` steps with its own settings. Then the lines of all terms are drawn together, and those with
# equal settings for a role, such as `color` or `y`, share its scale.

# The plot that a line draws with settings of its own, or `nothing`. Until the plot is drawn over its
# input, an `InputLine` holds it.
term(line::PlotLine) = term(line.layers)
term(line::InputLine) = term(line.layer)
term(plot::Graphic) = plot
term(_) = nothing

is_sum(plot::Graphic) = plot.header === nothing && any(line -> term(line) !== nothing, plot.lines)

# Whether a setting of `Axes` belongs to the x or y scale, such as `y` or `ylabel`, or computes the
# points of its layers. The others, such as `title`, belong to the panel, which has one of each.
of_scale(key::Symbol) = key === :points || first(String(key)) in ('x', 'y', 'z')
scale_part(step::NamedTuple) = (; (key => value for (key, value) in pairs(step) if of_scale(key))...)
panel_part(step::NamedTuple) = (; (key => value for (key, value) in pairs(step) if !of_scale(key))...)
steps_of(part, steps) = filter(!isempty, NamedTuple[part(step) for step in steps])

same(a, b) = isequal(a, b)
same(a::Inspector, b::Inspector) = all(name -> isequal(getfield(a, name), getfield(b, name)), fieldnames(Inspector))

# The value of a panel setting that two added plots give. A panel has one, so they have to agree.
function agree(name, a, b)
    a === nothing && return b
    (b === nothing || same(a, b)) && return a
    throw(ArgumentError("The added plots set different values of `$name`, but share one panel. " *
        "Give them the same value, or set it once on their sum, as in `(a + b) * setting`."))
end
function agree(name, a::NamedTuple, b::NamedTuple)
    return merge(a, (; (key => agree("$name.$key", get(a, key, nothing), value) for (key, value) in pairs(b))...))
end
agree(name, a::PlotTheme, b::PlotTheme) =
    PlotTheme(agree("the base theme", a.base, b.base), agree("Theme", a.settings, b.settings))
agree(name, a::Layout, b::Layout) = Layout(agree("Layout", a.settings, b.settings))

# The terms of `plot` in a sum: those of a sum, or else the plot itself, without the panel's settings.
function terms(plot::Graphic)::Vector{PlotLine}
    is_sum(plot) && return plot.lines
    alone = Accessors.setproperties(plot; theme=nothing, inspector=nothing, layout=nothing, axes=steps_of(scale_part, plot.axes))
    return [PlotLine(InputLine(alone, nothing), Symbol[], true)]
end

function Base.:+(a::Graphic, b::Graphic)
    panel(plot) = reduce(merge, steps_of(panel_part, plot.axes); init=(;))
    axes = agree("Axes", panel(a), panel(b))
    insets(plot) = is_sum(plot) ? plot.insets : InsetSpec[]
    annotations(plot) = is_sum(plot) ? plot.annotations : Any[]
    return Graphic([terms(a); terms(b)]; axes=isempty(axes) ? NamedTuple[] : [axes],
        theme=agree("Theme", a.theme, b.theme), inspector=agree("Inspector", a.inspector, b.inspector),
        layout=agree("Layout", a.layout, b.layout), insets=[insets(a); insets(b)], annotations=[annotations(a); annotations(b)])
end
Base.:+(a::Graphic, b::Union{AbstractAlgebraic,Result}) = a + Graphic(b)
Base.:+(a::Union{AbstractAlgebraic,Result}, b::Graphic) = Graphic(a) + b

# The plot with `setting` on each of its terms, since `(a + b) * setting` is `a * setting + b * setting`.
function on_terms(plot::Graphic, setting)::Graphic
    give(line) = term(line) === nothing ? line :
        PlotLine(InputLine(apply_modifier(term(line), setting), line.layers.result), line.shared, line.drawn, line.name)
    return Accessors.@set plot.lines = map(give, plot.lines)
end

# The settings of a block, `plot`, for its line `own`. A line that describes a scale of its own takes
# nothing from the block for that scale.
function under(plot::Graphic, own::Graphic)::Graphic
    target(role) = get(_USER_SCALE_ROLES, role, role)
    given = Set(target.(first.([own.scales; own.texts])))
    letters = Set(first(String(key)) for step in own.axes for key in keys(step) if key !== :points)
    from_block(step) = (; (key => value for (key, value) in pairs(step) if !of_scale(key) || key === :points || !(first(String(key)) in letters))...)
    kept(pairs) = filter(pair -> !(target(first(pair)) in given), pairs)
    return Accessors.setproperties(own; scales=[kept(plot.scales); own.scales], texts=[kept(plot.texts); own.texts],
        axes=[steps_of(from_block, plot.axes); own.axes], theme=plot.theme, layout=plot.layout)
end

# The plots that hold the lines of the drawn `plot`, in order, each with the settings of its lines.
# A shape added to a sum has no scale of its own: it takes those of the first term.
function parts(plot::Graphic)::Vector{Graphic}
    any(line -> term(line) !== nothing, plot.lines) || return [plot]
    bare = Accessors.setproperties(plot; insets=InsetSpec[], annotations=Any[])
    owner = is_sum(plot) ? first(parts(term(plot.lines[findfirst(line -> term(line) !== nothing, plot.lines)]))) : bare
    return reduce(vcat, [term(line) === nothing ? [Accessors.@set owner.lines = [line]] : line.drawn ? parts(term(line)) : Graphic[]
        for line in plot.lines])
end

# The lines that `line` draws: itself, or those of its own plot. For a plot, the lines of all its terms.
own_lines(line::PlotLine)::Vector{PlotLine} = term(line) === nothing ? [line] : own_lines(term(line))
own_lines(plot::Graphic)::Vector{PlotLine} = reduce(vcat, map(own_lines, plot.lines); init=PlotLine[])

# What the terms of a sum give the panel in `field`, which holds the insets or the annotations.
gathered(plot::Graphic, field::Symbol) = reduce(vcat, [gathered(term(line), field) for line in plot.lines if term(line) !== nothing];
    init=getfield(plot, field))

# The settings of the x or the y axis that the `Axes` of `plot` give, as `:y => (; label = "Rain")`
# and `:yticks => 1:3`. Plots with equal settings share the axis.
function axis_look(plot::Graphic, letter::Char)::Dict{Symbol,Any}
    look = Dict{Symbol,Any}()
    for step in plot.axes, (key, value) in pairs(step)
        key !== :points && first(String(key)) === letter || continue
        look[key] = value isa NamedTuple ? merge(get(look, key, (;)), value) : value
    end
    return look
end

# The values that `p` maps and the channel that shows each, such as `:color => ColorChannel`.
function shown_channels(p::ProcessedLayer)
    channels = channel_mapping(p)
    return [key => channels[key] for key in Any[eachindex(p.positional); collect(keys(p.primary)); collect(keys(p.named))]
        if hardcoded_mapping(key) === nothing && haskey(channels, key)]
end

# The name of the `index`-th scale of a role. The first has none, as in a plot with one scale.
scale_name(role, index::Int) = index == 1 ? nothing : Symbol(role, " ", index)

const _X_CHANNELS = (XChannel, DeltaXChannel)
const _Y_CHANNELS = (YChannel, DeltaYChannel, ABInterceptChannel)

"""
Everything that draws the `plots` of a sum in one panel: the processed layers of all lines, each with
the values of its groups; the settings of each scale; the attributes of the first axis, and of those drawn
over it; the numbers of the x and y scales of each axis; and the text of each legend entry, by role or
name of scale.
"""
function combined(plots::Vector{Graphic}, prepared)
    looks = [(axis_look(plot, 'x'), axis_look(plot, 'y')) for plot in plots]
    xs, ys, panels = unique(first.(looks)), unique(last.(looks)), unique(looks)
    place(values, value) = findfirst(isequal(value), values)
    ## A line without a name is known by its place among the lines of all plots.
    first_lines = cumsum([0; length.(first.(prepared))])
    numbered(lines, start) = [PlotLine(line.layers, line.shared, line.drawn, something(line.name, Symbol("line ", start + i))) for (i, line) in enumerate(lines)]
    processed = map(prepared, first_lines[1:end-1]) do (lines, settings, _...), start
        lines = numbered(lines, start)
        reduce(vcat, [ps for (line, ps) in zip(lines, processed_lines(lines, settings)) if line.drawn]; init=Pair{ProcessedLayer,Any}[])
    end

    ## Plots with equal settings for a channel share its scale, among those that map it.
    text(plot, key) = (i = findlast(((role, _),) -> get(_USER_SCALE_ROLES, role, role) === key, plot.texts); i === nothing ? nothing : last(plot.texts[i]))
    look(i, key) = (Dict(pairs(get(prepared[i][2].dict, key, Dictionary{Symbol,Any}()))), text(plots[i], key))
    maps(i, key) = any(((p, _),) -> any(((_, channel),) -> scale_key(channel) === key, shown_channels(p)), processed[i])
    scales = Dict{Symbol,Any}()
    texts = Pair{Symbol,Function}[]
    found = Dict{Symbol,Vector{Any}}()
    for key in unique(values(_USER_SCALE_ROLES))
        found[key] = unique(look(i, key) for i in eachindex(plots) if maps(i, key))
        for i in eachindex(plots)
            unused = look(i, key)
            isequal(unused, (Dict(), nothing)) || any(isequal(unused), found[key]) || throw(ArgumentError(
                "`Scales($(lowercase(string(key))) = ...)` multiplies a plot that maps no $(lowercase(string(key)))."))
        end
        for (index, (settings, label)) in enumerate(found[key])
            name = scale_name(lowercase(string(key)), index)
            isempty(settings) || (scales[something(name, key)] = (; settings...))
            label === nothing || push!(texts, something(name, role(channel_for_symbol(key))) => (label isa Function ? label : _ -> string(label)))
        end
    end

    ## Each layer with the names of its scales and the number of the axis that draws it.
    layers = Pair{ProcessedLayer,Any}[]
    for i in eachindex(plots), (p, primary) in processed[i]
        name(channel) = channel in _X_CHANNELS ? scale_name(:x, place(xs, looks[i][1])) :
            channel in _Y_CHANNELS ? scale_name(:y, place(ys, looks[i][2])) :
            haskey(found, scale_key(channel)) ? scale_name(lowercase(string(scale_key(channel))), place(found[scale_key(channel)], look(i, scale_key(channel)))) : nothing
        names = Dictionary{KeyType,Symbol}()
        for (key, channel) in shown_channels(p)
            name(channel) === nothing || insert!(names, key, name(channel))
            channel in (_X_CHANNELS..., _Y_CHANNELS...) || continue
            ## An axis without a value of its own settings needs no entry in `scales`.
            axis_key = channel in _X_CHANNELS ? :X : :Y
            channel in (XChannel, YChannel) && haskey(prepared[i][2].dict, axis_key) &&
                (scales[something(name(channel), axis_key)] = (; pairs(prepared[i][2].dict[axis_key])...))
        end
        push!(layers, ProcessedLayer(p; scale_mapping=names, axes=place(panels, looks[i])) => primary)
    end
    for (key, value) in pairs(first(prepared)[2].dict)
        key in (:Col, :Row, :Wrap) && (scales[key] = (; pairs(value)...))
    end

    attributes = [copy(prepared[place(looks, panel)][3]) for panel in panels]
    for index in 2:length(panels)
        overlay!(attributes[index], first(attributes); own_x=panels[index][1] != first(panels)[1], own_y=panels[index][2] != first(panels)[2])
    end
    axis_scales = [(place(xs, x), place(ys, y)) for (x, y) in panels]
    return layers, _internal_scales(; scales...), first(attributes), attributes[2:end], axis_scales, texts
end

# The attributes of an axis drawn over `base`, which shows the panel. It shows only the x or y axis
# that it does not share, on the other side of the panel unless `position` places it.
# TODO: a third y axis stands on the same side as the second, so their tick labels overlap.
function overlay!(attributes, base; own_x::Bool, own_y::Bool)
    haskey(base, :type) && base[:type] !== Makie.Axis && throw(ArgumentError(
        "Plots with x or y scales of their own need an `Axis`; $(nameof(base[:type])) has one of each."))
    opposite(side) = side === :right ? :left : side === :left ? :right : side === :top ? :bottom : :top
    position(attribute, default) = get(attributes, attribute, opposite(get(base, attribute, default)))
    set!(attributes, :xaxisposition, position(:xaxisposition, :bottom))
    set!(attributes, :yaxisposition, position(:yaxisposition, :left))
    for key in (:titlevisible, :subtitlevisible, :xgridvisible, :ygridvisible, :xminorgridvisible, :yminorgridvisible)
        set!(attributes, key, false)
    end
    for (own, letter) in ((own_x, :x), (own_y, :y)), part in (:labelvisible, :ticklabelsvisible, :ticksvisible)
        own || set!(attributes, Symbol(letter, part), false)
    end
    for side in (:left, :right, :bottom, :top)
        shown = own_y && attributes[:yaxisposition] === side || own_x && attributes[:xaxisposition] === side
        set!(attributes, Symbol(side, :spinevisible), shown)
    end
    set!(attributes, :backgroundcolor, :transparent)
    return attributes
end

# In a grid of facets whose y axes are linked, only the outer panels show the y axis of the overlay
# `axisspecs`, and likewise for x.
function hide_inner_overlays!(axisspecs::AbstractMatrix, settings)
    rows, cols = size(axisspecs)
    function hide!(spec, letter)
        spec.kwargs[Symbol(letter, :ticklabelsvisible)] = false
        spec.kwargs[Symbol(letter, :ticksvisible)] = false
        spec.kwargs[Symbol(letter, :labelvisible)] = false
    end
    for row in 1:rows, col in 1:cols
        axisspecs[row, col] === nothing && continue
        spec = last(axisspecs[row, col])
        settings.hideydecorations && col != (spec.kwargs[:yaxisposition] === :right ? cols : 1) && hide!(spec, :y)
        settings.hidexdecorations && row != (spec.kwargs[:xaxisposition] === :top ? 1 : rows) && hide!(spec, :x)
    end
    return axisspecs
end

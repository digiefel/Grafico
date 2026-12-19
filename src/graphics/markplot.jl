# Marks of the user: a struct whose fields are filled from the mapping, drawn by a method of
# `visual` that returns layers, as any plot.

"""
    visual(plottype, arguments...; attributes...)

A layer that draws `plottype` with fixed `arguments`, as Makie's own functions take them:
`visual(Lines, [(0, 0), (1, 1)]; color = :gray)` or `visual(Text, 7, 25; text = "summer")`. It is
`data(...) * mapping(...) * visual(plottype; attributes...)` for a table that holds the arguments,
so it adds to other layers with `+` and draws the body of a mark.
"""
function visual(plottype::PlotType, arguments...; attributes...)
    isempty(arguments) && return visual(plottype; attributes...)
    any(_has_units, arguments) && return _placed_visual(plottype, arguments...; attributes...)
    columns = _constant_columns(arguments)
    names = ntuple(i -> Symbol(:argument, i), length(arguments))
    return data(NamedTuple{names}(columns)) * mapping(names...) * visual(plottype; attributes...)
end

# Corners with a unit, such as `(x + 4px, y)`, which Grafico places again whenever the limits or the
# size of the panel change.
_has_units(argument) = false
_has_units(m::Measure) = true
_has_units(corner::Tuple) = any(_has_units, corner)
_has_units(corners::AbstractVector) = !(corners isa Makie.VecTypes) && any(_has_units, corners)

_corners(points) = [(_measure(p[1]), _measure(p[2])) for p in points]
# A colour given as `(colour, alpha)` is one colour: Makie would read a tuple attribute of a list
# of polygons as one value for each polygon.
_placed_attribute(key, value) = value
_placed_attribute(key, value::Tuple) = key in (:color, :strokecolor) ? Makie.to_color(value) : value
_placed_style(attributes) = Style(; (k => _placed_attribute(k, v) for (k, v) in pairs(attributes))...)
_placed_visual(::Type{<:Poly}, corners; attributes...) =
    mark_layers(PrimitiveMark(:poly, _corners(corners), "", _placed_style(attributes)))
_placed_visual(::Type{<:Lines}, corners; attributes...) =
    mark_layers(PrimitiveMark(:lines, _corners(corners), "", _placed_style(attributes)))
_placed_visual(::Type{<:Makie.Text}, position::Tuple; text, attributes...) =
    mark_layers(PrimitiveMark(:text, _corners([position]), String(text), _placed_style(attributes)))
_placed_visual(::Type{<:Makie.Text}, x, y; attributes...) = _placed_visual(Makie.Text, (x, y); attributes...)
_placed_visual(plottype, arguments...; attributes...) =
    throw(ArgumentError("Only `Poly`, `Lines` and `Text` take positions with `px` or `rel`, not `$plottype`."))

# A vector argument gives one row per element, and any other argument the same value on every row.
_is_column(argument) = argument isa AbstractVector && !(argument isa Makie.VecTypes)
function _constant_columns(arguments)
    lengths = [length(a) for a in arguments if _is_column(a)]
    allequal(lengths) || throw(ArgumentError("The vector arguments of `visual` differ in length: $lengths."))
    rows = isempty(lengths) ? 1 : first(lengths)
    return map(a -> _is_column(a) ? map(verbatim, a) : fill(verbatim(a), rows), arguments)
end

# The mapped values of a mark, which `visual(::Mark)` turns into the layers that draw it.
Makie.@recipe_internal MarkPlot (rows,) begin
    "The type of the mark, a struct of the user."
    mark = Nothing
    "Fields of the mark that no scale changes, by name, given by `mapping` or by `visual`."
    fields = (;)
    visible = true
    inspectable = false
end

Makie.convert_arguments(::Type{<:MarkPlot}, positions::AbstractVector...) = (collect(zip(positions...)),)
Makie.convert_arguments(::Type{<:MarkPlot}, rows::AbstractVector{Tuple{}}) = (rows,)

_rows(fields::NamedTuple) = maximum((length(v) for v in values(fields) if v isa AbstractVector); init = 1)

# Named fields that go through a scale, as the same attributes do for a plot type.
const _SCALED_FIELDS = (:color, :markersize, :linewidth, :linestyle, :marker)

struct MarkVisual
    mark::Type
    constants::NamedTuple
end

"""
    visual(Mark; fields...)

Draw a mark of the type `Mark`, a struct of yours, as a plot type: `mapping(:lon, :lat; color =
:depth) * visual(BeachBall)`. The positions of the mapping fill the first fields of the struct, in
order, the named roles fill the fields of the same name, and `fields` gives fixed values. Roles named
as Makie attributes (`color`, `markersize`, `linewidth`, `linestyle`, `marker`) go through their
scales first, so `color` holds a colour. A method `visual(mark::Mark)` returns the layers that draw
one mark, such as `visual(Poly, shape; color = mark.color)`.

A field declared as a vector, such as `x::Vector`, takes the values of all the rows of a group, as
`Lines` does; otherwise the mark is drawn once for each row, as `Scatter` draws a marker for each.
"""
visual(mark::Type; fields...) = transformation(MarkVisual(mark, NamedTuple(fields)))

# A role that no scale changes reaches the mark as it is: a categorical one, which splits the rows
# into groups as any categorical role does, then gives its value to each row of its group.
function (m::MarkVisual)(input::ProcessedLayer)
    unscaled(key) = !(key in _SCALED_FIELDS) && hardcoded_mapping(key) === nothing
    named = map(pairs(input.named)) do (key, groups)
        unscaled(key) ? map(group -> Verbatim[verbatim(v) for v in group], groups) : groups
    end
    primary = copy(input.primary)
    sizes = _group_sizes(input)
    for key in collect(keys(primary))
        unscaled(key) || continue
        insert!(named, key, [Verbatim[verbatim(value) for _ in 1:n] for (value, n) in zip(primary[key], sizes)])
        delete!(primary, key)
    end
    return ProcessedLayer(input; plottype = MarkPlot, named, primary,
        attributes = merge(input.attributes, dictionary([:mark => m.mark, :fields => m.constants])))
end

# The number of rows of each group of a layer.
function _group_sizes(input::ProcessedLayer)
    columns = [input.positional..., values(input.named)...]
    isempty(columns) && return Int[]
    return map(length, first(columns))
end

plot_attribute_channels(::Type{<:MarkPlot}) =
    Pair{Any,Any}[:color => ColorChannel, :markersize => SizeChannel, :linewidth => LineWidthChannel,
                  :linestyle => LineStyleChannel, :marker => MarkerChannel]

# The fields of the mark join `fields`, the attribute of the recipe that holds them, so that the
# plots that draw the mark do not take them as their own attributes.
function to_entry(P::Type{MarkPlot}, p::ProcessedLayer, categoricalscales::Dictionary, continuousscales::Dictionary)
    entry = invoke(to_entry, Tuple{Any,ProcessedLayer,Dictionary,Dictionary}, P, p, categoricalscales, continuousscales)
    known = Makie.attribute_names(MarkPlot)
    named = NamedArguments()
    extra = Pair{Symbol,Any}[]
    for (key, value) in pairs(entry.named)
        key in known || key === :cycle ? insert!(named, key, value) : push!(extra, key => value)
    end
    fields = merge(get(named, :fields, (;)), NamedTuple(extra))
    named[:fields] = fields
    ## A mark placed by its fields alone, such as a line between two points, has one row for each
    ## value of its fields, and no positions.
    positional = isempty(entry.positional) ? Any[fill((), _rows(fields))] : entry.positional
    return Entry(P, positional, named)
end

# Each row's value of a field: the field of a group holds one value for all its rows.
_row_value(value::AbstractVector, row) = value[row]
_row_value(value, row) = value
_group_value(value::AbstractVector, rows) = value
_group_value(value, rows) = fill(value, rows)
# The value of a field that is not a vector, in a mark that holds a group: its first row's.
_single(value::AbstractVector) = first(value)
_single(value) = value

# The marks of the rows `rows`: one for each row, or one for the group when the first field of the
# struct is a vector. In a mark of a group, a field declared as a vector holds the values of all the
# rows, and any other field the value of the first row, as a colour of the group does.
function _marks(M::Type, rows, fields::NamedTuple)
    names = fieldnames(M)
    n = length(rows)
    positions = isempty(rows) ? 0 : length(first(rows))
    positional(i, row) = row[i]
    if !isempty(names) && fieldtype(M, first(names)) <: AbstractVector
        values = map(enumerate(names)) do (i, name)
            value = i <= positions ? [r[i] for r in rows] : _field(M, fields, name)
            fieldtype(M, name) <: AbstractVector ? _group_value(value, n) : _single(value)
        end
        return [M(values...)]
    end
    return map(1:n) do row
        values = map(enumerate(names)) do (i, name)
            i <= positions ? rows[row][i] : _row_value(_field(M, fields, name), row)
        end
        M(values...)
    end
end

function _field(M, fields, name)
    haskey(fields, name) && return fields[name]
    throw(ArgumentError("The mark `$M` has a field `$name`, which neither the mapping nor `visual` gives."))
end

# The Makie plots of the layers that draw one mark.
function _mark_plotspecs(layers)
    grid = spec(layers)
    axis = only(child for (_, child) in grid.content if child isa Makie.BlockSpec)
    return axis.plots
end

# Makie keeps a named tuple attribute as `Attributes`.
_named(fields::NamedTuple) = fields
_named(fields::Makie.Attributes) = (; (Symbol(k) => Makie.to_value(v) for (k, v) in fields)...)

function Makie.plot!(p::MarkPlot)
    specs = Makie.lift(p, p.rows, p.mark, p.fields) do rows, M, fields
        marks = _marks(M, rows, _named(fields))
        return reduce(vcat, (_mark_plotspecs(visual(mark)) for mark in marks); init = Makie.PlotSpec[])
    end
    Makie.plotlist!(p, specs)
    return p
end

# A mark appears in a legend as a circle with the colour and size of its roles.
legend_elements(T::Type{MarkPlot}, attributes, scale_args::MixedArguments) =
    [MarkerElement(color = _get(T, scale_args, attributes, :color, :black), marker = :circle,
        markersize = _get(T, scale_args, attributes, :markersize, 12))]

"""
    circle(x, y, r; n = 64)

The corners of a circle of radius `r` around `(x, y)`, for `visual(Poly, ...)` or
`visual(Lines, ...)`: `n` points on the circle, the first one again at the end. `r` can carry the
unit `px`, as in `circle(x, y, 8px)`, for a circle of 8 pixels at the data point `(x, y)`.
"""
circle(x, y, r; n::Int = 64) = [(x + r * cos(t), y + r * sin(t)) for t in range(0, 2π; length = n + 1)]

"""
    rectangle(x, y, w, h)

The four corners of a rectangle with its lower left corner at `(x, y)`, `w` wide and `h` high, for
`visual(Poly, ...)`. Each number can carry a unit, `px` or `rel`.
"""
rectangle(x, y, w, h) = [(x, y), (x + w, y), (x + w, y + h), (x, y + h)]

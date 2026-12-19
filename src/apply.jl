using ForwardDiff: ForwardDiff
using LinearAlgebra: diag, inv
using Measurements: Measurements, Measurement, measurement
using NonlinearSolve: LevenbergMarquardt, NonlinearLeastSquaresProblem, SciMLBase, solve
using Tables: Tables

# Computations on groups of rows: `apply(source => f => name)` runs `f` once for each group of a
# layer's rows, on whole columns, and gives a new table, a `Result`.

"""
    unnest(; name = values, ...) -> NamedTuple of vectors

Put the data of several items together in one table, with one column for each keyword. Each value
has one entry for each item, such as `items.device` or `items.data.V`. The entries of one item
broadcast together, as in a Julia expression: a column of the data of the item gives one row for
each of its entries, and a single value, such as the device of the item, repeats on each of those
rows.
"""
function unnest(; columns...)
    names = keys(columns)
    values = Tuple(Base.values(columns))
    isempty(values) && return NamedTuple()
    count = length(first(values))
    all(value -> length(value) == count, values) ||
        error("unnest: each value needs one entry per item; the lengths are $(map(length, values))")
    collected = [Any[] for _ in names]
    for index in 1:count
        rows = broadcast(tuple, (value[index] for value in values)...)
        for row in (rows isa Tuple ? (rows,) : rows), (column, entry) in zip(collected, row)
            push!(column, entry)
        end
    end
    return NamedTuple{Tuple(names)}(Tuple(identity.(column) for column in collected))
end

# The column of a layer's table that holds the place of each row's item in its input.
const ITEM = Symbol("#item")

"""
    unnest_items(items; columns...) -> NamedTuple of vectors

Build the table for a layer over `items`. Packages such as DataBrowserPlots specialize this hook to
attach item indices for workspace computations.
"""
unnest_items(_; columns...) = unnest(; columns...)

"""
    least_squares(curve, x, y, starts) -> (estimates, errors)

Fit `curve`, a function of x with its parameters as keywords, to the points `x`, `y`. `starts`
gives a starting value for each parameter. Returns the least-squares estimate of each parameter,
in the order of `starts`, and one standard error for each, from the covariance scaled by the
residuals.
"""
function least_squares(curve, x::Vector{Float64}, y::Vector{Float64}, starts::NamedTuple)
    names = keys(starts)
    residual(p, _) = curve.(x; NamedTuple{names}(Tuple(p))...) .- y
    problem = NonlinearLeastSquaresProblem(residual, collect(Float64, values(starts)))
    solution = solve(problem, LevenbergMarquardt())
    SciMLBase.successful_retcode(solution) || error("the fit did not converge ($(solution.retcode))")
    free = length(x) - length(names)
    free > 0 || error("$(length(x)) points cannot fit $(length(names)) parameters")
    J = ForwardDiff.jacobian(p -> residual(p, nothing), solution.u)
    covariance = inv(J' * J) * sum(abs2, solution.resid) / free
    return solution.u, sqrt.(max.(diag(covariance), 0.0))
end

"""
    fit(curve; points = 100, starts...)

A function of two columns, x and y, that fits `curve` to their points by least squares, as
`apply([:diameter, :height] => fit(power; a = 1.0, b = 0.5))` uses it. `curve(x; parameters...)`
is a function of x with its parameters as keywords, and the keywords `starts` give a first guess of
each parameter, by the same names. Inside `@plot`, `f = fit(power, :diameter, :height; a = 1.0, b =
0.5)` writes the same `apply`.

The function returns a named tuple: the fitted curve as the columns `x` and `y`, at `points` values
of x from the smallest x to the largest, and each parameter as a `Measurement`, the estimate with
its standard error, such as `b = 0.55 ± 0.01`. In `apply`, the curve takes the names of the two
columns the fit took, such as `diameter` and `height`, so the result draws on the axes of its rows.
"""
struct Fit{C}
    curve::C
    starts::NamedTuple
    points::Int
end
fit(curve; points::Integer = 100, starts...) = Fit(curve, NamedTuple(starts), Int(points))

function (fit::Fit)(x::AbstractVector, y::AbstractVector)
    kept = [i for i in eachindex(x, y) if x[i] isa Real && y[i] isa Real && isfinite(x[i]) && isfinite(y[i])]
    xs, ys = Float64.(x[kept]), Float64.(y[kept])
    estimates, errors = try
        least_squares(fit.curve, xs, ys, fit.starts)
    catch err
        error("Fitting $(nameof(fit.curve)): $(sprint(showerror, err))")
    end
    parameters = NamedTuple{keys(fit.starts)}(Tuple(measurement.(estimates, errors)))
    curve_x = collect(range(extrema(xs)...; length = fit.points))
    curve_y = fit.curve.(curve_x; NamedTuple{keys(fit.starts)}(Tuple(estimates))...)
    return (; x = curve_x, y = curve_y, parameters...)
end

# The code of the fit, such as `fit(power; a = 1.0, b = 0.5)`.
Base.show(io::IO, fit::Fit) = (print(io, "fit("); code(io, fit.curve); print(io, "; ",
    join(["$k = $(repr(v))" for (k, v) in pairs(fit.starts)], ", "), fit.points == 100 ? "" : ", points = $(fit.points)", ")"))

"""
    scaled(aesthetic)

The value of an aesthetic, such as `:x`, `:y` or `:color`, inside its scale: the logarithm of y on a
logarithmic axis, the place of a value in the colour map. `apply(scaled(:y) => mean)` takes the
mean of the y values as the axis places them, and its result is placed back on the axis: on a
logarithmic axis, that is the geometric mean. A named role reads an element of the plot type
instead of a row when the plot type makes elements of its own: `color = scaled(:y)` with
`visual(Hist)` colours each bar by its height.
"""
struct Scaled
    aesthetic::Any
end
scaled(aesthetic) = Scaled(aesthetic)
Base.show(io::IO, s::Scaled) = (print(io, "scaled("); show(io, s.aesthetic); print(io, ")"))

"""
    pixels(aesthetic)

The value of an aesthetic as it is drawn: a colour as `RGBAf`, a size in pixels. `strokecolor =
pixels(:color => darker)` gives each point an edge made from the colour of its fill, after the
colour scale has turned its value into a colour. `darker` takes one colour at a time.
"""
struct Pixels
    aesthetic::Any
end
pixels(aesthetic) = Pixels(aesthetic)
Base.show(io::IO, p::Pixels) = (print(io, "pixels("); show(io, p.aesthetic); print(io, ")"))

# The value of `scale` at `value`, or `NaN` where it has none, such as `log10` of a negative value.
scale_value(scale, value) = try
    scale(value)
catch err
    err isa DomainError ? NaN : rethrow()
end

# The function that places a value computed after `scale`, the function of an axis, back on that
# axis, such as `exp10` for `log10`.
function unscaled(scale)
    scale === identity && return identity
    inverse = Makie.inverse_transform(scale)
    inverse === nothing && error("The scale's function $scale has no inverse, so a value computed in its space cannot be placed back")
    return inverse
end

# The column a value of `mapping` names: `:R` in `:R`, in `:R => "R (Ω)"` and in `:R => f => "R"`.
column(value) = value isa Pair ? column(first(value)) : value

# The category a group's value gives in a role: the value after the role's transformation, as in
# `:Chip => uppercase => "chip"` and `(:I => abs) => "|I|"`.
category(value, raw) = !(value isa Pair) ? raw : first(value) isa Pair ? category(first(value), raw) :
    last(value) isa Function ? last(value)(raw) :
    last(value) isa Pair && first(last(value)) isa Function ? first(last(value))(raw) : raw

# The roles of `named` that divide the rows of `columns` into groups: `group`, and the roles of
# categories, such as `color = :species`. A role of numbers, such as a continuous color, does not
# divide the rows.
grouping(named::Vector, columns) = Pair{Symbol,Any}[role => value for (role, value) in named
    if column(value) isa Symbol && haskey(columns, column(value)) &&
       (role === :group || !all(v -> v isa Number || ismissing(v), columns[column(value)]))]

"""
A table that a line of a plot computed, such as the result of `apply`: its columns, and the
mapping of the roles that its columns had in the rows it came from. A result is a layer:
`c * visual(VLines)` draws it with that mapping, and `mapping(c.x, c.y) * visual(Lines)` reads its
columns by name. It is a Tables.jl table.
"""
struct Result
    ## The columns, by name.
    table::NamedTuple
    ## The values the rows mapped to positions, such as `:diameter`, for those of its columns.
    positional::Vector{Any}
    ## The named roles of its columns, such as `:color => :species`.
    named::Vector{Pair{Symbol,Any}}
    ## The columns that tell its groups apart, such as `:species`.
    keys::Vector{Symbol}
end

# A column, such as `c.diameter`.
Base.getproperty(result::Result, name::Symbol) = getfield(result, :table)[name]
Base.propertynames(result::Result) = keys(getfield(result, :table))
Base.length(result::Result) = isempty(getfield(result, :table)) ? 0 : length(first(getfield(result, :table)))
Tables.istable(::Type{Result}) = true
Tables.columnaccess(::Type{Result}) = true
Tables.columns(result::Result) = getfield(result, :table)

function Base.show(io::IO, ::MIME"text/plain", result::Result)
    table = getfield(result, :table)
    rows = length(result)
    println(io, "Result with $rows rows")
    shown = min(rows, 6)
    cell(v) = v isa AbstractFloat ? string(round(v; sigdigits = 4)) : v isa Measurement ?
        string(round(Measurements.value(v); sigdigits = 4), " ± ", round(Measurements.uncertainty(v); sigdigits = 2)) : string(v)
    cells = [[string(name); [cell(table[name][row]) for row in 1:shown]] for name in keys(table)]
    widths = [maximum(length, column) for column in cells]
    for line in 1:(shown + 1)
        print(io, " ", join((rpad(cells[c][line], widths[c]) for c in eachindex(cells)), "  "))
        line == 1 || line <= shown ? println(io) : nothing
        line == 1 && println(io, " ", join((repeat("─", w) for w in widths), "  "))
    end
    rows > shown && print(io, "\n ⋮ $(rows - shown) more rows")
end
Base.show(io::IO, result::Result) = print(io, "Result(", join(keys(getfield(result, :table)), ", "), ")")

# For each group of `result`, the values of its columns that are the same on all of the group's
# rows, such as a fitted parameter: one named tuple for each group.
function group_values(result::Result)::Vector{NamedTuple}
    table, keyed = getfield(result, :table), getfield(result, :keys)
    rows = length(result)
    keys_of(row) = Tuple(table[k][row] for k in keyed)
    order = unique(keys_of.(1:rows))
    map(order) do key
        members = [row for row in 1:rows if keys_of(row) == key]
        constant = [name => table[name][first(members)] for name in Base.keys(table)
            if all(row -> isequal(table[name][row], table[name][first(members)]), members)]
        (; constant...)
    end
end

"""
    apply(source => f => name, ...)
    apply(f)

Run `f` once for each group of rows of a layer, on whole columns, and give a new table. The groups
are the rows with equal values in the roles of categories, such as `color = :species`, and in
`group`; without such roles, `f` runs once on all rows.

The source is a column, such as `:diameter`, several columns, such as `[:diameter, :height]`, which
`f` takes as separate arguments, or the value of an aesthetic in its scale, such as `scaled(:y)`.
`apply(f)` passes the group's rows as the kind of table given to `data`: for a vector of named
tuples, the vector of the group's rows, so `apply(rows -> argmax(row -> row.height, rows))` gives the
tallest tree of each group. What `f` returns decides the table:

  - a single value, such as the number of `mean`, gives one row for each group;
  - a vector gives one value for each row of the group, and the table keeps the group's other
    columns;
  - a named tuple gives its own columns, and a single value in it repeats on each row; a row of the
    group is such a named tuple, and gives a table of one row;
  - a vector of rows, such as `[(answer = a, share = 0.5) for a in answers]`, gives those rows.

`name` names the column of a single value or of a vector. Without it, the column takes the name of
the source, as `apply(:diameter => mean)` gives the column `diameter`. The table also has the
columns of the group's roles, such as `species`, and keeps their roles, except `group`, which only
splits the rows: the result draws as a layer with them, as `c * visual(VLines)`.
"""
struct Apply
    computations::Vector{Any}
end
apply(computations...) = Apply(collect(Any, computations))

Base.show(io::IO, a::Apply) = (print(io, "apply("); join(io, (sprint(code_of_computation, c) for c in a.computations), ", "); print(io, ")"))
code_of_computation(io, c::Pair) = (code_of_computation(io, first(c)); print(io, " => "); code_of_computation(io, last(c)))
code_of_computation(io, c::Function) = code(io, c)
code_of_computation(io, c) = show(io, c)

# An `apply` is a step of a layer, as `mapping(:x) * apply(:x => mean) * visual(VLines)` writes it.
Base.:*(layer::AbstractAlgebraic, step::Apply) = layer * transformation(step)
Base.:*(step::Apply, layer::AbstractAlgebraic) = transformation(step) * layer

# The source, the function and the name of one computation of `apply`.
function parts(computation)
    computation isa Pair || return (nothing, computation, nothing)
    source, rest = first(computation), last(computation)
    rest isa Pair && return (source, first(rest), last(rest) isa AbstractString ? Symbol(last(rest)) : last(rest))
    return (source, rest, nothing)
end

# The value of an aesthetic in the rows of a group, for `scaled`: the value its role maps, after
# the function of its axis.
function aesthetic_value(aesthetic::Symbol, columns, rows, positional::Vector, named::Vector, axes)
    index = findfirst(==(aesthetic), (:x, :y, :z))
    value = index !== nothing ? (index <= length(positional) ? positional[index] : nothing) :
        get(Dict(named), aesthetic, nothing)
    value === nothing && error("scaled(:$aesthetic) reads the aesthetic $aesthetic, which the layer does not map")
    raw = category.(Ref(value), columns[column(value)][rows])
    scale = index === nothing ? identity : get(get(axes, aesthetic, (;)), :scale, identity)
    return scale_value.(Ref(scale), raw), unscaled(scale), column(value)
end

# The arguments of `f` for the rows `rows` of `columns`, the function that places a value back in
# data space, and the name its column takes without a name.
function arguments(source, columns, rows, positional, named, axes, form = Tables.columntable)
    ## The whole group, as the kind of table that was given.
    source === nothing && return (form((; (name => columns[name][rows] for name in keys(columns))...)),), identity, nothing
    source isa Symbol && return (columns[source][rows],), identity, source
    source isa AbstractVector && return Tuple(columns[s][rows] for s in source), identity, nothing
    source isa Tuple && return Tuple(columns[s][rows] for s in source), identity, nothing
    if source isa Scaled
        values, back, name = aesthetic_value(source.aesthetic, columns, rows, positional, named, axes)
        return (values,), back, name
    end
    error("apply takes a column, such as :x, several columns, such as [:x, :y], or scaled(:y); not $source")
end

# The columns of a value of `f` that is a table of its own: a named tuple of columns, a single row,
# or a vector of rows. Any other value gives `nothing`.
own_columns(value::NamedTuple) = value
own_columns(value::AbstractVector{<:NamedTuple}) = Tables.columntable(value)
own_columns(_) = nothing

# A fit gives its curve in the columns it took, such as `diameter` and `height` for
# `apply([:diameter, :height] => fit(...))`, so its result keeps the roles of those columns.
in_source_columns(f::Fit, value::NamedTuple, source::AbstractVector) =
    (; (k === :x ? source[1] => v : k === :y ? source[2] => v : k => v for (k, v) in pairs(value))...)
in_source_columns(f::Coded, value, source) = in_source_columns(f.f, value, source)
in_source_columns(_, value, _) = value

# The table of one group: the values the computations of `step` give for the rows `rows` of
# `columns`, with the group's `key` columns.
function group_table(step::Apply, columns, rows::Vector{Int}, key::NamedTuple, positional, named, axes, form)::NamedTuple
    per_row = false
    computed = map(step.computations) do computation
        source, f, name = parts(computation)
        args, back, default = arguments(source, columns, rows, positional, named, axes, form)
        value = in_source_columns(f, f(args...), source)
        table = own_columns(value)
        table === nothing || return table
        per_row |= value isa AbstractVector
        target = something(name, default, Some(nothing))
        target === nothing && error("Name the value of $(sprint(code_of_computation, computation)), as `=> :name`: its source has several columns")
        placed = value isa AbstractVector ? back.(value) : back(value)
        return NamedTuple{(target,)}((placed,))
    end
    merged = merge(computed...)
    lengths = [v isa AbstractVector ? length(v) : 1 for v in values(merged)]
    if per_row
        ## A vector for each row keeps the other columns of the rows.
        all(==(length(rows)), lengths[[v isa AbstractVector for v in values(merged)]]) ||
            error("apply: a vector has one value for each row of its group; this group has $(length(rows)) rows, the vectors have $(lengths)")
        base = (; (name => columns[name][rows] for name in keys(columns))...)
        return merge(base, (; (k => (v isa AbstractVector ? v : fill(v, length(rows))) for (k, v) in pairs(merged))...))
    end
    count = maximum(lengths; init = 1)
    all(l -> l == 1 || l == count, lengths) || error("apply: the columns of a named tuple have different lengths: $lengths")
    filled = (; (k => (v isa AbstractVector ? collect(v) : fill(v, count)) for (k, v) in pairs(merged))...)
    return merge((; (k => fill(v, count) for (k, v) in pairs(key))...), filled)
end

# The result of `step` over `columns`, a table whose columns `positional` and `named` map: one
# table for each group of rows, put together. `axes` holds the settings of the x and y scales.
function Result(step::Apply, columns::NamedTuple, positional::Vector, named::Vector; axes = (;), form = Tables.columntable)::Result
    roles = grouping(named, columns)
    ## A group is the rows with equal values of the roles, each read as the role reads it: with
    ## `group = :diameter => bin`, the rows of one bin. The key column holds that value.
    keyed = unique(Symbol[column(v) for (_, v) in roles])
    readers = [roles[findfirst(((_, v),) -> column(v) === k, roles)][2] for k in keyed]
    count = isempty(columns) ? 0 : length(first(columns))
    keys_of(row) = NamedTuple{Tuple(keyed)}(Tuple(category(v, columns[k][row]) for (k, v) in zip(keyed, readers)))
    ## The groups in the order of their first rows, so a result keeps the order of the data.
    groups = unique(keys_of.(1:count))
    tables = [group_table(step, columns, [row for row in 1:count if keys_of(row) == key], key, positional, named, axes, form)
              for key in groups]
    names = unique(reduce(vcat, [collect(keys(t)) for t in tables]; init = Symbol[]))
    all(t -> Set(keys(t)) == Set(names), tables) || error("apply: each group gives the same columns")
    table = (; (name => identity.(reduce(vcat, [t[name] for t in tables]; init = Any[])) for name in names)...)
    ## The result keeps the roles of the columns it has. A role of a column that the rows lack, such
    ## as `:share` in `apply(:count => share => :share) * mapping(:share)`, waits for a later
    ## computation to make it. Positions stop at the first column the result dropped.
    keeps(value) = column(value) isa Symbol && (haskey(table, column(value)) || !haskey(columns, column(value)))
    kept = Any[]
    for value in positional
        (value !== nothing && keeps(value)) || break
        push!(kept, value)
    end
    ## `group` only splits the rows for the computation.
    carried = Pair{Symbol,Any}[role => value for (role, value) in named if role !== :group && keeps(value)]
    return Result(table, kept, carried, keyed)
end

# A result draws as a layer: its table, with the mapping of its columns' roles.
layer_of(result::Result) = data(getfield(result, :table)) *
    mapping(getfield(result, :positional)...; getfield(result, :named)...)

Base.:*(result::Result, layer::AbstractAlgebraic) = layer_of(result) * layer
Base.:*(layer::AbstractAlgebraic, result::Result) = layer * layer_of(result)
Base.:*(result::Result, step::Apply) = layer_of(result) * step

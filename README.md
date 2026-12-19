<!-- Written by docs/make_readme.jl from docs/README.jl: edit that file, not this one. -->

# Grafico.jl

`Grafico` builds plots on top of `Makie` and `Makie.SpecApi`. You describe what to draw with *layers*, pieces of a plot that pair data, column mappings, analyses, and Makie plot types. A plot that has its data displays as a `Makie.Figure`, in the REPL, in a notebook and in this README. The [gallery](examples/gallery/README.md) shows common plots, each written as one Grafico plot.

## Layers

A layer starts with `data(rows)`, where `rows` is any table or vector of named tuples, and `mapping(x, y; ...)`, which names the columns that drive positions and visual roles such as `color`, `marker`, or `linestyle`. Multiplying by `visual(PlotType)` chooses a Makie plot type:

````julia
using Grafico, CairoMakie

weather = [
    (month = m, temperature = round(base + swing * sin(2π * (m - 4) / 12); digits = 1),
     rainfall = round(max(0, rain * (1.2 + cos(2π * (m - 1) / 12)) + 7 * sin(2m)); digits = 1),
     wind = 2π * m / 12 + offset, city = city)
    for (city, base, swing, rain, offset) in (("Oslo", 6.0, 9.0, 60.0, 0.0), ("Rome", 16.0, 8.0, 50.0, 1.0),
                                              ("Lima", 19.0, 3.0, 8.0, 2.0))
    for m in 1:12
]

plt = data(weather) * mapping(:month => "Month", :temperature => "Temperature (°C)"; color = :city) *
      (visual(Scatter; markersize = 8) + visual(Lines))

plt
````
![](docs/readme/README-2.png)

Adding two layers with `+` draws both on the same axes. Multiplying a plot by *settings*, plot-wide rules for scales, coordinates and the legend, applies them to the whole plot, and multiplying it by a Makie `Theme` sets its appearance. The order of the settings does not matter:

````julia
styled = plt *
    scales(color = (; palette = [:seagreen, :darkorange, :purple])) *
    coord(y = (; limits = (-10, 30))) *
    legend(position = :bottom) *
    Theme(Axis = (; xgridvisible = false))
````
![](docs/readme/README-4.png)

### Automatic Makie aesthetics

`Grafico` inspects `Makie.attribute_names(PlotType)` to find which visual roles a Makie plot type accepts, such as `color`, `strokecolor`, `marker`, `markersize`, `linestyle`, `linewidth`, `dodge`, `stack`, and `side`. Call `show_aesthetics(PlotType)` in the REPL to see the positional and keyword mappings for any Makie plot type:

````julia
show_aesthetics(LineSegments)
show_aesthetics(Violin)
````

````
Aesthetic mappings for `LineSegments` (attributes from `Makie.attribute_names(LineSegments)`):

With 1 positional argument:
 - 1 → Y
 - color → Color
 - linestyle → LineStyle
 - linewidth → LineWidth

With 2 positional arguments:
 - 1 → X
 - 2 → Y
 - color → Color
 - linestyle → LineStyle
 - linewidth → LineWidth

With 3 positional arguments:
 - 1 → X
 - 2 → Y
 - 3 → Z
 - color → Color
 - linestyle → LineStyle
 - linewidth → LineWidth
Aesthetic mappings for `Violin` (attributes from `Makie.attribute_names(Violin)`):

With 1 positional argument:
 - 1 → Y
 - color → Color
 - strokecolor → Color
 - mediancolor → Color
 - medianlinewidth → LineWidth
 - side → ViolinSide
 - dodge depends on orientation: horizontal → DodgeY, vertical → DodgeX

With 2 positional arguments:
 - 1 depends on orientation: horizontal → Y, vertical → X
 - 2 depends on orientation: horizontal → X, vertical → Y
 - color → Color
 - strokecolor → Color
 - mediancolor → Color
 - medianlinewidth → LineWidth
 - side → ViolinSide
 - dodge depends on orientation: horizontal → DodgeY, vertical → DodgeX

With 3 positional arguments:
 - 1 → X
 - 2 → Y
 - 3 → Z
 - color → Color
 - strokecolor → Color
 - mediancolor → Color
 - medianlinewidth → LineWidth
 - side → ViolinSide
 - dodge depends on orientation: horizontal → DodgeY, vertical → DodgeX

````

## The `@plot` macro and item paths

`@plot` writes a multi-layer plot block where each line inherits the header's data and mappings. A line that cannot show one of the header's roles leaves that role out; for example, `visual(Lines)` ignores `markersize` when the header maps it. Prefixing a line with `@invisible` keeps the line in the declaration without drawing it:

````julia
climate = @plot data(weather) * mapping(:month, :temperature; color = :city, markersize = :rainfall) begin
    visual(Scatter)
    visual(Lines)
    @invisible mapping(:month, :rainfall) * visual(BarPlot)
    legend(color = "$(:city)")
end

# Without @plot, the same plot is a sum of lines over the header. The hidden line is left out, and
# the legend text, which reads each entry's city, has no equivalent:
# data(weather) * mapping(:month, :temperature; color = :city, markersize = :rainfall) *
#     (visual(Scatter) + visual(Lines))

climate
````
![](docs/readme/README-8.png)

When you omit `data(...)`, `@plot` produces a *declaration*, a plot template that takes its items when you multiply it by `data(items)`. Inside `mapping`, a dotted symbol such as `:data.day` reads the field `day` of `:data` from each item, while a plain symbol such as `:plant` reads a per-item value and repeats it across the points of `:data.day`:

````julia
items = (
    plant = ["basil", "mint", "thyme"],
    data = (
        day = [[0, 7, 14, 21], [0, 7, 14, 21], [0, 7, 14, 21]],
        height = [[2.0, 5.5, 11.0, 16.5], [3.0, 7.0, 10.5, 12.0], [1.5, 2.5, 4.0, 5.5]],
    ),
)

growth = @plot mapping(:data.day => "Day", :data.height => "Height (cm)"; color = :plant) begin
    visual(Scatter)
    visual(Lines)
end

data(items) * growth
````
![](docs/readme/README-10.png)

An expression such as `maximum(:data.height)` computes one summary number for each item:

````julia
tallest = @plot mapping(:plant, maximum(:data.height) => "Final height (cm)") * visual(BarPlot)
data(items) * tallest
````
![](docs/readme/README-12.png)

### Multiple vertical series and secondary axes

A mapping can place several series on the vertical axis with `y`, `y2`, `y3`, and so on. `ydims()` maps the series identity to a visual role such as `color`, `marker`, or `linestyle`:

````julia
oslo = filter(row -> row.city == "Oslo", weather)

feels = @plot data(oslo) * mapping(; x = :month, y = :temperature => "Air", y2 = (:temperature => t -> t - 4) => "Feels like", color = ydims()) begin
    visual(Lines)
end

feels
````
![](docs/readme/README-14.png)

Giving `y2` its own entry in `scales` or `coord` draws `y2` against a right-hand vertical axis with its own scale and label:

````julia
two_axes = @plot data(oslo) * mapping(; x = :month, y = :temperature => "Temperature", y2 = :rainfall => "Rainfall", color = ydims()) begin
    visual(Lines)
    scales(y = (; label = "Temperature (°C)"), y2 = (; label = "Rainfall (mm)"))
end

two_axes
````
![](docs/readme/README-16.png)

## Computing on groups of rows

A line such as `m = mean(:temperature)` computes on groups of rows. The roles that hold categories, such as `color = :cup`, make the groups: here one group for each cup. `mean` runs once for each group, on that group's whole column `temperature`, and `m` becomes a table with one row for each cup, a *result*. Later lines read its columns by name, such as `m.temperature`. Outside `@plot`, the same line is `apply(:temperature => mean)`.

A computation can be any Julia function. Here a cup of tea and a cup of coffee cool down in a room at 20 °C, and `cooling_fit` fits the curve `cooling` to the minutes and temperatures of one cup by least squares, with [CurveFit.jl](https://docs.sciml.ai/CurveFit/stable/). It returns the fitted curve in the columns `minute` and `temperature`, so `f * visual(Lines)` draws the curve on the same axes as the points. It also returns the cooling rate `k` and its standard error `k_error`, which the legend writes:

````julia
using Statistics: mean, std
using CurveFit: NonlinearCurveFitProblem, solve
using StatsAPI: stderror

cups = [(minute = t, temperature = round(20 + drop * exp(-rate * t) + 0.6 * sin(3t + drop); digits = 1), cup = cup)
        for (cup, drop, rate) in (("tea", 70.0, 0.08), ("coffee", 65.0, 0.05)) for t in 0:2:40]

cooling(p, t) = @. 20 + p[1] * exp(-p[2] * t)          # p holds the starting excess T0 and the rate k

function cooling_fit(minute, temperature)
    curve = solve(NonlinearCurveFitProblem(cooling, [60.0, 0.1], minute, temperature))
    t = range(extrema(minute)...; length = 100)
    return (; minute = t, temperature = cooling(curve.u, t), k = curve.u[2], k_error = stderror(curve)[2])
end

fitted = @plot data(cups) * mapping(:minute => "Minute", :temperature => "Temperature (°C)"; color = :cup) begin
    visual(Scatter)
    f = cooling_fit(:minute, :temperature)
    f * visual(Lines)
    legend(color = "$(:cup): k = $(round(f.k; digits = 3)) ± $(round(f.k_error; sigdigits = 1)) per minute")
end

fitted
````
![](docs/readme/README-18.png)

What the function returns decides the shape of the result: a single value gives one row for each group, and a named tuple gives one column for each of its names. Here `spread` returns the mean and the standard deviation of a group's temperatures. The colour makes a group of each city, and `group = :month` splits each city by month, so `spread` gets the four temperatures of one city in one month. `s` keeps the mapping of the plot for the columns it has, so `s * visual(ScatterLines)` draws the month on x and the mean temperature on y, in the colour of its city:

````julia
years = [(row..., year = y, temperature = row.temperature + 1.5 * sin(3y + row.month)) for row in weather for y in 2021:2024]

spread(t) = (; temperature = mean(t), sd = std(t))

summary_plot = @plot data(years) * mapping(:month, :temperature; color = :city, group = :month) begin
    s = spread(:temperature)
    s * visual(ScatterLines)
    mapping(s.month, s.temperature, s.sd) * visual(Errorbars)
end

# Without @plot:
# data(years) * mapping(:month, :temperature; color = :city, group = :month) *
#     apply(:temperature => spread) *
#     (visual(ScatterLines) + mapping(:sd) * visual(Errorbars))

summary_plot
````
![](docs/readme/README-20.png)

## Graphic marks

For custom diagrams, annotations, and data-driven glyphs, `Grafico` provides *graphic marks*, geometric primitives that combine with 2D transforms and styles using `*` and `+` (inspired by `Vizagrams.jl`):

- Primitives: `CircleMark(; r, x, y)`, `RectMark(; w, h, x, y)`, `PolygonMark(points)`, `LineMark(points)`, `Segment(p1, p2)`, `ArrowMark(p1, p2)` (its head stays 10 px long), `TextMark(text; x, y)`, `SectorMark(r, θ1, θ2; r_inner)` (or `Wedge`), and `RibbonMark(points, widths)`
- Spatial algebra: `boundingbox(mark)`, `anchor(mark, :bottom)` (positions: `:center`, `:bottom`, `:top`, `:left`, `:right`, `:bottom_left`, `:top_right`), `beside(a, b; spacing)`, `above(a, b; spacing)`, and `atop(a, b)`
- Transforms: `T(dx, dy)` (translation), `U(sx, sy)` or `U(s)` (scaling), and `R(θ)` (counterclockwise rotation in radians)
- Shapes over the whole panel: `VSpanMark(xmin, xmax)`, `HSpanMark(ymin, ymax)`, `VLineMark(x)` and `HLineMark(y)`
- Units inside a plot: `0.5rel` for fractions of the panel and `14px` for pixels ([Units inside a plot](#units-inside-a-plot))
- Styling: `Style(; color, strokecolor, strokewidth, linestyle, linewidth, alpha)`

Multiplying a transform or `Style` on the left applies it to every primitive in a mark tree, and `+` superimposes marks:

````julia
badge = T(1.5, 2.0) * (
    Style(color = (:crimson, 0.25), strokecolor = :crimson, strokewidth = 2) * CircleMark(r = 0.35) +
    R(π / 4) * U(0.4) * Style(color = :royalblue) * RectMark(w = 1.0, h = 0.3) +
    T(0.0, 0.55) * Style(color = :black) * TextMark("target"; fontsize = 14)
)

badge
````
![](docs/readme/README-22.png)

Using `anchor`, `above`, and `beside`, you can build a diagram whose parts are placed relative to each other, and then move the whole of it. Here a bar 10 °C tall, with its label above it, stands below the curves as a scale bar:

````julia
bar = anchor(RectMark(w = 0.15, h = 10.0), :bottom)
scale_bar = above(TextMark("10 °C"; fontsize = 12), bar; spacing = 0.5)

scatter_layer = data(weather) * mapping(:month, :temperature; color = :city) * visual(Scatter)
scatter_layer + T(6.5, -3.0) * scale_bar
````
![](docs/readme/README-24.png)

You can also add a mark directly onto any plot with `plt + badge`, or map a function `(x, y, ...) -> mark` over the rows of a layer with `visual(f)`:

````julia
glyphs = data(weather) * mapping(:month, :temperature, :wind; color = :city) *
    visual((month, temperature, wind) -> T(month, temperature) * R(wind) * ArrowMark((0, 0), (24px, 0)))

glyphs
````
![](docs/readme/README-26.png)

### Units inside a plot

A mark can also be a line of `@plot`. It is then drawn once, in the panel, and takes neither the data nor the mapping of the header. A number of a mark is a value on the axis. Inside a plot, a number can also carry a unit, written right after it: `0.85rel` is 85 % of the panel, from its left or bottom edge, and `14px` is 14 pixels, the unit of `fontsize`. For a variable, write `w * rel` or `w * px`.

````julia
time = collect(0.0:0.25:6.0)
df = (; time, signal = 1.6 .* exp.(-(time .- 4.2) .^ 2) .+ 0.2, angle = 0.25 .* time)

scalebar = Segment((0, 0), (1, 0); linewidth = 3) + T(0.5, 0) * T(0, 4px) * TextMark("1 s"; align = (:center, :bottom))

marked = @plot data(df) * mapping(:time, :signal) begin
    visual(Lines)
    T(4.2, 1.6) * TextMark("peak")                       # at a point of the data
    T(0.85rel, 0.06rel) * scalebar                       # in the corner of the panel, 1 s long
    mapping(:time, :signal, :angle) *
        visual((x, y, θ) -> T(x, y) * R(θ) * Segment((0, 0), (14px, 0)))   # 14 px long, once per row
    VSpanMark(3, 5)                                      # from x = 3 to 5, over the whole height
    VSpanMark(0rel, 1)                                   # from the left edge of the panel to x = 1
end

marked
````
![](docs/readme/README-28.png)

Grafico computes the points of these marks again whenever the limits or the size of the panel change, so the scale bar stays in its corner when you zoom. Within it, the bar keeps its length of 1 on the axis, and the label stays 4 px above its middle: a `T` that comes later, on the right, moves from the place set by the `T` on its left. Besides `VSpanMark`, the shapes `HSpanMark`, `VLineMark` and `HLineMark` span the whole panel, as Makie's `vspan!`, `hspan!`, `vlines!` and `hlines!` do.

The limits of the axes include a coordinate of a mark only when it is a value on the axis. So the scale bar and the band from the left edge never widen the limits.

## Composing multi-panel figures

Any two plots (or graphic marks) combine side by side with `a | b` (`hcat`), top to bottom with `a / b` (`vcat`), or in a grid with `[a b; c d]`:

````julia
left_panel  = data(weather) * mapping(:month, :temperature; color = :city) * visual(Lines)
right_panel = data(weather) * mapping(:month, :rainfall; color = :city) * visual(Lines)
bottom_bar  = data(weather) * mapping(:city, :rainfall => "Mean rainfall (mm)"; color = :city) * apply(:rainfall => mean) * visual(BarPlot)

(left_panel | right_panel) / bottom_bar
````
![](docs/readme/README-30.png)

## Reactive figures with `Observable`s and `@manipulate`

Every plot in `Grafico` compiles to a declarative `Makie.SpecApi.GridLayout` through `spec(plot)` (or `spec(declaration, input)`). When you pass a `Makie.Observable` to `figure`, Makie diff-updates the existing axes and plots in place whenever the observable changes:

````julia
live_rows = Observable(weather[1:12])
live_plot = data(live_rows) * mapping(:month, :temperature; color = :city) * visual(ScatterLines)
fig = figure(live_plot)

# Updating the observable updates `fig` in place:
live_rows[] = weather
fig
````
![](docs/readme/README-32.png)

For quick interactive exploration, `@manipulate` builds a `Makie.Figure` with sliders for numeric ranges, toggles for booleans, and drop-down menus for other collections, and updates the plot in place as you move the controls:

````julia
@manipulate for power in 1.0:0.1:3.0, show_scatter in (true, false), palette in [:viridis, :plasma]
    curve_rows = [(x = x, y = c * x^power, group = c) for c in (1.0, 2.0, 3.0) for x in 0.0:0.2:3.0]
    shown = show_scatter ? visual(Lines) + visual(Scatter) : visual(Lines)
    data(curve_rows) * mapping(:x, :y; color = :group) * shown * scales(color = (; colormap = palette))
end
````
![](docs/readme/README-34.png)

## Editing a plot and printing its code

A plot is a value of type `Graphic`, and `repr(plot)` prints `@plot` code that makes it again. The
editing functions each give a new plot with one part changed: a line, given by its place among the
lines of the block or, for a named line such as `f = apply(...)`, by its name `:f`, a mapping, a
scale, the legend, the theme and the other settings.

````julia
plot = @plot data(weather) * mapping(:month, :temperature) begin
    visual(Scatter)
end
plot = Grafico.set_visual(plot, 1, :color, :red)
plot = Grafico.add_line(plot, T(7, 25) * TextMark("summer"))
plot = Grafico.set_legend(plot, :position, :top)
print(repr(plot))
````

````
@plot data(weather) * mapping(:month, :temperature) begin
    visual(Scatter; color = :red)
    T(7, 25) * TextMark("summer")
    legend(position = :top)
end
````

A table of data or a function prints as the code that gave it in the `@plot` block, such as
`data(weather)` or `:temperature => (t -> 1.8t + 32)`, even when `weather` is a variable inside a function. One made
outside a `@plot` block has no code, and prints as a comment that says what it is, such as
`data(#= table with columns month, temperature, city =#)`. Also, `Grafico.graphic(fig)` gives the `Observable` of the plot drawn by a figure:
setting it to an edited plot draws the new plot in the same figure, and the editor panel of the
WgpuMakie viewer works this way. For a mark, `Grafico.mark_handles(mark)` lists the points that an
editor drags and `Grafico.move_mark(mark, handle, x, y)` moves one of them.

## Complete charts in graphic compositions

`T` and `U` also place a complete chart, including its axes and guides. `a + b`
combines the layers of two charts in one chart;
`T(0, 0) * a + T(0.55, 0.55) * U(0.4) * b` places a smaller independent chart
over the first. A chart written in place needs parentheses, as in
`T(0.55, 0.55) * (data(weather) * mapping(:month, :temperature))`. Coordinates describe the chart's outer rectangle in its parent
frame: `(0, 0)` is the lower left and `(1, 1)` the upper right.

Placement can be an ordinary Observable:

````julia
t = collect(0.0:0.02:10.0)
signal = data((; t, y = sin.(4t) .* exp.(-t ./ 4))) * mapping(:t, :y) * visual(Lines)

window = Observable((0.0, 10.0))
placement = Observable(T(0, 0) * U(1))
detail = signal * coord(x = (limits = window,))
fig = figure(signal + placement * detail)

story = Grafico.plan(sequence(
    to(window => (2.0, 3.0)),
    to(placement => T(0.55, 0.55) * U(0.4); duration = 1.4),
))
````

![The detail zooms in and then shrinks into an inset](docs/readme/inset.gif)

The zoom remains in the detail as it shrinks into the inset. Moving and resizing
retain the native Makie axes and plots without repeating the scientific analyses.
Makie measures the decorations and lays out the chart at its new size, keeping its
theme and text size. An ordinary host remains part of its parent's axis linking
and guide hiding; the placed chart keeps its independent coordinates.

`beside(a, b)` and `above(a, b)` also compose complete charts. A diagram expands its initial frame to enclose charts beyond the unit
square, then keeps that frame fixed during playback. An overlay uses its host's
measured outer bounds, including the native decorations.

The current chart placement backend supports positive rectangular translation and
resizing of 2D layouts. It reports an error for whole-chart rotation, reflection,
or 3D layout placement. Primitive marks retain their affine transforms.

## Observable inputs and panel composition

`data` accepts an `Observable` table or a named tuple with Observable columns.
Mappings may contain Observable selectors or transformations. Plot attributes
such as `visual(Lines; color=colour)` keep their Observable connections through
SpecApi compilation. Coordinate settings such as
`coord(x=(limits=window,))` update the axes without rerunning analyses.

````julia
readings = Observable((t=[0.0,1.0,2.0], y=[1.0,2.0,1.5]))
colour = Observable(:navy)
window = Observable((0.0,2.0))
curve = data(readings) * mapping(:t,:y) * visual(Lines; color=colour)
curve = curve * coord(x=(limits=window,))
comparison = Observable{Any}(curve)
fig = figure([curve comparison; nothing curve])
readings[] = (t=[0.0,1.0,2.0], y=[2.0,4.0,3.0])
colour[] = :crimson
window[] = (0.5,1.5)
fig
````
![](docs/readme/README-41.png)

Each panel compiles its own data-dependent description. Updating one child
does not reevaluate the analyses of static sibling panels. `nothing` reserves
an empty cell and creates no axis. Observable children can be replaced by new
declarations, including declarations with their own Observable inputs. An
Observable that changes between different declaration types or `nothing` needs
an appropriate element type, such as `Observable{Any}`, as in ordinary Makie use.

`spec` still returns a `Makie.GridLayoutSpec`: it snapshots data and mappings at
their current values while preserving live visual and axis settings. `figure`
connects future data and mapping updates and still returns a `Makie.Figure`.

## Composed motion

Motion descriptions target the ordinary Observables already used by a plot.
`to` changes one or more values with a smooth default transition. `along` gives
an explicit trajectory as a pure function of the captured start and local
progress. `sequence`, `together` and `stagger` compose motions; `retime` changes
a composition's duration, and `hold` leaves an interval without changes.

````julia
angle = Observable(0.0)
stretch = Observable(1.0)

motion = sequence(
    together(to(angle => π / 2), to(stretch => 1.5)),
    along(angle, (start, u) -> start + 0.25sinpi(8u); duration = 4),
    to(angle => 0.0, stretch => 1.0),
)
playback = Grafico.plan(motion)
Grafico.seek!(playback, 2.13)
(angle[], stretch[])
````

````
(1.818825002123516, 1.5)
````

`plan` captures starts and destinations once, resolves consecutive endpoints,
and rejects conflicting writes. `seek!` samples any time directly, including
backward seeks. It updates the existing Observables, so existing Grafico and
Makie figures keep their identity. A clock and a mouse can call the same runner.
`playback.time` reports the last sampled time; call `seek!` to change playback.
Native animations can drive any existing Observable value. Numeric values,
colours, tuples, compatible numeric arrays and rectangles interpolate. Other
values switch at the end of a `to` clip. `along` can return any accepted value.
All sampled source values and the playback time are installed before notifications,
so coupled values remain consistent. Notifications then follow channel order.

## Morphing complete charts

The returned Makie figure is the target when replacing a complete chart:

````julia
x = range(0, 2π; length = 100)
first_plot = data((; x, y = sin.(x))) * mapping(:x, :y) * visual(Lines)
next_plot = data((; x, y = cos.(x))) * mapping(:x, :y) *
    visual(Lines; color = Cycled(4), linewidth = 5)
fig = figure(first_plot)
playback = Grafico.plan(to(fig => next_plot; duration = 2))
````

![The sine curve turns into a thick cosine curve](docs/readme/morph.gif)

Grafico interpolates corresponding layers' compatible data and attributes,
along with the axis limits. Makie resolves palette indices and omitted style
defaults in the figure's own theme. A matched panel keeps its native axis and
temporary plot while its data and appearance change. At the endpoint the figure displays the ordinary target plot
with its reactive bindings.

When a composition changes, Grafico matches panels by their plot kinds, data and
attributes using Makie's SpecAPI comparison. Layout order breaks ties between
indistinguishable panels. Matched panels move and resize into their destination
rectangles. New panels grow into the space opened by their neighbours and fade
in; removed panels shrink and fade out. Makie lays out the text and ticks at each
size, keeping font sizes in points.

Layers within a matched panel follow their declared order. Different plot kinds
or incompatible data shapes crossfade within that panel. Panels with incompatible
axis settings crossfade individually when other panels can be matched. Charts
with no matching panels crossfade completely. `to(fig => nothing)` fades out;
a figure starting at `nothing` fades in. Intermediate geometry is discarded when
a transition ends, so backward seeking does not accumulate plots.

An Observable child identifies a separately replaceable part of a composition:

````julia
child = Observable{Any}(first_plot)
fig = figure(child | comparison)
playback = Grafico.plan(to(child => next_plot))
````

![The left panel morphs while the right one stays](docs/readme/child.gif)

Here `child` holds a whole plot declaration, while Observables in `data`, `mapping`,
`visual` and coordinate settings keep controlling their ordinary values. `Any`
lets a child hold different declaration types and temporary transition states.
Whole-figure authoring uses `figure(first_plot)` directly; Grafico keeps that
replaceable value internally.

`duration` and `ease` customize these defaults. When a story needs a specific
data correspondence or path, animate its ordinary data or attribute Observables
with `to` or `along`. Chart morphs match panels by their contents and layers by order.

## Showing how one plot is derived from another

`from` lets a plot introduce another plot made from the same observations:

````julia
time = collect(0.0:0.25:10.0)
level = sin.(time) .+ 0.3 .* cos.(3 .* time)
tide = data((; time, level))
signal = tide * mapping(:time, :level) * visual(Lines)
distribution = tide * mapping(:level) * visual(Hist; direction = :x)
view = Observable{Any}(nothing)
fig = figure([view signal])

playback = Grafico.plan(to(view => distribution; from = signal))
````

![Copies of the readings fly from the signal into the bins of a histogram](docs/readme/histogram.gif)

The plan captures the observations at the clip's logical start. Temporary copies
leave the displayed signal and disappear when they arrive.
The histogram includes each observation only after arrival. Its bin edges and
axis limits stay fixed during the explanation. Counts and weights are those of
Makie's `Hist`. For a large dataset, the default explains the
first four observations individually before accelerating the rest.

Ordinary array views retain which readings supply a new plot. For example:

````julia
pairs = data((now = @view(level[1:end-1]), later = @view(level[2:end]))) *
    mapping(:now, :later) * visual(Scatter)
lag_view = Observable{Any}(nothing)
fig = figure([signal lag_view])
playback = Grafico.plan(to(lag_view => pairs; from = signal, duration = 16))
````

![Two readings of the signal join into each dot of the lag plot](docs/readme/lag.gif)

Here, two readings supply each dot's coordinates. The default highlights both
readings, moves copies to the respective axes, and joins them at the intersection.
`duration` controls the pace; `path = (a, b, u) -> (1-u)*a + u*b` gives straight
routes. Route points use the full figure's unit-square frame. Changes to the
layout or source camera update their projected positions.

Both examples use the same `to`, `sequence`, `together`, `retime`, and seekable
plan as ordinary attribute animation. Observation derivation currently supports
2D row positions and 1D count or weighted histograms. Source columns must be
reused directly or through array views; equal copies of an array do not identify
the same observations. Other statistics need an observation-membership rule.

## Saving a figure with named states

`save` writes several plots as the named states of one SVG file, which needs no Julia to open:

````julia
plain = @plot data(cups) * mapping(:minute, :temperature; color = :cup) begin
    visual(Scatter)
end
save("cooling.svg", :points => plain, :fitted => fitted)
svg = read("cooling.svg", String)
for part in split(svg, "data-state=")[2:end]
    names = unique(m[1] for m in eachmatch(r"data-name=\"([^\"]*)\"", part))
    println(match(r"\"([^\"]*)\"", part)[1], ": ", join(names, ", "))
end
````

````
points: background, axis/background, axis/xgridlines, axis/ygridlines, x axis/labeltext, x axis/ticklabels, y axis/labeltext, y axis/ticklabels, line 1, line 1 2, legend, x axis/ticklines, y axis/ticklines, legend 2, legend 3, legend 4, legend 5, legend 6, x axis/axisline, y axis/axisline, axis/xoppositeline, axis/yoppositeline
fitted: background, axis/background, axis/xgridlines, axis/ygridlines, x axis/labeltext, x axis/ticklabels, y axis/labeltext, y axis/ticklabels, line 1, line 1 2, f, f 2, legend, x axis/ticklines, y axis/ticklines, legend 2, legend 3, legend 4, legend 5, legend 6, legend 7, legend 8, x axis/axisline, y axis/axisline, axis/xoppositeline, axis/yoppositeline

````

CairoMakie draws the states. A browser that opens the file shows the first one. Each state, and each
part of the figure in it, is a group with a name. A part keeps its name in every state, so a program
can animate the figure from one state to the next. The code above prints the names of the groups in the file.

The docstring of `save` lists the names. The [states example](examples/states.jl) saves three states
of one plot.

TODO: a motion made with `Grafico.plan` plays only in Julia. The file does not hold it yet, nor the
data behind each shape.

## Credits

Grafico started from [AlgebraOfGraphics.jl](https://github.com/MakieOrg/AlgebraOfGraphics.jl), by
Pietro Vertechi and Julius Krumbiegel. The algebra of layers comes from it: `data`, `mapping` and
`visual` are the pieces of a layer, `*` combines pieces into a layer, and `+` draws several layers
in one plot. Grafico also holds a modified copy of the source code of AlgebraOfGraphics 0.13.2: the
layers and their processing in `src/algebra`, the scales, the legend and the colorbar, facets,
pages, and `draw`. AlgebraOfGraphics is published under the MIT license, and its copyright notice
is in [LICENSE.AlgebraOfGraphics](LICENSE.AlgebraOfGraphics).

The graphic marks follow the diagram algebra of [Vizagrams.jl](https://github.com/davibarreira/Vizagrams.jl),
by Davi Sales Barreira. From it come the transforms `T`, `U` and `R` that act on a mark by
multiplication from the left, a style multiplied onto a mark in the same way, `+` to draw one mark
over another, the bounding box of a mark, and the placement of one mark beside or above another.
Vizagrams also places whole plots inside diagrams, as `T` and `U` place a complete chart in
Grafico.


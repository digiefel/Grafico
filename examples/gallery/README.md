<!-- Written from docs/gallery.jl: edit that file, not this one. -->

# Gallery

Plots that people make every day, and some awkward ones, each written as one Grafico plot. Every
example below runs, and the picture under it is what it draws.

The examples use five tables, made here from formulas so that the page runs without files. Each
table is a vector of named tuples, one for each row; any Tables.jl table works the same way.

`trees` holds 60 trees of three species at two sites, with the diameter of each trunk in
centimetres and the height of the tree in metres:

````julia
using Grafico, CairoMakie
using Statistics: mean, median, std

# a fixed number between -1 and 1 for each i
noise(i) = sin(12.9898i) * 43758.5453 % 1

function tree(i, species, a, b, site)
    diameter = round(10 + 45abs(noise(7i)); digits = 1)
    return (;
        species,
        site,
        diameter,
        height = round(a * diameter^b * (1 + 0.08noise(i)); digits = 1),
    )
end

trees = [
    tree(100s + 10k + j, species, a, b, site) for
    (s, (species, a, b)) in enumerate((
        ("oak", 2.0, 0.55),
        ("pine", 1.2, 0.8),
        ("birch", 3.0, 0.4),
    )) for (k, site) in enumerate(("north", "south")) for j = 1:10
]

trees[1:3]
````

````
3-element Vector{@NamedTuple{species::String, site::String, diameter::Float64, height::Float64}}:
 (species = "oak", site = "north", diameter = 14.1, height = 9.0)
 (species = "oak", site = "north", diameter = 37.3, height = 13.5)
 (species = "oak", site = "north", diameter = 54.3, height = 16.6)
````

`weather` holds the mean temperature and rainfall of each month in three cities, over four years:

````julia
weather = [
    (
        city = city,
        year = year,
        month = m,
        temperature = round(
            base + swing * sin(2π * (m - 4) / 12) + 1.5noise(m + 13year);
            digits = 1,
        ),
        rainfall = round(
            max(0, rain * (1.2 + cos(2π * (m - 1) / 12)) + 7noise(m + 7year));
            digits = 1,
        ),
    ) for (city, base, swing, rain) in (
        ("Oslo", 6.0, 9.0, 60.0),
        ("Rome", 16.0, 8.0, 50.0),
        ("Lima", 19.0, 3.0, 8.0),
    ) for year = 2021:2024 for m = 1:12
]

weather[1:3]
````

````
3-element Vector{@NamedTuple{city::String, year::Int64, month::Int64, temperature::Float64, rainfall::Float64}}:
 (city = "Oslo", year = 2021, month = 1, temperature = -4.4, rainfall = 134.6)
 (city = "Oslo", year = 2021, month = 2, temperature = -2.6, rainfall = 122.9)
 (city = "Oslo", year = 2021, month = 3, temperature = 1.4, rainfall = 101.5)
````

`survey` holds the answer of each person asked, in two countries:

````julia
answers = ("yes", "no", "maybe")
survey = [
    (
        country = country,
        answer = answers[1+floor(Int, 3abs(noise(i+offset)))%3],
    ) for (country, offset) in (("Norway", 0), ("Peru", 500)) for i = 1:120
]

survey[1:3]
````

````
3-element Vector{@NamedTuple{country::String, answer::String}}:
 (country = "Norway", answer = "maybe")
 (country = "Norway", answer = "yes")
 (country = "Norway", answer = "no")
````

## Points coloured by a category

````julia
data(trees) *
mapping(:diameter, :height; color = binned(:species)) *
visual(Scatter)
````
![](images/README-8.png)

## A value computed for each row

`[:height, :diameter] => f` passes two columns to `f`, one row at a time, and `=> :slenderness`
names the value. The name is also the axis title.

````julia
data(trees) *
mapping(
    :diameter,
    [:height, :diameter] => ((h, d) -> 100h / d) => :slenderness;
    color = binned(:species),
) *
visual(Scatter)
````
![](images/README-10.png)

## Facets

`col` places the trees of each site in a column of panels of their own, and `row` would place them
in rows. `wrap` fills a grid with one panel for each value, row after row.

````julia
data(trees) *
mapping(:diameter, :height; color = binned(:species), col = :site) *
visual(Scatter)
````
![](images/README-12.png)

## Box plots with the points on top

````julia
@plot data(trees) * mapping(binned(:species), :height) begin
    visual(BoxPlot)
    visual(Scatter; alpha = 0.5)
end

# Without @plot:
# data(trees) * mapping(binned(:species), :height) *
#     (visual(BoxPlot) + visual(Scatter; alpha = 0.5))
````
![](images/README-14.png)

## A bracket between two boxes

On an axis of categories, the categories sit at 1, 2, 3 and so on in the space of its scale, and
`scaled(2.5)` is the place halfway between the second and the third. The bracket joins the boxes of
the oaks and the pines, the second and the third species in alphabetical order, and the text on
it says how much taller the pines are, by their medians. Both are shapes: visuals with all their
arguments fixed, drawn once as lines of the plot.

````julia
heights(species) = [t.height for t in trees if t.species == species]
taller = round(median(heights("pine")) - median(heights("oak")); digits = 1)
top = maximum(t.height for t in trees) + 1

@plot data(trees) * mapping(binned(:species), :height) begin
    visual(BoxPlot)
    visual(
        Lines,
        [scaled(2), scaled(2), scaled(3), scaled(3)],
        [top - 0.8, top, top, top - 0.8];
        color = :gray30,
    )
    visual(
        Makie.Text,
        scaled(2.5),
        top;
        text = "+$taller m",
        align = (:center, :bottom),
    )
end
````
![](images/README-16.png)

## A histogram of each group, as a density

Makie's plot types draw the data, with their own settings: here `Hist` with 12 bins, each scaled
so that the area of each histogram is 1.

````julia
data(trees) *
mapping(:height; color = binned(:species)) *
visual(Hist; bins = 12, normalization = :pdf, alpha = 0.6)
````
![](images/README-18.png)

## Bars coloured by their height

`Hist` counts the trees in each bin and draws a bar for each bin. `color = scaled(:y)` colours each
bar by its height, the number of trees in it.

````julia
data(trees) * mapping(:height; color = scaled(:y)) * visual(Hist; bins = 12)
````
![](images/README-20.png)

## The mean of each group as a line

The colour makes a group of each species, so `mean(:diameter)` computes the mean diameter of each
species, with `mean` from Julia's `Statistics`. The result is a table with one row for each
species, and `* visual(VLines)` draws it with the mapping of the plot: the mean diameter on x, in
the colour of its species. Inside `@plot`, a call on columns such as `mean(:diameter)` is short for
`apply(:diameter => mean)`, which also works outside `@plot`.

````julia
@plot data(trees) * mapping(:diameter; color = binned(:species)) begin
    visual(Density; alpha = 0.4)
    mean(:diameter) * visual(VLines; linestyle = :dash)
end

# Without @plot:
# data(trees) * mapping(:diameter; color = binned(:species)) *
#     (visual(Density; alpha = 0.4) +
#      apply(:diameter => mean) * visual(VLines; linestyle = :dash))
````
![](images/README-22.png)

## A smooth curve for each group and one for all trees

`mapping(color = nothing)` removes the colour, so the second curve takes all trees as one group.

````julia
@plot data(trees) * mapping(:diameter, :height; color = binned(:species)) begin
    visual(Scatter; alpha = 0.5)
    visual(Smooth)
    mapping(color = nothing) * visual(Smooth; color = :black, linestyle = :dash)
end

# Without @plot:
# data(trees) *
# mapping(:diameter, :height; color = binned(:species)) *
# (
#     visual(Scatter; alpha = 0.5) +
#     visual(Smooth) +
#     mapping(color = nothing) *
#     visual(Smooth; color = :black, linestyle = :dash)
# )
````
![](images/README-24.png)

## The share of each answer within each country

`share` takes the answers of one country and returns a small table: each answer, and the share of
the people asked who gave it. The colour splits the rows by country, so `share` runs once for each
country, and `s` has one row for each country and answer:

````julia
share(answers) = (;
    answer = unique(answers),
    share = [count(==(a), answers) for a in unique(answers)] ./ length(answers),
)

shares =
    @plot data(survey) * mapping(
        color = binned(:country),
        dodge = :country,
    ) begin
        s = share(:answer)
        s * mapping(binned(:answer), :share) * visual(BarPlot)
    end

results(shares).s
````

````
Result with 6 rows
 country  answer  share 
 ───────  ──────  ──────
 Norway   maybe   0.375 
 Norway   yes     0.275 
 Norway   no      0.35  
 Peru     no      0.3917
 Peru     maybe   0.3583
 Peru     yes     0.25  
````

The bars stand on the binned answers, one next to the other for each country:

````julia
shares
````
![](images/README-28.png)

## Bars with their count written on top

Inside `mapping`, a call without a dot gets the whole column of each group: `length(:answer)`
counts the rows of each group, and `=> :count` names the value. The colour makes a group of each
answer, and the columns of panels split each answer by country. The text line reads the count by
its name.

````julia
@plot data(survey) * mapping(
    binned(:answer),
    length(:answer) => :count;
    color = binned(:answer),
    col = :country,
) begin
    visual(BarPlot)
    mapping(text = :count) * visual(Makie.Text; align = (:center, :bottom))
end

# Without @plot:
# data(survey) *
# mapping(binned(:answer); color = binned(:answer), col = :country) *
# apply(:answer => length => :count) *
# mapping(:count) *
# (
#     visual(BarPlot) +
#     mapping(text = :count) * visual(Makie.Text; align = (:center, :bottom))
# )
````
![](images/README-30.png)

## The mean and spread of each month, as points and error bars

`spread` returns the mean and the standard deviation of a group's temperatures. The colour makes a
group of each city, and `group = :month` splits each city by month, so `spread` gets the four
temperatures of one city in one month, one for each year.

````julia
spread(t) = (; temperature = mean(t), sd = std(t))

@plot data(weather) *
      mapping(:month, :temperature; color = binned(:city), group = :month) begin
    s = spread(:temperature)
    s * visual(Scatter)
    mapping(s.month, s.temperature, s.sd) * visual(Errorbars)
end

# Without @plot:
# data(weather) *
# mapping(:month, :temperature; color = binned(:city), group = :month) *
# apply(:temperature => spread) *
# (visual(Scatter) + mapping(:sd) * visual(Errorbars))
````
![](images/README-32.png)

## A mean on a logarithmic axis

`scaled(:y)` reads the y of each row as the axis places it, here its logarithm. The mean of the
logarithms, placed back on the axis, is the geometric mean of the heights.

````julia
@plot data(trees) * mapping(
    binned(:species),
    :height;
    color = binned(:species),
) begin
    visual(Scatter; alpha = 0.4)
    g = mean(scaled(:y))
    g * visual(Scatter; marker = :hline, markersize = 40)
    coord(y = (; scale = log10))
end

# Without @plot:
# data(trees) *
# mapping(binned(:species), :height; color = binned(:species)) *
# (
#     visual(Scatter; alpha = 0.4) +
#     apply(scaled(:y) => mean) *
#     visual(Scatter; marker = :hline, markersize = 40)
# ) *
# coord(y = (; scale = log10))
````
![](images/README-34.png)

## Points coloured by a value of their group

`m` holds the median height of each species, and each tree takes the median of its own species as
its colour. `"median height"` is the title of the colour bar.

````julia
medians =
    @plot data(trees) * mapping(
        :diameter,
        :height;
        marker = binned(:species),
    ) begin
        m = median(:height)
        mapping(color = m.height => "median height") *
        visual(Scatter; markersize = 10)
    end

# Without @plot, the medians come from the plot `medians`, through `results`:
# m = results(medians).m
# h = Dict(zip(m.species, m.height))
# data(trees) *
# mapping(
#     :diameter,
#     :height;
#     marker = binned(:species),
#     color = binned(:species) => (s -> h[s]) => "median height",
# ) *
# visual(Scatter; markersize = 10)
````
![](images/README-36.png)

`results(plot)` gives the tables that the lines of a plot computed, by name:

````julia
results(medians).m
````

````
Result with 3 rows
 species  height
 ───────  ──────
 oak      14.25 
 pine     18.65 
 birch    12.7  
````

## The mean of each bin

`binned(:diameter, 0:10:60)` puts each diameter into its bin of 10 cm, from 0 to 60 cm, and a bin of
numbers sits at its middle on the axis, next to the trees it holds. The binned diameter splits the
trees of each species into groups, so `spread` gets the heights of one species in one bin, and
returns their mean and their standard deviation: a point and an error bar for each bin.

````julia
height_spread(h) = (; height = mean(h), sd = std(h))

@plot data(trees) * mapping(:diameter, :height; color = binned(:species)) begin
    visual(Scatter; alpha = 0.3)
    s = mapping(binned(:diameter, 0:10:60), :height) * height_spread(:height)
    s * visual(Scatter; markersize = 12)
    mapping(s.diameter, s.height, s.sd) * visual(Errorbars)
end

# Without @plot:
# data(trees) *
# mapping(color = binned(:species)) *
# (
#     mapping(:diameter, :height) * visual(Scatter; alpha = 0.3) +
#     mapping(binned(:diameter, 0:10:60), :height) *
#     apply(:height => height_spread) *
#     (visual(Scatter; markersize = 12) + mapping(:sd) * visual(Errorbars))
# )
````
![](images/README-40.png)

## A group's mean next to its rows

Here x is the diameter of each tree, which varies within a species, so the mean height of each
species repeats on each of its rows, and the line runs across the whole species at that height.

````julia
@plot data(trees) * mapping(:diameter, :height; color = binned(:species)) begin
    visual(Scatter; alpha = 0.5)
    mapping(y = mean(:height)) * visual(Lines)
end

# Without @plot:
# data(trees) *
# mapping(:diameter, :height; color = binned(:species)) *
# (
#     visual(Scatter; alpha = 0.5) +
#     apply(:height => mean; rows = true) * visual(Lines)
# )
````
![](images/README-42.png)

## A running total for each group

`cumsum` gets the rainfall of one city, month by month, and returns the rainfall since January for
each month. Because it returns one value for each row, `r` keeps every row, with its month.

````julia
@plot data(filter(row -> row.year == 2024, weather)) *
      mapping(:month, :rainfall; color = binned(:city)) begin
    r = cumsum(:rainfall)
    r * visual(ScatterLines)
end

# Without @plot:
# data(filter(row -> row.year == 2024, weather)) *
# mapping(:month, :rainfall; color = binned(:city)) *
# apply(:rainfall => cumsum) *
# visual(ScatterLines)
````
![](images/README-44.png)

## The largest value of each group, labelled

`apply(hottest)` gives `hottest` all the rows of one city, as a vector of named tuples like the
table given to `data`. `argmax` returns the row with the highest temperature, so `p` holds one row
for each city. `p * visual(Scatter)` draws that row at its month and temperature, and the text
line writes the city's name next to it.

````julia
hottest(rows) = argmax(row -> row.temperature, rows)

oslo_rome = filter(row -> row.year == 2024 && row.city != "Lima", weather)

@plot data(oslo_rome) * mapping(
    :month,
    :temperature;
    color = binned(:city),
) begin
    visual(Lines)
    p = apply(hottest)
    p * visual(Scatter)
    p * mapping(text = :city) * visual(Makie.Text; align = (:left, :bottom))
end

# Without @plot:
# data(oslo_rome) *
# mapping(:month, :temperature; color = binned(:city)) *
# (
#     visual(Lines) +
#     apply(hottest) * (
#         visual(Scatter) +
#         mapping(text = :city) * visual(Makie.Text; align = (:left, :bottom))
#     )
# )
````
![](images/README-46.png)

## Edges darker than their fill

`pixels(:color)` reads the colour of each point as it is drawn, after the colour scale has turned
the species into a colour, and `darker` makes the edge from it.

````julia
darker(c) = RGBAf(0.6c.r, 0.6c.g, 0.6c.b, c.alpha)

data(trees) *
mapping(
    :diameter,
    :height;
    color = binned(:species),
    strokecolor = pixels(:color => darker),
) *
visual(Scatter; markersize = 12, strokewidth = 2)
````
![](images/README-48.png)

## A theme

Multiplying a plot by a Makie `Theme` sets its appearance.

````julia
data(trees) *
mapping(:diameter, :height; color = binned(:species)) *
visual(Scatter) *
Theme(fontsize = 18, Axis = (; xgridvisible = false, ygridvisible = false))
````
![](images/README-50.png)

# Larger plots

The plots below bring their own data and combine several of the pieces above. Several hide the
axes, which suits a picture more than a measurement. `blank` is the part of a Makie theme that
does it, kept here to reuse:

````julia
blank = (;
    xgridvisible = false,
    ygridvisible = false,
    xticksvisible = false,
    yticksvisible = false,
    xticklabelsvisible = false,
    yticklabelsvisible = false,
    xlabelvisible = false,
    ylabelvisible = false,
    leftspinevisible = false,
    rightspinevisible = false,
    topspinevisible = false,
    bottomspinevisible = false,
)
````

## Art: a Mondrian

A port of [plotnine's Mondrian](https://plotnine.org/gallery/mondrian.html). `split_canvas` cuts a
rectangle in two across its longer side, at a place between 30 % and 70 %, and cuts each half
again until the pieces are small. Each piece is a `Rect2f`, a rectangle in data units, and `Poly`
draws a column of them. `paint` gives most pieces white and some a primary colour, written as the
colour itself; `verbatim` tells the colour scale to use the values as they are.

````julia
function split_canvas(piece, depth, i = 1)
    w, h = piece.widths
    (depth == 0 || max(w, h) < 0.15 || abs(noise(53i)) < 0.1) && return [piece]
    t = 0.3 + 0.4abs(noise(37i))
    a, b =
        w > h ?
        (
            Rect2f(piece.origin, (t * w, h)),
            Rect2f(piece.origin + Vec2f(t * w, 0), ((1 - t) * w, h)),
        ) :
        (
            Rect2f(piece.origin, (w, t * h)),
            Rect2f(piece.origin + Vec2f(0, t * h), (w, (1 - t) * h)),
        )
    return vcat(
        split_canvas(a, depth - 1, 2i),
        split_canvas(b, depth - 1, 2i + 1),
    )
end

paint(i) =
    abs(noise(11i)) < 0.62 ? "white" :
    ("#d40920", "#1356a2", "#f7d842", "#111111")[1+i%4]

canvas = [
    (piece = piece, paint = paint(i)) for
    (i, piece) in enumerate(split_canvas(Rect2f(0, 0, 1, 1), 7))
]

@plot data(canvas) * mapping(:piece; color = :paint => verbatim) begin
    visual(Poly; strokecolor = :black, strokewidth = 12)
    Theme(size = (800, 800), Axis = blank)
end
````
![](images/README-54.png)

## Chemistry: the periodic table, ranked by melting point

[PeriodicTable.jl](https://github.com/JuliaPhysics/PeriodicTable.jl) holds the elements. This
plot draws on a dark background: `night` is its colour, and `dark` gives a Makie theme that uses
it, with other settings added.
The palette gives each family of elements a light colour, from the warm alkali metals to the
violet noble gases, and `sorter(families)` keeps the legend in that order.

`chart` draws three lines from one table of rows: a rectangle for each element, its symbol, and
its melting point. In `cells`, each element sits at its place in the table, with row 1 at the
top, so its row counts down; the symbol sits a little above the centre and the melting point
below it. In `ranked`, the elements are ranked from the highest melting point to the lowest, in
three columns of 40, and each rectangle becomes a bar as long as the melting point. Some melting
points are unknown; those elements come last, with no bar.

````julia
using PeriodicTable

night = colorant"#0b0f19"
dark(; settings...) = merge(
    Theme(; settings...),
    Theme(
        backgroundcolor = night,
        textcolor = colorant"#cbd5e1",
        Axis = (; blank..., backgroundcolor = night),
        Legend = (; backgroundcolor = night, framevisible = false),
    ),
)

family(category) = replace(
    category,
    r"^unknown, (but )?(probably|predicted to be) (an? )?" => "",
)
families = [
    "alkali metal",
    "alkaline earth metal",
    "transition metal",
    "post-transition metal",
    "lanthanide",
    "actinide",
    "metalloid",
    "polyatomic nonmetal",
    "diatomic nonmetal",
    "noble gas",
]
palette = [
    "#ff6b6b",
    "#ffa94d",
    "#4dabf7",
    "#63e6be",
    "#f783ac",
    "#b197fc",
    "#a9e34b",
    "#ffd43b",
    "#ffec99",
    "#e599f7",
]

elements118 = [elements[n] for n = 1:118]
known(e) = !isnan(e.melt.val)
melt(e) = known(e) ? round(Int, e.melt.val) : 0
kelvin(e) = known(e) ? "$(melt(e)) K" : "unknown"
rank = Dict(
    e.number => i for
    (i, e) in enumerate(sort(elements118; by = melt, rev = true))
)
longest = maximum(melt, elements118)

cells = map(elements118) do e
    (
        symbol = e.symbol,
        kelvin = kelvin(e),
        family = family(e.category),
        piece = Rect2f(e.xpos - 0.46, -e.ypos - 0.46, 0.92, 0.92),
        x = e.xpos,
        y = -e.ypos + 0.1,
        vx = e.xpos,
        vy = -e.ypos - 0.28,
    )
end

ranked = map(elements118) do e
    column, row = divrem(rank[e.number] - 1, 40)
    left, length = 1.2 + 6column, 3.9 * melt(e) / longest
    (
        symbol = e.symbol,
        kelvin = kelvin(e),
        family = family(e.category),
        piece = Rect2f(left, -row - 0.36, length, 0.72),
        x = left - 0.15,
        y = -row,
        vx = left + length + 0.12,
        vy = -row,
    )
end

chart(rows; symbol, value) =
    data(rows) *
    mapping(color = :family => sorter(families) => "") *
    (
        mapping(:piece) * visual(Poly) +
        mapping(:x, :y; text = :symbol, color = nothing) *
        visual(Makie.Text; font = :bold, rotation = 0, symbol...) +
        mapping(:vx, :vy; text = :kelvin, color = nothing) *
        visual(Makie.Text; fontsize = 7, rotation = 0, value...)
    ) *
    scales(color = (; palette)) *
    legend(position = :bottom) *
    dark(size = (1000, 640), Legend = (; nbanks = 2, patchsize = (14, 14)))

table = chart(
    cells;
    symbol = (align = (:center, :center), color = night, fontsize = 18),
    value = (align = (:center, :center), color = RGBAf(0.04, 0.06, 0.1, 0.75)),
)
````
![](images/README-56.png)

`to(fig => bars)` turns the figure of the table into the ranked bars: each cell flies to its place
in the ranking and stretches into its bar, while its symbol and melting point follow it and
change colour. `to(fig => table)` brings them back, so the animation loops. Tungsten melts
highest, at 3695 K, and helium lowest. The text sets `rotation = 0` in both charts, because a
morph moves between two plots only when they set the same attributes.

````julia
bars = chart(
    ranked;
    symbol = (
        align = (:right, :center),
        color = colorant"#e2e8f0",
        fontsize = 9,
    ),
    value = (align = (:left, :center), color = RGBAf(0.58, 0.64, 0.72, 1)),
)

fig = figure(table)
playback = Grafico.plan(
    sequence(
        hold(2),
        to(fig => bars; duration = 3),
        hold(3.5),
        to(fig => table; duration = 3),
        hold(0.5),
    ),
)
````

![The cells of the periodic table fly into three ranked columns of melting points](images/periodic.gif)

## Astronomy: successive pulses of a pulsar

A pulsar is a spinning neutron star whose beam of radio waves sweeps past the Earth once per
turn, so a radio telescope receives a short pulse at each turn. Each pulse looks different: within
a fixed window, a few narrow *subpulses* appear, and in some pulsars, such as the first one found,
CP 1919, they drift a little earlier in each pulse. The cover of Joy Division's album Unknown
Pleasures shows 80 such pulses of CP 1919, stacked from top to bottom.

`pulse(n)` simulates the `n`th pulse: a broad window, four subpulses that drift by a fixed step
from one pulse to the next, and a soft texture. `smooth` averages each value with its eight
neighbours, so the texture has no sharp spikes. `samples` is the table, with one row for each of
the 300 times of each of the 80 pulses.

````julia
times = range(-4, 4; length = 300)

function smooth(v; k = 4)
    window(i) = max(1, i - k):min(length(v), i + k)
    return [sum(v[window(i)]) / length(window(i)) for i in eachindex(v)]
end

function pulse(n)
    window = exp.(-(times ./ 1.5) .^ 4)
    drift = 0.06n
    subpulses = sum(
        h * exp.(
            -(
                (times .- (mod(c - drift + 2, 4) - 2 + 0.15noise(n * c))) ./
                0.24
            ) .^ 2,
        ) for (c, h) in (
            (-1.4, 1 + 2abs(noise(5n))),
            (-0.5, 1.5 + 3abs(noise(7n))),
            (0.4, 1 + 3abs(noise(11n))),
            (1.2, 2abs(noise(13n))),
        )
    )
    texture = 0.25smooth(abs.(noise.(1000n .+ (1:300)))) .+ 0.75
    return window .* (subpulses .+ 1) .* texture .+
           0.03smooth(abs.(noise.(3000n .+ (1:300))))
end

samples = [
    (; pulse = n, time = t, height = h) for n = 1:80 for
    (t, h) in zip(times, pulse(n))
]
````

Each pulse is drawn as a *mark*, a struct of yours that `visual` draws as it draws a plot type.
The positions of the mapping fill the fields `x` and `y` of `Pulse`, and `color` comes from the
role of that name; its type, `ColorChannel`, sends it through the colour scale. The fields `x` and
`y` are vectors, so one `Pulse` holds all the rows of a group, as `Lines` does, and
`group = :pulse` makes each pulse a group. `visual(p::Pulse)` gives the shapes that draw one
pulse: a polygon in the colour of the background, from below the pulse up to it, and a line along
its top.

The mapping lifts the `n`th pulse to the height `-n`, and the colour scale moves from a cold to a
warm white down the stack. The groups are drawn in order, from the back to the front, so each band
hides the pulses behind it.

````julia
struct Pulse
    x::Vector{XChannel}
    y::Vector{YChannel}
    color::ColorChannel
end

function Grafico.visual(p::Pulse)
    below = minimum(p.y) - 1
    outline = [collect(zip(p.x, p.y)); (last(p.x), below); (first(p.x), below)]
    return visual(Poly, outline; color = night) +
           visual(Lines, p.x, p.y; color = p.color, linewidth = 1.3)
end

pulses = @plot data(samples) begin
    mapping(
        :time,
        [:height, :pulse] => ((h, n) -> 1.4h - n);
        color = :pulse,
        group = :pulse,
    ) * visual(Pulse)
    scales(
        color = (;
            colormap = [
                colorant"#bcd6ff",
                colorant"#f4f1ea",
                colorant"#ffd9a8",
            ]
        ),
    )
    colorbar(show = false)
end
pulses * dark(size = (600, 760), Axis = blank)
````
![](images/README-63.png)

## Dynamics: two million points of an attractor

The Clifford attractor sends a point to a new place with a sine and a cosine of the old one, again
and again. Two million steps trace a figure that no line or scatter plot could show: the points
overlap thousands of times. `DataShader`, a Makie plot type, counts the points that fall in each
pixel and colours the pixel by the count. It takes one column of points.

````julia
function clifford(n; a = -1.3, b = -1.3, c = -1.8, d = -1.9)
    x, y = 0.1, 0.1
    points = Vector{Point2f}(undef, n)
    for i = 1:n
        x, y = sin(a * y) + c * cos(a * x), sin(b * x) + d * cos(b * y)
        points[i] = Point2f(x, y)
    end
    return points
end

data((; point = clifford(2_000_000))) *
mapping(:point) *
visual(Makie.DataShader; colormap = :inferno) *
Theme(size = (600, 600), Axis = blank)
````
![](images/README-65.png)

## Physics: the Lorenz attractor in three dimensions

Three positions place each row in three dimensions, and the plot gets a 3D axis. The Lorenz
equations model air rolling in a heated layer; `lorenz` steps them forward in small steps of time.
The colour is the speed of the state: the path is fast where it swings around a wing and slow
where it nears the middle and chooses the next one. Two more lines draw the shadow of the path on
the floor, at `z = 0`, and on the back wall, at `y = 32`. `speedcolours` is the colour map
`plasma` without its lightest part, which would vanish on white.

````julia
function lorenz(n; step = 0.003)
    x, y, z = 1.0, 1.0, 1.0
    return map(1:n) do _
        dx, dy, dz = 10(y - x), x * (28 - z) - y, x * y - 8 / 3 * z
        x, y, z = x + step * dx, y + step * dy, z + step * dz
        (; x, y, z, speed = sqrt(dx^2 + dy^2 + dz^2))
    end
end

states = lorenz(30_000)
speedcolours = cgrad(:plasma)[range(0, 0.85; length = 64)]
shadow = (; color = (:black, 0.08), linewidth = 0.5)
````

`moment` is the step of time that a frame shows. It is a Makie `Observable`, a value that
tells the plots made from it when it changes. `tail` holds the last 300 states up to that moment
and `now` holds the state at that moment, so the plot draws them as a thick line and a dot.
Since all three lines map `:speed` to colour, the dot and its tail take the colour of the path
where they are.

````julia
moment = Observable(301)
tail = @lift states[($moment-299):($moment)]
now = @lift states[($moment):($moment)]

attractor = @plot data(states) begin
    mapping(:x, :y, :z; color = :speed => "Speed") *
    visual(Lines; linewidth = 0.6, alpha = 0.35)
    mapping(:x, :y, :z => (z -> 0.0)) * visual(Lines; shadow...)
    mapping(:x, :y => (y -> 32.0), :z) * visual(Lines; shadow...)
    data(tail) *
    mapping(:x, :y, :z; color = :speed => "Speed") *
    visual(Lines; linewidth = 4)
    data(now) *
    mapping(:x, :y, :z; color = :speed => "Speed") *
    visual(Scatter; markersize = 18, strokecolor = :white, strokewidth = 2)
    scales(color = (; colormap = speedcolours))
    Theme(size = (640, 520), Axis3 = (; azimuth = 1.62π, elevation = 0.08π))
end
````

`figure` draws the plot, and the figure follows `moment`: each frame moves the dot 30 steps.

````julia
fig = figure(attractor)
file = "lorenz.gif"
record(fig, file, 1:240; framerate = 20) do frame
    moment[] = 301 + (frame - 1) * 30
end
````

![A dot follows the Lorenz attractor, coloured by its speed](images/lorenz.gif)

## Electromagnetism: the field of three charges

A visual that fixes all its arguments is a *shape*, such as `visual(Lines, [-0.09, 0.09], [0, 0])`,
a short line around the origin, or `visual(CircleMark; r = 0.2)`, a disc of radius 0.2 in data
units. `T(x, y)` moves a shape by `(x, y)`, and `+` puts shapes together. `charge` builds a charge
from shapes: three faint discs for a glow, a disc with a white edge, and its sign drawn as lines,
so that the sign sits exactly at the centre.

The plot has three layers of data under the charges. `grid` holds the electric potential on a
grid, squashed by a logarithm so that it stays readable near the charges, and `Contourf` paints
it in bands: red where the potential is positive, blue where it is negative. `fieldline` follows
the field from a point next to the positive charge until it reaches a negative charge or leaves
the picture; `fieldlines` holds 24 such lines, and `group` draws each one separately. `middles`
holds the middle point of each line and the direction there.

`Arrowhead` is a *mark* of its own: a struct, and a method of `visual` that draws one mark from
shapes around the origin. Its arrow is 12 pixels long, turned by the angle of its row, and
`mapping(:x, :y; angle = :angle) * visual(Arrowhead)` draws one at each middle point, as `Scatter`
draws a marker for each row.

````julia
charges = [
    (x = -1.2, y = 0.0, q = 2.0),
    (x = 1.0, y = 0.9, q = -1.0),
    (x = 1.0, y = -0.9, q = -1.0),
]

function field(x, y)
    ex, ey = 0.0, 0.0
    for c in charges
        dx, dy = x - c.x, y - c.y
        r³ = (dx^2 + dy^2)^1.5
        ex, ey = ex + c.q * dx / r³, ey + c.q * dy / r³
    end
    return ex, ey
end

potential(x, y) = sum(c -> c.q / hypot(x - c.x, y - c.y), charges)
squash(v) = clamp(sign(v) * log1p(abs(v)), -2.5, 2.5)
grid = [
    (x = x, y = y, potential = squash(potential(x, y))) for
    x in range(-3.2, 3.2; length = 260) for
    y in range(-2.2, 2.2; length = 180)
]

# One step goes half a step along the field, reads the field there, and goes a
# whole step in that direction from the start: it stays on curved lines better
# than a whole step at once.
function fieldline(start; step = 0.01)
    points = [start]
    direction(p) = field(p...) ./ hypot(field(p...)...)
    for _ = 1:3000
        p = points[end]
        push!(points, p .+ step .* direction(p .+ step / 2 .* direction(p)))
        x, y = points[end]
        (
            abs(x) > 3.2 ||
            abs(y) > 2.2 ||
            any(c -> c.q < 0 && hypot(x - c.x, y - c.y) < 0.12, charges)
        ) && break
    end
    return points
end

starts = [
    (-1.2 + 0.12cos(θ), 0.12sin(θ)) for
    θ in range(π / 24, 2π + π / 24; length = 25)[1:24]
]
paths = fieldline.(starts)
fieldlines = [
    (x = x, y = y, line = i) for (i, path) in enumerate(paths) for
    (x, y) in path
]
middles = map(paths) do path
    (x1, y1), (x2, y2) = path[end÷2], path[end÷2+1]
    (x = x1, y = y1, angle = atan(y2 - y1, x2 - x1))
end

glow(colour) = sum(
    visual(CircleMark; r, color = (colour, 0.10)) for r in (0.5, 0.38, 0.29)
)
bar(xs, ys) = visual(Lines, xs, ys; color = :white, linewidth = 3)
sign_of(q) =
    q > 0 ? bar([-0.09, 0.09], [0, 0]) + bar([0, 0], [-0.09, 0.09]) :
    bar([-0.09, 0.09], [0, 0])
charge(colour, q) =
    glow(colour) +
    visual(
        CircleMark;
        r = 0.2,
        color = colour,
        strokecolor = :white,
        strokewidth = 1.5,
    ) +
    sign_of(q)

struct Arrowhead
    angle::Float64
end
Grafico.visual(a::Arrowhead) =
    R(a.angle) * visual(
        Arrows2D,
        pixels(-6),
        0,
        pixels(12),
        0;
        color = :white,
        tiplength = 8,
        tipwidth = 8,
        shaftwidth = 1.5,
    )

colours = cgrad([
    colorant"#2563eb",
    colorant"#1e3a8a",
    night,
    colorant"#7f1d1d",
    colorant"#ef4444",
])

electric = @plot mapping() begin
    data(grid) *
    mapping(:x, :y, :potential) *
    visual(Contourf; levels = 24, colormap = colours)
    data(fieldlines) *
    mapping(:x, :y; group = :line) *
    visual(Lines; color = (:white, 0.55), linewidth = 1)
    data(middles) * mapping(:x, :y; angle = :angle) * visual(Arrowhead)
    T(-1.2, 0) * charge(colorant"#ef4444", +1)
    T(1.0, 0.9) * charge(colorant"#3b82f6", -1)
    T(1.0, -0.9) * charge(colorant"#3b82f6", -1)
    coord(
        aspect = DataAspect(),
        x = (; limits = (-3.2, 3.2)),
        y = (; limits = (-2.2, 2.2)),
    )
end
electric * dark(size = (900, 640))
````
![](images/README-74.png)

## Meteorology: a weather map drawn with marks

A weather map draws each station as a *station model*, a small symbol that packs several
measurements into one place, and Grafico draws it as one mark for each row. The circle is filled in
proportion to the cloud cover, in eighths of the sky; `cloud` fills a sector from the top,
clockwise. The *wind barb* is a staff that points to where the wind comes from, with feathers at
its end that count the speed: a pennant for each 50 knots, a long feather for each 10 and a short
one for 5, as `feathers` builds them. The temperature in °C sits at the upper left, and the
pressure at the upper right, written as weather maps do: the last three digits of the pressure in
tenths of a hectopascal, so 1004.2 hPa reads 042.

`StationModel` is a mark of its own, with a field for each measurement of a station, and its
`visual` method draws one station from shapes around the origin: `R(s.from)` turns the barb. The
mapping fills the fields by name, and a station sits at the x and y of its row, because the struct
has no fields `x` and `y`. The field `color` is a `ColorChannel`, so the wind speed mapped to it
goes through the colour scale: the barbs take the colours of the scale, and the circles and texts
keep theirs.

The stations sit around a low-pressure system: `pressure` is the pressure in hectopascals, and the
wind blows along the isobars, anticlockwise, and a little towards the low. Two *fronts*, where
cold and warm air meet, run out of the low: `front` draws a line with triangles or half discs on
the side the front moves towards, every 1.1 units along the line. They are shapes, written once,
as lines of the plot without data.

````julia
low = (x = -1.0, y = 0.5)
pressure(x, y) = 1013 - 30exp(-((x - low.x)^2 + (y - low.y)^2) / 30) + 0.6y
# The slope of the pressure, from small differences. The wind is the slope
# turned a quarter turn, along the isobars, plus a little of it towards the
# low.
function wind(x, y)
    h = 1e-3
    gx = (pressure(x + h, y) - pressure(x - h, y)) / 2h
    gy = (pressure(x, y + h) - pressure(x, y - h)) / 2h
    return -gy - 0.35gx, gx - 0.35gy
end

stations = [
    begin
        x, y = x0 + 0.6noise(3i), y0 + 0.6noise(5i)
        u, v = wind(x, y)
        (
            x = x,
            y = y,
            station = i,
            knots = round(Int, 7 * hypot(u, v) + 3 + 4abs(noise(7i))),
            from = atan(-v, -u),
            cover = clamp(
                round(Int, 8 - hypot(x - low.x, y - low.y) / 1.2 + 2noise(11i)),
                0,
                8,
            ),
            temperature = round(Int, 12 + 1.2x - 0.8y + 2noise(13i)),
            pressure = pressure(x, y),
        )
    end for (i, (x0, y0)) in enumerate(
        (x, y) for x = -9.5:2:9.5 for
        y = -6.5:2:6.5 if hypot(x - low.x, y - low.y) > 1.3
    )
]

ink = colorant"#1f2933"
paper = colorant"#f7f4ec"

function feathers(knots, colour)
    knots = 5round(Int, knots / 5)
    pennants, rest = divrem(knots, 50)
    longs, rest = divrem(rest, 10)
    shapes, s = [], 1.0
    for _ = 1:pennants
        push!(
            shapes,
            visual(
                Poly,
                [(s, 0), (s - 0.16, 0), (s + 0.02, 0.32)];
                color = colour,
            ),
        )
        s -= 0.2
    end
    for _ = 1:longs
        push!(shapes, visual(Lines, [s, s + 0.1], [0, 0.32]; color = colour))
        s -= 0.13
    end
    rest == 5 &&
        push!(shapes, visual(Lines, [s, s + 0.05], [0, 0.16]; color = colour))
    return shapes
end

function cloud(cover)
    ring = visual(
        CircleMark;
        r = 0.17,
        color = :white,
        strokecolor = ink,
        strokewidth = 1,
    )
    cover == 0 && return ring
    cover == 8 && return ring + visual(CircleMark; r = 0.17, color = ink)
    return ring + visual(
        SectorMark;
        r = 0.17,
        from = π / 2 - 2π * cover / 8,
        to = π / 2,
        color = ink,
    )
end

struct StationModel
    knots::Float64
    from::Float64
    cover::Int
    temperature::Int
    pressure::Float64
    color::ColorChannel
end

function Grafico.visual(s::StationModel)
    barb =
        R(s.from) * sum(
            feathers(s.knots, s.color);
            init = visual(Lines, [0.17, 1.0], [0, 0]; color = s.color),
        )
    temp = visual(
        Makie.Text,
        -0.2,
        0.15;
        text = string(s.temperature),
        color = ink,
        fontsize = 9,
        align = (:right, :bottom),
    )
    pres = visual(
        Makie.Text,
        0.2,
        0.15;
        text = lpad(round(Int, 10s.pressure) % 1000, 3, '0'),
        color = colorant"#6b7280",
        fontsize = 9,
        align = (:left, :bottom),
    )
    return barb + cloud(s.cover) + temp + pres
end

cold(colour) = visual(Poly, [(-0.2, 0), (0.2, 0), (0, 0.34)]; color = colour)
warm(colour) = visual(SectorMark; r = 0.2, from = 0, to = π, color = colour)
function front(path, symbol, colour; gap = 1.1)
    line =
        visual(Lines, first.(path), last.(path); color = colour, linewidth = 3)
    lengths = cumsum(
        [0; [hypot((path[i+1] .- path[i])...) for i = 1:(length(path)-1)]],
    )
    marks = map(range(gap / 2, lengths[end] - gap / 2; step = gap)) do at
        i = searchsortedlast(lengths, at)
        (x1, y1), (x2, y2) = path[i], path[i+1]
        t = (at - lengths[i]) / (lengths[i+1] - lengths[i])
        T(x1 + t * (x2 - x1), y1 + t * (y2 - y1)) *
        R(atan(y2 - y1, x2 - x1)) *
        symbol(colour)
    end
    return line + sum(marks)
end
curve(f, ts) = [f(t) for t in ts]
coldfront =
    curve(t -> (low.x - 1.5t - 1.2t^2, low.y - 6.5t), range(0, 1; length = 60))
warmfront =
    curve(t -> (low.x + 7t, low.y - 1.5t - 1.5t^2), range(0, 1; length = 60))

grid = [
    (x = x, y = y, pressure = pressure(x, y)) for
    x in range(-11, 11; length = 160) for y in range(-8, 8; length = 120)
]

weather = @plot mapping() begin
    data(grid) *
    mapping(:x, :y, :pressure) *
    visual(
        Contour;
        levels = 984:4:1020,
        color = (:steelblue, 0.35),
        linewidth = 1,
        labels = true,
    )
    front(coldfront, cold, colorant"#2563eb")
    front(warmfront, warm, colorant"#dc2626")
    visual(
        Makie.Text,
        low.x - 0.6,
        low.y + 0.6;
        text = "L",
        color = colorant"#dc2626",
        fontsize = 40,
        font = :bold,
        align = (:center, :center),
    )
    data(stations) *
    mapping(
        :x,
        :y;
        knots = :knots,
        from = :from,
        cover = :cover,
        temperature = :temperature,
        pressure = :pressure,
        color = :knots => "Wind (knots)",
    ) *
    visual(StationModel)
    scales(
        color = (;
            colormap = cgrad([
                colorant"#3b82f6",
                colorant"#0d9488",
                colorant"#d97706",
                colorant"#b91c1c",
            ])
        ),
    )
    coord(aspect = DataAspect())
end
weather * Theme(
    size = (1000, 760),
    backgroundcolor = paper,
    Axis = (; blank..., backgroundcolor = paper),
)
````
![](images/README-76.png)

## Radio: the beam of an antenna array, on a polar axis

`coord(PolarAxis)` draws the plot on a polar axis: x is an angle in radians, and y the distance
from the centre. Antennas in a row, half a wavelength apart, send most of their power in two
opposite directions, and more antennas make a narrower beam. `gain` is the power sent at the
angle `θ` by `n` antennas, in decibels below the strongest direction, and stops at -40 dB.
`radius_at_origin = -40` puts -40 dB at the centre, so that the distance from the centre grows
with the gain. A polar axis has no axis labels, so the legend says what the colours are, and its
appearance comes from the `PolarAxis` part of the theme.

````julia
function gain(θ, n)
    ψ = π * cos(θ)
    share = abs(sin(n * ψ / 2) / (n * sin(ψ / 2)))
    return max(20log10(share), -40)
end

pattern = [
    (angle = θ, gain = gain(θ, n), antennas = n) for n in (2, 4, 8) for
    θ in range(0, 2π; length = 721)
]

beams = @plot data(pattern) *
      mapping(:angle, :gain; color = binned(:antennas) => "Antennas") begin
    visual(Lines; linewidth = 1.6)
    coord(PolarAxis; rlimits = (-40, 0), radius_at_origin = -40)
    scales(color = (; palette = ["#63e6be", "#4dabf7", "#f783ac"]))
end
beams * dark(
    size = (640, 560),
    PolarAxis = (;
        backgroundcolor = night,
        spinecolor = (:white, 0.25),
        rgridcolor = (:white, 0.1),
        thetagridcolor = (:white, 0.1),
    ),
)
````
![](images/README-78.png)

## Seismology: how the faults moved under a subduction zone

Where one tectonic plate dives under another, earthquakes break faults of three kinds. On the
boundary between the plates, the upper plate is thrust over the lower one. Seaward of the trench,
the lower plate bends and cracks open in normal faults. Deeper, inside the diving plate, it is
stretched as it sinks. Seismologists draw each earthquake as a *beach ball*: a disk, seen from
above, of the sphere of directions around the earthquake, shaded where the first motion of the
ground pushed away from it. The shading tells the kind of fault at a glance: a band across the
middle for a thrust, two lenses at the sides for a normal fault, and four quadrants for a fault
that slips sideways.

`quakes` simulates 70 earthquakes along a trench that runs from south to north. Each has a place,
a depth, a size and the three angles that seismologists use for a fault: the *strike*, the
direction of the fault along the surface; the *dip*, its slope from the horizontal; and the
*rake*, the direction in which it slipped.

````julia
# longitude of the trench at each latitude
trench(lat) = 143.6 + 0.35(lat - 38)
# kilometres in a degree of longitude
kilometres(lat) = 111cos(deg2rad(lat))

function quake(i)
    lat = 35 + 7abs(noise(3i))
    magnitude = round(5 + 2.4abs(noise(17i))^2; digits = 1)
    kind = (:thrust, :thrust, :thrust, :outer, :slab)[mod1(i, 5)]
    depth, dip, rake =
        kind === :thrust ?
        (10 + 45abs(noise(5i)), 15 + 10abs(noise(7i)), 90 + 15noise(13i)) :
        kind === :outer ?
        (5 + 20abs(noise(5i)), 50 + 10noise(7i), -90 + 15noise(13i)) :
        (60 + 120abs(noise(5i)), 60 + 15noise(7i), -90 + 40noise(13i))
    lon =
        kind === :outer ? trench(lat) + 0.3 + 0.8abs(noise(19i)) :
        trench(lat) - depth / tand(kind === :thrust ? 18 : 30) / kilometres(lat)
    return (;
        lon,
        lat,
        depth,
        magnitude,
        strike = 195 + 10noise(11i),
        dip,
        rake,
    )
end

quakes = [quake(i) for i = 1:70]
quakes[1:3]
````

````
3-element Vector{@NamedTuple{lon::Float64, lat::Float64, depth::Float64, magnitude::Float64, strike::Float64, dip::Float64, rake::Float64}}:
 (lon = 142.8342188273492, lat = 38.907558120066824, depth = 30.406578229485604, magnitude = 5.5, strike = 193.21189569564012, dip = 16.655801301449173, rake = 89.92757704350879)
 (lon = 143.67919984140454, lat = 39.38260741090926, depth = 11.281944111869961, magnitude = 5.1, strike = 201.60876430147255, dip = 16.839748068668996, rake = 82.42985935776233)
 (lon = 142.6232940318733, lat = 38.222628145966155, depth = 29.881738251942807, magnitude = 5.0, strike = 199.18043519573985, dip = 20.56030586565612, rake = 86.52307740538163)
````

`quadrants(strike, dip, rake)` gives the shaded parts of a beach ball as polygons, each a list of
`(x, y)` corners on a disk of diameter 1. The fault and a second plane at right angles to its slip
divide the sphere of directions into four parts, and the first motion pushes away in two of them.
Each direction below the earthquake lands on the disk by the equal-area projection, with east to
the right and north up. The function is geometry, not plotting; read on below it.

````julia
using LinearAlgebra: cross, dot, normalize

# r is a direction: north, east, down
function onto_disk(r)
    ρ = sin(acos(clamp(r[3], -1, 1)) / 2) / sin(π / 4) / 2
    a = atan(r[2], r[1])
    return (ρ * sin(a), ρ * cos(a))
end

function quadrants(strike, dip, rake; n = 40)
    # along the fault
    s = [cosd(strike), sind(strike), 0]
    # down the fault
    v = [-sind(strike) * cosd(dip), cosd(strike) * cosd(dip), sind(dip)]
    # toward the block above the fault
    normal = -cross(s, v)
    slip = cosd(rake) * s - sind(rake) * v
    null = cross(normal, slip)
    null[3] < 0 && (null = -null)
    # each plane from its horizontal direction down
    planes = map((normal, slip)) do m
        h = normalize(cross(m, [0, 0, 1]))
        w = normalize(cross(m, h))
        return w[3] < 0 ? (h, -w) : (h, w)
    end
    on(k, t) = cos(t) * planes[k][1] + sin(t) * planes[k][2]
    meet = [mod(atan(dot(null, w), dot(null, h)), π) for (h, w) in planes]
    rim = sort([
        (mod(atan(e[2], e[1]), 2π), k, t) for
        (k, (h, _)) in enumerate(planes) for (t, e) in ((0.0, h), (π, -h))
    ])
    shaded = Vector{Vector{NTuple{2,Float64}}}()
    for i = 1:4
        (a1, k1, t1), (a2, k2, t2) = rim[i], rim[mod1(i + 1, 4)]
        a2 < a1 && (a2 += 2π)
        middle = [cos((a1 + a2) / 2), sin((a1 + a2) / 2), 0.05]
        dot(normal, middle) * dot(slip, middle) > 0 || continue
        push!(
            shaded,
            [
                [onto_disk(on(k1, t)) for t in range(meet[k1], t1; length = n)];
                [(sin(a) / 2, cos(a) / 2) for a in range(a1, a2; length = n)];
                [onto_disk(on(k2, t)) for t in range(t2, meet[k2]; length = n)]
            ],
        )
    end
    return shaded
end
````

`BeachBall` is the mark. The mapping fills its fields by name, and a ball sits at the longitude and
latitude of its row, because the struct has no fields `x` and `y`. The type of each field says
which scale its column goes through: `size` is a `SizeChannel`, so the magnitude becomes a size in
pixels, and `color` a `ColorChannel`, so the depth becomes a colour. The angles are plain numbers,
so they reach the mark as they are. Its fields hold single values, so `visual` draws one beach
ball for each row.

`visual(b::BeachBall)` gives the shapes of one ball: a white disc, and on top of it a polygon for
each shaded part, in the colour of the depth. `pixels` gives each corner in pixels from the centre,
so the ball keeps its size on the screen when you zoom, while its centre stays at its place on
the map.

````julia
struct BeachBall
    strike::Float64
    dip::Float64
    rake::Float64
    size::SizeChannel
    color::ColorChannel
end

function Grafico.visual(b::BeachBall)
    disc = visual(
        CircleMark;
        r = pixels(b.size / 2),
        color = :white,
        strokecolor = (:black, 0.6),
        strokewidth = 0.8,
    )
    parts = [
        visual(
            Poly,
            [(pixels(b.size * u), pixels(b.size * v)) for (u, v) in part];
            color = b.color,
        ) for part in quadrants(b.strike, b.dip, b.rake)
    ]
    return disc + sum(parts)
end

@plot data(quakes) begin
    mapping(
        :lon => "Longitude (°E)",
        :lat => "Latitude (°N)";
        strike = :strike,
        dip = :dip,
        rake = :rake,
        size = :magnitude => "Magnitude",
        color = :depth => "Depth (km)",
    ) * visual(BeachBall)
    visual(Lines, trench.(34:43), 34:43; color = :gray50, linestyle = :dash)
    scales(size = (; sizerange = (10, 30)), color = (; colormap = :batlow))
    Theme(size = (640, 700))
end
````
![](images/README-84.png)

## Particle physics: a Feynman diagram

A Feynman diagram draws a collision of particles as lines that meet at points. This one shows how
an electron and a positron annihilate into a photon, which turns into a quark and an antiquark,
and the quark gives off a gluon. Electron–positron collisions that ended with three jets of
particles in this way were the first evidence of the gluon, at the PETRA collider in 1979.

The diagram has no data to measure: its table is its structure. `vertices` places the points by
hand, as complex numbers, so that `im * d` turns a direction `d` by a right angle. `propagators`
lists the lines between them, with the particle and a label for each.

````julia
vertices = (
    e1 = 0 + 1im,
    e2 = 0 - 1im,
    a = 1 + 0im,
    b = 2.2 + 0im,
    q = 3.5 + 1.1im,
    g = 2.85 + 0.55im,
    gluon = 3.6 + 0.05im,
    qbar = 3.5 - 1.1im,
)

propagators = [
    (from = :e1, to = :a, particle = :fermion, label = "e⁻"),
    (from = :a, to = :e2, particle = :fermion, label = "e⁺"),
    (from = :a, to = :b, particle = :photon, label = "γ"),
    (from = :b, to = :g, particle = :fermion, label = ""),
    (from = :g, to = :q, particle = :fermion, label = "q"),
    (from = :qbar, to = :b, particle = :fermion, label = "q̄"),
    (from = :g, to = :gluon, particle = :gluon, label = "g"),
]
````

`Propagator` is the mark: a line from `from` to `to`. Its look depends on the particle, so `path`
has a method for each, chosen by `Val(particle)`: a straight line for a fermion, a wave for a
photon, and a coil for a gluon. On a fermion line, a triangle in the middle points the way the
particle travels. Its corners are in `pixels` from the middle of the line, so it keeps its size
when the diagram is drawn larger. A label sits beside the middle of each line. The struct has no
fields `x` and `y`, and the mapping gives no positions: each line is drawn where its vertices are.

````julia
function path(::Val{:fermion}, from, to)
    return [from, to]
end

function path(::Val{:photon}, from, to)
    along = to - from
    return [
        from + s * along + 0.06sin(2π * 6s) * im * along / abs(along) for
        s in range(0, 1; length = 300)
    ]
end

function path(::Val{:gluon}, from, to)
    along = (to - from) / abs(to - from)
    θ = 2π * 6 .* range(0, 1; length = 400)
    return @. from + (abs(to - from) * θ / 12π - 0.05sin(θ)) * along -
              0.07(1 - cos(θ)) * im * along
end

struct Propagator
    from::ComplexF64
    to::ComplexF64
    particle::Symbol
    label::String
end

function Grafico.visual(p::Propagator)
    middle = (p.from + p.to) / 2
    side = im * (p.to - p.from) / abs(p.to - p.from)
    line = visual(
        Lines,
        reim.(path(Val(p.particle), p.from, p.to));
        color = :black,
        linewidth = 1.6,
    )
    at = middle + 0.2side
    label = visual(
        Makie.Text,
        real(at),
        imag(at);
        text = p.label,
        align = (:center, :center),
        fontsize = 20,
    )
    p.particle === :fermion || return line + label
    along = (p.to - p.from) / abs(p.to - p.from)
    # a triangle, in pixels
    head = [7along, -5along + 4im * along, -5along - 4im * along]
    corners = [
        (real(middle) + pixels(real(c)), imag(middle) + pixels(imag(c)))
        for c in head
    ]
    arrow = visual(Poly, corners; color = :black)
    return line + arrow + label
end

@plot data(propagators) begin
    mapping(
        from = :from => (v -> vertices[v]),
        to = :to => (v -> vertices[v]),
        particle = :particle,
        label = :label,
    ) * visual(Propagator)
    Theme(size = (640, 420), Axis = (; aspect = DataAspect(), blank...))
end
````
![](images/README-88.png)

## Climate: a year of temperatures in each city

A mark can draw a small plot of its own. Each city below sits at its latitude and its mean temperature
over the year, and draws there the curve of its twelve months, from January on the left to
December on the right. The curves show what the two numbers alone hide: the year swings more far
from the equator and inside continents, and its cold months move from January in the north to
July in the south. `climate` gives rough monthly means from each city's yearly mean and swing.

````julia
cities = [
    ("Yakutsk", 62.0, -8.8, 30.0),
    ("Reykjavik", 64.1, 5.0, 5.5),
    ("Moscow", 55.8, 5.8, 13.0),
    ("London", 51.5, 11.3, 6.5),
    ("Ulaanbaatar", 47.9, -0.4, 21.0),
    ("Rome", 41.9, 15.7, 8.5),
    ("Delhi", 28.6, 25.0, 9.0),
    ("Singapore", 1.3, 27.5, 0.8),
    ("Nairobi", -1.3, 19.0, 1.5),
    ("Lima", -12.0, 19.5, 3.0),
    ("Johannesburg", -26.2, 16.0, 5.0),
    ("Sydney", -33.9, 18.0, 4.5),
    ("Ushuaia", -54.8, 6.0, 4.5),
]

climate = [
    (;
        city,
        latitude,
        mean,
        month = m,
        temperature = mean - sign(latitude) * swing * cos(2π * (m - 1) / 12),
        hemisphere = latitude > 0 ? "North" : "South",
    ) for (city, latitude, mean, swing) in cities for m = 1:12
]
````

`Year` is the mark for one city. Its first field is a vector, so it holds the twelve rows of its
group, and `group = :city` makes each city a group. The positions of the mapping fill the fields
`x` and `y`, positions on the axes, as their types say; the mark draws its months as a curve that
shrinks the year into a small box around the city's place. A dot marks the place itself, and the
name of the city sits under it.

````julia
struct Year
    x::Vector{XChannel}
    y::Vector{YChannel}
    month::Vector{Int}
    temperature::Vector{Float64}
    city::Vector{String}
    color::ColorChannel
end

function Grafico.visual(year::Year)
    x0, y0 = first(year.x), first(year.y)
    curve = visual(
        Lines,
        x0 .+ 0.7 .* (year.month .- 6.5),
        y0 .+ 0.2 .* (year.temperature .- y0);
        color = year.color,
        linewidth = 2,
    )
    place =
        visual(CircleMark; x = x0, y = y0, r = pixels(2.5), color = year.color)
    bottom = y0 + 0.2(minimum(year.temperature) - y0)
    name = visual(
        Makie.Text,
        x0,
        bottom - 0.5;
        text = first(year.city),
        align = (:center, :top),
        fontsize = 10,
        color = :gray35,
    )
    return curve + place + name
end

@plot data(climate) begin
    mapping(
        :latitude => "Latitude (°)",
        :mean => "Mean temperature over the year (°C)";
        month = :month,
        temperature = :temperature,
        city = :city,
        color = binned(:hemisphere) => "Hemisphere",
        group = :city,
    ) * visual(Year)
    scales(color = (; palette = ["#c2410c", "#0369a1"]))
    Theme(size = (720, 520))
end
````
![](images/README-92.png)


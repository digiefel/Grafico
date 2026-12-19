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

noise(i) = sin(12.9898i) * 43758.5453 % 1          # a fixed number between -1 and 1 for each i

function tree(i, species, a, b, site)
    diameter = round(10 + 45abs(noise(7i)); digits = 1)
    return (; species, site, diameter, height = round(a * diameter^b * (1 + 0.08noise(i)); digits = 1))
end

trees = [tree(100s + 10k + j, species, a, b, site)
         for (s, (species, a, b)) in enumerate((("oak", 2.0, 0.55), ("pine", 1.2, 0.8), ("birch", 3.0, 0.4)))
         for (k, site) in enumerate(("north", "south")) for j in 1:10]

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
weather = [(city = city, year = year, month = m,
            temperature = round(base + swing * sin(2π * (m - 4) / 12) + 1.5noise(m + 13year); digits = 1),
            rainfall = round(max(0, rain * (1.2 + cos(2π * (m - 1) / 12)) + 7noise(m + 7year)); digits = 1))
           for (city, base, swing, rain) in (("Oslo", 6.0, 9.0, 60.0), ("Rome", 16.0, 8.0, 50.0), ("Lima", 19.0, 3.0, 8.0))
           for year in 2021:2024 for m in 1:12]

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
survey = [(country = country, answer = answers[1 + floor(Int, 3abs(noise(i + offset))) % 3])
          for (country, offset) in (("Norway", 0), ("Peru", 500)) for i in 1:120]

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
data(trees) * mapping(:diameter, :height; color = :species) * visual(Scatter)
````
![](images/README-8.png)

## A value computed for each row

`[:height, :diameter] => f` passes two columns to `f`, one row at a time, and `=> :slenderness`
names the value. The name is also the axis title.

````julia
data(trees) * mapping(:diameter, [:height, :diameter] => ((h, d) -> 100h / d) => :slenderness; color = :species) *
    visual(Scatter)
````
![](images/README-10.png)

## Facets

`col` places the trees of each site in a column of panels of their own, and `row` would place them
in rows. `wrap` fills a grid with one panel for each value, row after row.

````julia
data(trees) * mapping(:diameter, :height; color = :species, col = :site) * visual(Scatter)
````
![](images/README-12.png)

## Box plots with the points on top

````julia
@plot data(trees) * mapping(:species, :height) begin
    visual(BoxPlot)
    visual(Scatter; alpha = 0.5)
end

# Without @plot:
# data(trees) * mapping(:species, :height) *
#     (visual(BoxPlot) + visual(Scatter; alpha = 0.5))
````
![](images/README-14.png)

## A histogram of each group, as a density

Makie's plot types draw the data, with their own settings: here `Hist` with 12 bins, each scaled
so that the area of each histogram is 1.

````julia
data(trees) * mapping(:height; color = :species) * visual(Hist; bins = 12, normalization = :pdf, alpha = 0.6)
````
![](images/README-16.png)

## Bars coloured by their height

`Hist` counts the trees in each bin and draws a bar for each bin. `color = scaled(:y)` colours each
bar by its height, the number of trees in it.

````julia
data(trees) * mapping(:height; color = scaled(:y)) * visual(Hist; bins = 12)
````
![](images/README-18.png)

## The mean of each group as a line

The colour makes a group of each species, so `mean(:diameter)` computes the mean diameter of each
species, with `mean` from Julia's `Statistics`. The result is a table with one row for each
species, and `* visual(VLines)` draws it with the mapping of the plot: the mean diameter on x, in
the colour of its species. Inside `@plot`, a call on columns such as `mean(:diameter)` is short for
`apply(:diameter => mean)`, which also works outside `@plot`.

````julia
@plot data(trees) * mapping(:diameter; color = :species) begin
    visual(Density; alpha = 0.4)
    mean(:diameter) * visual(VLines; linestyle = :dash)
end

# Without @plot:
# data(trees) * mapping(:diameter; color = :species) *
#     (visual(Density; alpha = 0.4) +
#      apply(:diameter => mean) * visual(VLines; linestyle = :dash))
````
![](images/README-20.png)

## A smooth curve for each group and one for all trees

`mapping(color = nothing)` removes the colour, so the second curve takes all trees as one group.

````julia
@plot data(trees) * mapping(:diameter, :height; color = :species) begin
    visual(Scatter; alpha = 0.5)
    visual(Smooth)
    mapping(color = nothing) * visual(Smooth; color = :black, linestyle = :dash)
end

# Without @plot:
# data(trees) * mapping(:diameter, :height; color = :species) *
#     (visual(Scatter; alpha = 0.5) +
#      visual(Smooth) +
#      mapping(color = nothing) * visual(Smooth; color = :black, linestyle = :dash))
````
![](images/README-22.png)

## The share of each answer within each country

To get the share of each answer in each country, count the people who gave each answer, then
divide each count by the number of people asked in that country.

`c = length(:answer) => :count` counts the rows of each group and puts the count in a column named
`count`. The colour splits the rows by country, and `group = :answer` splits them further by
answer, so `c` has one row for each country and answer:

````julia
share(n) = n ./ sum(n)

shares = @plot data(survey) * mapping(:answer; color = :country, dodge = :country, group = :answer) begin
    c = length(:answer) => :count
    s = c * share(:count) => :share
    s * mapping(y = :share) * visual(BarPlot)
end

# Without @plot:
# data(survey) * mapping(:answer; color = :country, dodge = :country, group = :answer) *
#     apply(:answer => length => :count) *
#     apply(:count => share => :share) *
#     mapping(:share) * visual(BarPlot)

results(shares).c
````

````
Result with 6 rows
 country  answer  count
 ───────  ──────  ─────
 Norway   maybe   45   
 Norway   yes     33   
 Norway   no      42   
 Peru     no      47   
 Peru     maybe   43   
 Peru     yes     30   
````

`s = c * share(:count) => :share` computes on the table `c`. `c` keeps the colour but not `group`,
so this time the rows split by country alone, and `share` divides the three counts of each country
by their sum:

````julia
shares
````
![](images/README-26.png)

## Bars with their count written on top

Inside `mapping`, a call without a dot gets the whole column of each group: `length(:answer)`
counts the rows of each group, and `=> :count` names the value. The colour makes a group of each
answer, and the columns of panels split each answer by country. The text line reads the count by
its name.

````julia
@plot data(survey) * mapping(:answer, length(:answer) => :count; color = :answer, col = :country) begin
    visual(BarPlot)
    mapping(text = :count) * visual(Makie.Text; align = (:center, :bottom))
end

# Without @plot:
# data(survey) * mapping(:answer; color = :answer, col = :country) *
#     apply(:answer => length => :count) * mapping(:count) *
#     (visual(BarPlot) +
#      mapping(text = :count) * visual(Makie.Text; align = (:center, :bottom)))
````
![](images/README-28.png)

## The mean and spread of each month, as points and error bars

`spread` returns the mean and the standard deviation of a group's temperatures. The colour makes a
group of each city, and `group = :month` splits each city by month, so `spread` gets the four
temperatures of one city in one month, one for each year.

````julia
spread(t) = (; temperature = mean(t), sd = std(t))

@plot data(weather) * mapping(:month, :temperature; color = :city, group = :month) begin
    s = spread(:temperature)
    s * visual(Scatter)
    mapping(s.month, s.temperature, s.sd) * visual(Errorbars)
end

# Without @plot:
# data(weather) * mapping(:month, :temperature; color = :city, group = :month) *
#     apply(:temperature => spread) *
#     (visual(Scatter) + mapping(:sd) * visual(Errorbars))
````
![](images/README-30.png)

## A mean on a logarithmic axis

`scaled(:y)` reads the y of each row as the axis places it, here its logarithm. The mean of the
logarithms, placed back on the axis, is the geometric mean of the heights.

````julia
@plot data(trees) * mapping(:species, :height; color = :species) begin
    visual(Scatter; alpha = 0.4)
    g = mean(scaled(:y))
    g * visual(Scatter; marker = :hline, markersize = 40)
    coord(y = (; scale = log10))
end

# Without @plot:
# data(trees) * mapping(:species, :height; color = :species) *
#     (visual(Scatter; alpha = 0.4) +
#      apply(scaled(:y) => mean) * visual(Scatter; marker = :hline, markersize = 40)) *
#     coord(y = (; scale = log10))
````
![](images/README-32.png)

## Points coloured by a value of their group

`m` holds the median height of each species, and each tree takes the median of its own species as
its colour. `"median height"` is the title of the colour bar.

````julia
medians = @plot data(trees) * mapping(:diameter, :height; marker = :species) begin
    m = median(:height)
    mapping(color = m.height => "median height") * visual(Scatter; markersize = 10)
end

# Without @plot, the medians come from the plot `medians`, through `results`:
# m = results(medians).m
# h = Dict(zip(m.species, m.height))
# data(trees) * mapping(:diameter, :height; marker = :species,
#     color = :species => (s -> h[s]) => "median height") * visual(Scatter; markersize = 10)
````
![](images/README-34.png)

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

`bin` turns a diameter into the middle of its bin of 10 cm, so 23 becomes 25. With a dot,
`bin.(:diameter)` runs once for each row, as Julia's broadcasting does. `group = bin.(:diameter)`
splits the trees of each species by bin, and `mean(:height)`, without a dot, gives the mean height
of each species in each bin. The diameter of each mean is the value `bin` gave, the middle of the
bin. The line joins the means in the order
of the rows, so the trees are sorted by diameter first.

````julia
bin(d) = 10 * floor(d / 10) + 5

@plot data(sort(trees; by = tree -> tree.diameter)) * mapping(:diameter, :height; color = :species) begin
    visual(Scatter; alpha = 0.4)
    mapping(bin.(:diameter), mean(:height); group = bin.(:diameter)) * visual(ScatterLines)
end

# Without @plot:
# data(sort(trees; by = tree -> tree.diameter)) * mapping(:diameter, :height; color = :species) *
#     (visual(Scatter; alpha = 0.4) +
#      mapping(group = :diameter => bin) * apply(:height => mean) * visual(ScatterLines))
````
![](images/README-38.png)

## A group's mean next to its rows

Here x is the diameter of each tree, which varies within a species, so the mean height of each
species repeats on each of its rows, and the line runs across the whole species at that height.

````julia
@plot data(trees) * mapping(:diameter, :height; color = :species) begin
    visual(Scatter; alpha = 0.5)
    mapping(y = mean(:height)) * visual(Lines)
end

# Without @plot:
# data(trees) * mapping(:diameter, :height; color = :species) *
#     (visual(Scatter; alpha = 0.5) + apply(:height => mean; rows = true) * visual(Lines))
````
![](images/README-40.png)

## A running total for each group

`cumsum` gets the rainfall of one city, month by month, and returns the rainfall since January for
each month. Because it returns one value for each row, `r` keeps every row, with its month.

````julia
@plot data(filter(row -> row.year == 2024, weather)) * mapping(:month, :rainfall; color = :city) begin
    r = cumsum(:rainfall)
    r * visual(ScatterLines)
end

# Without @plot:
# data(filter(row -> row.year == 2024, weather)) * mapping(:month, :rainfall; color = :city) *
#     apply(:rainfall => cumsum) * visual(ScatterLines)
````
![](images/README-42.png)

## The largest value of each group, labelled

`apply(hottest)` gives `hottest` all the rows of one city, as a vector of named tuples like the
table given to `data`. `argmax` returns the row with the highest temperature, so `p` holds one row
for each city. `p * visual(Scatter)` draws that row at its month and temperature, and the text
line writes the city's name next to it.

````julia
hottest(rows) = argmax(row -> row.temperature, rows)

oslo_rome = filter(row -> row.year == 2024 && row.city != "Lima", weather)

@plot data(oslo_rome) * mapping(:month, :temperature; color = :city) begin
    visual(Lines)
    p = apply(hottest)
    p * visual(Scatter)
    p * mapping(text = :city) * visual(Makie.Text; align = (:left, :bottom))
end

# Without @plot:
# data(oslo_rome) * mapping(:month, :temperature; color = :city) *
#     (visual(Lines) +
#      apply(hottest) * (visual(Scatter) + mapping(text = :city) * visual(Makie.Text; align = (:left, :bottom))))
````
![](images/README-44.png)

## Edges darker than their fill

`pixels(:color)` reads the colour of each point as it is drawn, after the colour scale has turned
the species into a colour, and `darker` makes the edge from it.

````julia
darker(c) = RGBAf(0.6c.r, 0.6c.g, 0.6c.b, c.alpha)

data(trees) * mapping(:diameter, :height; color = :species, strokecolor = pixels(:color => darker)) *
    visual(Scatter; markersize = 12, strokewidth = 2)
````
![](images/README-46.png)

## A theme

Multiplying a plot by a Makie `Theme` sets its appearance.

````julia
data(trees) * mapping(:diameter, :height; color = :species) * visual(Scatter) *
    Theme(fontsize = 18, Axis = (; xgridvisible = false, ygridvisible = false))
````
![](images/README-48.png)

# Larger plots

The plots below bring their own data and combine several of the pieces above. Several hide the
axes, which suits a picture more than a measurement. `blank` is the part of a Makie theme that
does it, kept here to reuse:

````julia
blank = (; xgridvisible = false, ygridvisible = false, xticksvisible = false, yticksvisible = false,
    xticklabelsvisible = false, yticklabelsvisible = false, xlabelvisible = false, ylabelvisible = false,
    leftspinevisible = false, rightspinevisible = false, topspinevisible = false, bottomspinevisible = false)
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
    a, b = w > h ?
        (Rect2f(piece.origin, (t * w, h)), Rect2f(piece.origin + Vec2f(t * w, 0), ((1 - t) * w, h))) :
        (Rect2f(piece.origin, (w, t * h)), Rect2f(piece.origin + Vec2f(0, t * h), (w, (1 - t) * h)))
    return vcat(split_canvas(a, depth - 1, 2i), split_canvas(b, depth - 1, 2i + 1))
end

paint(i) = abs(noise(11i)) < 0.62 ? "white" : ("#d40920", "#1356a2", "#f7d842", "#111111")[1 + i % 4]

canvas = [(piece = piece, paint = paint(i)) for (i, piece) in enumerate(split_canvas(Rect2f(0, 0, 1, 1), 7))]

@plot data(canvas) * mapping(:piece; color = :paint => verbatim) begin
    visual(Poly; strokecolor = :black, strokewidth = 12)
    Theme(size = (800, 800), Axis = blank)
end
````
![](images/README-52.png)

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
dark(; settings...) = merge(Theme(; settings...), Theme(backgroundcolor = night, textcolor = colorant"#cbd5e1",
    Axis = (; blank..., backgroundcolor = night), Legend = (; backgroundcolor = night, framevisible = false)))

family(category) = replace(category, r"^unknown, (but )?(probably|predicted to be) (an? )?" => "")
families = ["alkali metal", "alkaline earth metal", "transition metal", "post-transition metal", "lanthanide",
            "actinide", "metalloid", "polyatomic nonmetal", "diatomic nonmetal", "noble gas"]
palette = ["#ff6b6b", "#ffa94d", "#4dabf7", "#63e6be", "#f783ac", "#b197fc", "#a9e34b", "#ffd43b", "#ffec99", "#e599f7"]

elements118 = [elements[n] for n in 1:118]
known(e) = !isnan(e.melt.val)
melt(e) = known(e) ? round(Int, e.melt.val) : 0
kelvin(e) = known(e) ? "$(melt(e)) K" : "unknown"
rank = Dict(e.number => i for (i, e) in enumerate(sort(elements118; by = melt, rev = true)))
longest = maximum(melt, elements118)

cells = map(elements118) do e
    (symbol = e.symbol, kelvin = kelvin(e), family = family(e.category),
     piece = Rect2f(e.xpos - 0.46, -e.ypos - 0.46, 0.92, 0.92),
     x = e.xpos, y = -e.ypos + 0.1, vx = e.xpos, vy = -e.ypos - 0.28)
end

ranked = map(elements118) do e
    column, row = divrem(rank[e.number] - 1, 40)
    left, length = 1.2 + 6column, 3.9 * melt(e) / longest
    (symbol = e.symbol, kelvin = kelvin(e), family = family(e.category),
     piece = Rect2f(left, -row - 0.36, length, 0.72),
     x = left - 0.15, y = -row, vx = left + length + 0.12, vy = -row)
end

chart(rows; symbol, value) = data(rows) * mapping(color = :family => sorter(families) => "") * (
    mapping(:piece) * visual(Poly) +
    mapping(:x, :y; text = :symbol, color = nothing) * visual(Makie.Text; font = :bold, rotation = 0, symbol...) +
    mapping(:vx, :vy; text = :kelvin, color = nothing) * visual(Makie.Text; fontsize = 7, rotation = 0, value...)) *
    scales(color = (; palette)) * legend(position = :bottom) *
    dark(size = (1000, 640), Legend = (; nbanks = 2, patchsize = (14, 14)))

table = chart(cells; symbol = (align = (:center, :center), color = night, fontsize = 18),
                     value = (align = (:center, :center), color = RGBAf(0.04, 0.06, 0.1, 0.75)))
````
![](images/README-54.png)

`to(fig => bars)` turns the figure of the table into the ranked bars: each cell flies to its place
in the ranking and stretches into its bar, while its symbol and melting point follow it and
change colour. `to(fig => table)` brings them back, so the animation loops. Tungsten melts
highest, at 3695 K, and helium lowest. The text sets `rotation = 0` in both charts, because a
morph moves between two plots only when they set the same attributes.

````julia
bars = chart(ranked; symbol = (align = (:right, :center), color = colorant"#e2e8f0", fontsize = 9),
                     value = (align = (:left, :center), color = RGBAf(0.58, 0.64, 0.72, 1)))

fig = figure(table)
playback = Grafico.plan(sequence(hold(2), to(fig => bars; duration = 3), hold(3.5), to(fig => table; duration = 3), hold(0.5)))
````

![The cells of the periodic table fly into three ranked columns of melting points](images/periodic.gif)

## Astronomy: successive pulses of a pulsar

A pulsar is a spinning neutron star whose beam of radio waves sweeps past the Earth once per
turn, so a radio telescope receives a short pulse at each turn. Each pulse looks different: within
a fixed window, a few narrow *subpulses* appear, and in some pulsars, such as the first one found,
CP 1919, they drift a little earlier in each pulse. The cover of Joy Division's album Unknown
Pleasures shows 80 such pulses of CP 1919, stacked from top to bottom.

`pulse(n)` simulates the `n`th pulse: a broad window, three subpulses that drift by a fixed step
from one pulse to the next, and a jagged noise. `trace` draws one pulse as a mark of two parts:
a polygon in the colour of the background, whose top edge is the pulse lifted to the pulse's row,
and a line along that edge. `visual(f)` draws the rows in order, from the back to the front, so
each polygon hides the pulses behind it. `tint` moves the colour of the line from a cold to a
warm white down the stack.

````julia
offsets = range(-4, 4; length = 300)

function pulse(n)
    window = exp.(-(offsets ./ 1.5) .^ 4)
    drift = 0.06n
    subpulses = sum(h * exp.(-((offsets .- (mod(c - drift + 2, 4) - 2 + 0.15noise(n * c))) ./ 0.16) .^ 2)
                    for (c, h) in ((-1.4, 1 + 2abs(noise(5n))), (-0.5, 1.5 + 3abs(noise(7n))), (0.4, 1 + 3abs(noise(11n))), (1.2, 2abs(noise(13n)))))
    jagged = 0.35abs.(noise.(1000n .+ (1:300))) .+ 0.6
    return window .* (subpulses .+ 1) .* jagged .+ 0.03abs.(noise.(3000n .+ (1:300)))
end

tint(n) = RGBf(0.74 + 0.24n / 80, 0.84, 1.0 - 0.3n / 80)

function trace(n)
    top = Point2f.(offsets, 1.4 .* pulse(n) .- n)
    cover = Style(color = night, strokewidth = 0) * PolygonMark([top; [Point2f(4, -n - 2), Point2f(-4, -n - 2)]])
    return cover + Style(color = tint(n), linewidth = 1.3) * LineMark(top)
end

data((; pulse = 1:80)) * mapping(:pulse) * visual(trace) * dark(size = (600, 760))
````
![](images/README-59.png)

## Dynamics: two million points of an attractor

The Clifford attractor sends a point to a new place with a sine and a cosine of the old one, again
and again. Two million steps trace a figure that no line or scatter plot could show: the points
overlap thousands of times. `DataShader`, a Makie plot type, counts the points that fall in each
pixel and colours the pixel by the count. It takes one column of points.

````julia
function clifford(n; a = -1.3, b = -1.3, c = -1.8, d = -1.9)
    x, y = 0.1, 0.1
    points = Vector{Point2f}(undef, n)
    for i in 1:n
        x, y = sin(a * y) + c * cos(a * x), sin(b * x) + d * cos(b * y)
        points[i] = Point2f(x, y)
    end
    return points
end

data((; point = clifford(2_000_000))) * mapping(:point) * visual(Makie.DataShader; colormap = :inferno) *
    Theme(size = (600, 600), Axis = blank)
````
![](images/README-61.png)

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
tail = @lift states[$moment-299:$moment]
now = @lift states[$moment:$moment]

attractor = @plot data(states) begin
    mapping(:x, :y, :z; color = :speed => "Speed") * visual(Lines; linewidth = 0.6, alpha = 0.35)
    mapping(:x, :y, :z => (z -> 0.0)) * visual(Lines; shadow...)
    mapping(:x, :y => (y -> 32.0), :z) * visual(Lines; shadow...)
    data(tail) * mapping(:x, :y, :z; color = :speed => "Speed") * visual(Lines; linewidth = 4)
    data(now) * mapping(:x, :y, :z; color = :speed => "Speed") *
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

A *mark* is a shape that Grafico draws as it is written, such as `CircleMark(r = 0.2)`, a circle
of radius 0.2 in data units, or `Segment((-0.09, 0), (0.09, 0))`, a line. `T(x, y)` moves a mark
by `(x, y)`, `R(angle)` turns it, and `Style(...)` gives it Makie attributes; `*` applies them, and
`+` puts marks together. `charge` builds a charge from marks: three faint discs for a glow, a disc
with a white edge, and its sign drawn as lines, so that the sign sits exactly at the centre.

The plot has three layers of data under the marks. `grid` holds the electric potential on a grid,
squashed by a logarithm so that it stays readable near the charges, and `Contourf` paints it in
bands: red where the potential is positive, blue where it is negative. `fieldline` follows the
field from a point next to the positive charge until it reaches a negative charge or leaves the
picture; `fieldlines` holds 24 such lines, and `group` draws each one separately. `middles` holds the
middle point of each line and the direction there, and `visual(f)` draws an arrow mark at each,
because `visual(f)` draws the mark that `f` returns for each row.

````julia
charges = [(x = -1.2, y = 0.0, q = 2.0), (x = 1.0, y = 0.9, q = -1.0), (x = 1.0, y = -0.9, q = -1.0)]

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
grid = [(x = x, y = y, potential = squash(potential(x, y))) for x in range(-3.2, 3.2; length = 260) for y in range(-2.2, 2.2; length = 180)]

# One step goes half a step along the field, reads the field there, and goes a whole step in that
# direction from the start: it stays on curved lines better than a whole step at once.
function fieldline(start; step = 0.01)
    points = [start]
    direction(p) = field(p...) ./ hypot(field(p...)...)
    for _ in 1:3000
        p = points[end]
        push!(points, p .+ step .* direction(p .+ step / 2 .* direction(p)))
        x, y = points[end]
        (abs(x) > 3.2 || abs(y) > 2.2 || any(c -> c.q < 0 && hypot(x - c.x, y - c.y) < 0.12, charges)) && break
    end
    return points
end

starts = [(-1.2 + 0.12cos(θ), 0.12sin(θ)) for θ in range(π / 24, 2π + π / 24; length = 25)[1:24]]
paths = fieldline.(starts)
fieldlines = [(x = x, y = y, line = i) for (i, path) in enumerate(paths) for (x, y) in path]
middles = map(paths) do path
    (x1, y1), (x2, y2) = path[end ÷ 2], path[end ÷ 2 + 1]
    (x = x1, y = y1, angle = atan(y2 - y1, x2 - x1))
end

glow(colour) = sum(Style(color = (colour, 0.10)) * CircleMark(r = r) for r in (0.5, 0.38, 0.29))
bar(from, to) = Style(color = :white, linewidth = 3) * Segment(from, to)
charge(colour, sign) = glow(colour) + Style(color = colour, strokecolor = :white, strokewidth = 1.5) * CircleMark(r = 0.2) +
    bar((-0.09, 0), (0.09, 0)) + (sign > 0 ? bar((0, -0.09), (0, 0.09)) : CircleMark(r = 0))

colours = cgrad([colorant"#2563eb", colorant"#1e3a8a", night, colorant"#7f1d1d", colorant"#ef4444"])

electric = @plot mapping() begin
    data(grid) * mapping(:x, :y, :potential) * visual(Contourf; levels = 24, colormap = colours)
    data(fieldlines) * mapping(:x, :y; group = :line => nonnumeric) * visual(Lines; color = (:white, 0.55), linewidth = 1)
    data(middles) * mapping(:x, :y, :angle) *
        visual((x, y, angle) -> T(x, y) * R(angle) * Style(color = :white, arrowsize = 8) * ArrowMark((-6px, 0), (6px, 0)))
    T(-1.2, 0) * charge(colorant"#ef4444", +1)
    T(1.0, 0.9) * charge(colorant"#3b82f6", -1)
    T(1.0, -0.9) * charge(colorant"#3b82f6", -1)
    coord(aspect = DataAspect(), x = (; limits = (-3.2, 3.2)), y = (; limits = (-2.2, 2.2)))
end
electric * dark(size = (900, 640))
````
![](images/README-70.png)

## Meteorology: a weather map drawn with marks

A weather map draws each station as a *station model*, a small symbol that packs several
measurements into one place, and Grafico draws it as one mark for each row. The circle is filled in
proportion to the cloud cover, in eighths of the sky; `cloud` fills a sector from the top,
clockwise. The *wind barb* is a staff that points to where the wind comes from, with feathers at
its end that count the speed: a pennant for each 50 knots, a long feather for each 10 and a short
one for 5, as `feathers` builds them. The temperature in °C sits at the upper left, and the
pressure at the upper right, written as weather maps do: the last three digits of the pressure in
tenths of a hectopascal, so 1004.2 hPa reads 042.

`symbol` builds the station model of the row: `R(s.from)` turns the barb, and `T(x, y)` moves
the whole symbol to the station. The colour role, the wind speed, reaches every part of the mark
whose `Style` sets no colour, so the barbs take the colours of the scale and the circles and
texts keep theirs.

The stations sit around a low-pressure system: `pressure` is the pressure in hectopascals, and the
wind blows along the isobars, anticlockwise, and a little towards the low. Two *fronts*, where
cold and warm air meet, run out of the low: `front` draws a line with triangles or half discs on
the side the front moves towards, every 1.1 units along the line. They are marks too, but
written once, as lines of the plot without data.

````julia
low = (x = -1.0, y = 0.5)
pressure(x, y) = 1013 - 30exp(-((x - low.x)^2 + (y - low.y)^2) / 30) + 0.6y
# The slope of the pressure, from small differences. The wind is the slope turned a quarter turn,
# along the isobars, plus a little of it towards the low.
function wind(x, y)
    h = 1e-3
    gx = (pressure(x + h, y) - pressure(x - h, y)) / 2h
    gy = (pressure(x, y + h) - pressure(x, y - h)) / 2h
    return -gy - 0.35gx, gx - 0.35gy
end

stations = [begin
        x, y = x0 + 0.6noise(3i), y0 + 0.6noise(5i)
        u, v = wind(x, y)
        (x = x, y = y, station = i, knots = round(Int, 7 * hypot(u, v) + 3 + 4abs(noise(7i))),
         from = atan(-v, -u), cover = clamp(round(Int, 8 - hypot(x - low.x, y - low.y) / 1.2 + 2noise(11i)), 0, 8),
         temperature = round(Int, 12 + 1.2x - 0.8y + 2noise(13i)), pressure = pressure(x, y))
    end for (i, (x0, y0)) in enumerate((x, y) for x in -9.5:2:9.5 for y in -6.5:2:6.5 if hypot(x - low.x, y - low.y) > 1.3)]

ink = colorant"#1f2933"
paper = colorant"#f7f4ec"

function feathers(knots)
    knots = 5round(Int, knots / 5)
    pennants, rest = divrem(knots, 50)
    longs, rest = divrem(rest, 10)
    marks, s = AbstractMark[], 1.0
    for _ in 1:pennants
        push!(marks, PolygonMark([(s, 0), (s - 0.16, 0), (s + 0.02, 0.32)])); s -= 0.2
    end
    for _ in 1:longs
        push!(marks, Segment((s, 0), (s + 0.1, 0.32))); s -= 0.13
    end
    rest == 5 && push!(marks, Segment((s, 0), (s + 0.05, 0.16)))
    return marks
end

function cloud(cover)
    ring = Style(color = :white, strokecolor = ink, strokewidth = 1) * CircleMark(r = 0.17, n = 48)
    cover == 0 && return ring
    cover == 8 && return ring + Style(color = ink) * CircleMark(r = 0.17, n = 48)
    return ring + Style(color = ink) * SectorMark(0.17, π / 2 - 2π * cover / 8, π / 2)
end

function symbol(x, y, i)
    s = stations[Int(i)]
    barb = R(s.from) * (Segment((0.17, 0), (1.0, 0)) + sum(feathers(s.knots)))
    temp = Style(color = ink) * TextMark(string(s.temperature); fontsize = 9, align = (:right, :bottom))
    pres = Style(color = colorant"#6b7280") * TextMark(lpad(round(Int, 10s.pressure) % 1000, 3, '0'); fontsize = 9, align = (:left, :bottom))
    return T(x, y) * (barb + cloud(s.cover) + T(-0.2, 0.15) * temp + T(0.2, 0.15) * pres)
end

cold = PolygonMark([(-0.2, 0), (0.2, 0), (0, 0.34)])
warm = SectorMark(0.2, 0, π; n = 16)
function front(path, symbol, colour; gap = 1.1)
    line = Style(color = colour, linewidth = 3) * LineMark(path)
    lengths = cumsum([0; [hypot((path[i+1] .- path[i])...) for i in 1:length(path)-1]])
    marks = map(range(gap / 2, lengths[end] - gap / 2; step = gap)) do at
        i = searchsortedlast(lengths, at)
        (x1, y1), (x2, y2) = path[i], path[i + 1]
        t = (at - lengths[i]) / (lengths[i + 1] - lengths[i])
        T(x1 + t * (x2 - x1), y1 + t * (y2 - y1)) * R(atan(y2 - y1, x2 - x1)) * symbol
    end
    return line + Style(color = colour) * sum(marks)
end
curve(f, ts) = [f(t) for t in ts]
coldfront = curve(t -> (low.x - 1.5t - 1.2t^2, low.y - 6.5t), range(0, 1; length = 60))
warmfront = curve(t -> (low.x + 7t, low.y - 1.5t - 1.5t^2), range(0, 1; length = 60))

grid = [(x = x, y = y, pressure = pressure(x, y)) for x in range(-11, 11; length = 160) for y in range(-8, 8; length = 120)]

weather = @plot mapping() begin
    data(grid) * mapping(:x, :y, :pressure) * visual(Contour; levels = 984:4:1020, color = (:steelblue, 0.35), linewidth = 1, labels = true)
    front(coldfront, cold, colorant"#2563eb")
    front(warmfront, warm, colorant"#dc2626")
    T(low.x - 0.6, low.y + 0.6) * Style(color = colorant"#dc2626") * TextMark("L"; fontsize = 40, font = :bold, align = (:center, :center))
    data(stations) * mapping(:x, :y, :station; color = :knots => "Wind (knots)") * visual(symbol)
    scales(color = (; colormap = cgrad([colorant"#3b82f6", colorant"#0d9488", colorant"#d97706", colorant"#b91c1c"])))
    coord(aspect = DataAspect())
end
weather * Theme(size = (1000, 760), backgroundcolor = paper, Axis = (; blank..., backgroundcolor = paper))
````
![](images/README-72.png)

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

pattern = [(angle = θ, gain = gain(θ, n), antennas = n) for n in (2, 4, 8) for θ in range(0, 2π; length = 721)]

beams = @plot data(pattern) * mapping(:angle, :gain; color = :antennas => nonnumeric => "Antennas") begin
    visual(Lines; linewidth = 1.6)
    coord(PolarAxis; rlimits = (-40, 0), radius_at_origin = -40)
    scales(color = (; palette = ["#63e6be", "#4dabf7", "#f783ac"]))
end
beams * dark(size = (640, 560), PolarAxis = (; backgroundcolor = night, spinecolor = (:white, 0.25),
    rgridcolor = (:white, 0.1), thetagridcolor = (:white, 0.1)))
````
![](images/README-74.png)


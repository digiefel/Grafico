<!-- Written by docs/make_readme.jl from docs/gallery.jl: edit that file, not this one. -->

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

````
(xgridvisible = false, ygridvisible = false, xticksvisible = false, yticksvisible = false, xticklabelsvisible = false, yticklabelsvisible = false, xlabelvisible = false, ylabelvisible = false, leftspinevisible = false, rightspinevisible = false, topspinevisible = false, bottomspinevisible = false)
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

## Chemistry: the periodic table, and its melting points

[PeriodicTable.jl](https://github.com/JuliaPhysics/PeriodicTable.jl) holds the elements. Each
element gets a cell, a square in data units at its place in the table, with row 1 at the top, so
its row counts down. A second line writes the symbol at the same place. `color = nothing` removes
the colour role from that line, so the text takes the white of its `visual`. The text sets
`rotation = 0` because the bar chart below turns its text: a morph moves between two plots only
when they set the same attributes.

````julia
using PeriodicTable

family(category) = replace(category, r"^unknown, (but )?(probably|predicted to be) (an? )?" => "")

elements118 = [elements[n] for n in 1:118]
cells = [(symbol = e.symbol, family = family(e.category), x = e.xpos, y = -e.ypos,
          piece = Rect2f(e.xpos - 0.45, -e.ypos - 0.45, 0.9, 0.9)) for e in elements118]

table = @plot data(cells) * mapping(color = :family) begin
    mapping(:piece) * visual(Poly)
    mapping(:x, :y; text = :symbol, color = nothing) *
        visual(Makie.Text; align = (:center, :center), color = RGBf(1, 1, 1), fontsize = 14, font = :bold, rotation = 0)
    scales(color = (; palette = :tab10))
    Theme(size = (1000, 520), Axis = blank)
end
````
![](images/README-54.png)

The same two lines draw a bar chart when each cell becomes a bar: at the atomic number, as high as
the melting point in kelvin. `to(fig => bars)` turns the figure of the table into the bar chart: each
cell moves and stretches into its bar, each symbol flies to the top of its bar, and `to(fig =>
table)` brings them back, so the animation loops. The peaks are
carbon and tungsten, and the melting points rise and fall once in each row of the table.

````julia
melting = [(symbol = e.symbol, family = family(e.category), x = e.number, y = e.melt.val + 150,
            piece = Rect2f(e.number - 0.45, 0, 0.9, e.melt.val)) for e in elements118 if e.melt !== nothing]

bars = @plot data(melting) * mapping(color = :family) begin
    mapping(:piece) * visual(Poly)
    mapping(:x, :y; text = :symbol, color = nothing) *
        visual(Makie.Text; align = (:center, :center), color = RGBf(0, 0, 0), fontsize = 9, font = :bold, rotation = π / 2)
    scales(color = (; palette = :tab10))
    Theme(size = (1000, 520), Axis = blank)
end

fig = figure(table)
playback = Grafico.plan(sequence(hold(2), to(fig => bars; duration = 2.5), hold(3), to(fig => table; duration = 2.5)))
````

![The cells of the periodic table fly into a bar chart of melting points](images/periodic.gif)

## Climate: a ridge plot

A ridge plot stacks the distribution of each month, one above the other. `daily` holds a
temperature for each day of the year. `ridge` is the density of one month's temperatures, a sum of a
bell curve around each temperature, lifted to the month's own height: it returns the curve as three
columns, the temperature `x`, the baseline `low` and the top `high`. `Band` fills between `low`
and `high`. The months are colours of a continuous colour map, in calendar order, and the y ticks
name them.

````julia
months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
daily = [(month = months[m], index = m, temperature = 6 + 10sin(2π * (m - 4) / 12) + 4noise(31m + d))
         for m in 1:12 for d in 1:30]

density(t, x; width = 1.5) = sum(exp(-((x - ti) / width)^2 / 2) for ti in t) / (length(t) * width * sqrt(2π))

function ridge(index, temperature)
    x = range(-10, 25; length = 200)
    low = 13 - first(index)
    return (; x, low = fill(low, length(x)), high = low .+ 8 .* density.(Ref(temperature), x))
end

@plot data(daily) * mapping(color = :month => sorter(months)) begin
    r = ridge(:index, :temperature)
    mapping(r.x => "Temperature (°C)", r.low, r.high => "") * visual(Band; alpha = 0.85)
    scales(color = (; palette = from_continuous(:thermal)), y = (; ticks = (12:-1:1, months)))
    legend(show = false)
end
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
The colour is the time, so the line shows how the state jumps between the two wings.

````julia
function lorenz(n; step = 0.005)
    x, y, z = 1.0, 1.0, 1.0
    return map(1:n) do i
        x, y, z = x + step * 10(y - x), y + step * (x * (28 - z) - y), z + step * (x * y - 8 / 3 * z)
        (; x, y, z, time = i * step)
    end
end

data(lorenz(20_000)) * mapping(:x, :y, :z; color = :time) * visual(Lines; linewidth = 0.7)
````
![](images/README-63.png)

## Electromagnetism: the field of two charges

A *mark* is a shape that Grafico draws as it is written, such as `CircleMark(r = 0.22)`, a circle
of radius 0.22 in data units, or `ArrowMark((-8px, 0), (8px, 0))`, an arrow 16 pixels long. `T(x,
y)` moves a mark by `(x, y)`, `R(angle)` turns it, and `Style(...)` gives it Makie attributes;
`*` applies them, and `+` puts two marks together. `charge` is such a combination: a circle in
the charge's colour with its sign on top.

`visual(f)` draws a mark for each row: Grafico calls `f` with the positions of the row, here
`x`, `y` and the angle of the field, and draws the mark that `f` returns. The other roles, here
`color`, go through their scales as for any visual, so each arrow takes the colour of the field's
strength and the plot gets a colour bar. `field` adds up Coulomb's law for both charges.
`DataAspect()` gives x and y the same scale, so the charges stay round.

````julia
charges = [(x = -1.0, y = 0.0, q = 1.0), (x = 1.0, y = 0.0, q = -1.0)]

function field(x, y)
    ex, ey = 0.0, 0.0
    for c in charges
        dx, dy = x - c.x, y - c.y
        r³ = (dx^2 + dy^2)^1.5
        ex, ey = ex + c.q * dx / r³, ey + c.q * dy / r³
    end
    return ex, ey
end

near(x, y) = any(c -> hypot(x - c.x, y - c.y) < 0.35, charges)
samples = [(x = x, y = y, angle = atan(field(x, y)[2], field(x, y)[1]), strength = log10(hypot(field(x, y)...)))
          for x in -3:0.3:3 for y in -2.4:0.3:2.4 if !near(x, y)]

charge(sign, colour) = Style(color = colour, strokecolor = :black, strokewidth = 1) * CircleMark(r = 0.22) +
    Style(color = :white) * TextMark(sign; fontsize = 22, align = (:center, :center))

@plot data(samples) * mapping(:x, :y, :angle; color = :strength => "log₁₀ |E|") begin
    visual((x, y, angle) -> T(x, y) * R(angle) * ArrowMark((-8px, 0), (8px, 0)))
    T(-1, 0) * charge("+", :crimson)
    T(1, 0) * charge("−", :royalblue)
    coord(aspect = DataAspect())
    Theme(size = (700, 560))
end
````
![](images/README-65.png)

## Pharmacology: a dose–response curve on log and logit axes

The share of cells that survive a drug falls as an S-shaped curve of the dose. With the dose on a
logarithmic axis and the share on a logit axis, the logarithm of the odds, the curve of the usual
model, the Hill equation, becomes a straight line, and two drugs differ by a shift: drug B needs
ten times the dose of drug A for the same effect. The y ticks are set by hand, since the logit axis
stretches the ends.

````julia
hill(dose, half) = 1 / (1 + (dose / half)^1.5)

doses = [(dose = d, survival = hill(d, half), drug = drug)
         for (drug, half) in (("A", 2.0), ("B", 20.0)) for d in exp10.(range(-1, 3; length = 25))]

data(doses) * mapping(:dose => "Dose (µM)", :survival => "Surviving share"; color = :drug) *
    visual(ScatterLines) *
    coord(x = (; scale = log10), y = (; scale = Makie.logit)) *
    scales(y = (; ticks = [0.01, 0.05, 0.2, 0.5, 0.8, 0.95, 0.99]))
````
![](images/README-67.png)


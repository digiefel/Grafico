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
using Statistics: mean, std
using Measurements: value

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

The colour makes a group of each answer, and the columns of panels split each answer by country,
so `c` holds the number of people who gave each answer in each country. The bars take the count as
y, and the text writes it above each bar.

````julia
@plot data(survey) * mapping(:answer; color = :answer, col = :country) begin
    c = length(:answer) => :count
    c * mapping(y = :count) * visual(BarPlot)
    c * mapping(y = :count, text = :count) * visual(Makie.Text; align = (:center, :bottom))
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

## A curve fitted to each group

`power` is the curve to fit: a function of the diameter, with the parameters `a` and `b` as
keywords. `fit(power, :diameter, :height; a = 1.0, b = 0.5)` fits `power` to the diameters and
heights of each species, by least squares, starting from those values of `a` and `b`. `f` holds, for each
species, the fitted curve in the columns `diameter` and `height`, and each parameter with its
uncertainty, so `f * visual(Lines)` draws the curve on the same axes as the trees. The
legend writes the `b` of each species.

````julia
power(d; a, b) = a * d^b

fitted = @plot data(trees) * mapping(:diameter, :height; color = :species) begin
    visual(Scatter)
    f = fit(power, :diameter, :height; a = 1.0, b = 0.5)
    f * visual(Lines)
    legend(color = "$(:species): b = $(round(value(f.b); digits = 2))")
end

# Without @plot, except the legend, which reads the result `f` and has no equivalent:
# data(trees) * mapping(:diameter, :height; color = :species) *
#     (visual(Scatter) + apply([:diameter, :height] => fit(power; a = 1.0, b = 0.5)) * visual(Lines))
````
![](images/README-34.png)

`results(plot)` gives the tables that the lines of a plot computed, by name:

````julia
results(fitted).f
````

````
Result with 300 rows
 species  diameter  height  a            b            
 ───────  ────────  ──────  ───────────  ─────────────
 oak      14.1      8.456   1.94 ± 0.28  0.557 ± 0.039
 oak      14.51     8.591   1.94 ± 0.28  0.557 ± 0.039
 oak      14.91     8.724   1.94 ± 0.28  0.557 ± 0.039
 oak      15.32     8.855   1.94 ± 0.28  0.557 ± 0.039
 oak      15.72     8.985   1.94 ± 0.28  0.557 ± 0.039
 oak      16.13     9.114   1.94 ± 0.28  0.557 ± 0.039
 ⋮ 294 more rows
````

## Points coloured by their group's fitted value

`f.b` is the fitted exponent of each species, and each tree takes the exponent of its own species
as its colour. The exponent is a `Measurement`, a number with its uncertainty, so `value`, from
Measurements.jl, takes the number alone for the colour scale. `"exponent b"` is the title of the
colour bar.

````julia
@plot data(trees) * mapping(:diameter, :height; marker = :species) begin
    f = fit(power, :diameter, :height; a = 1.0, b = 0.5)
    mapping(color = f.b => value => "exponent b") * visual(Scatter; markersize = 10)
end

# Without @plot, the exponents come from the fit of the plot `fitted` above, through `results`:
# f = results(fitted).f
# b = Dict(zip(f.species, value.(f.b)))
# data(trees) * mapping(:diameter, :height; marker = :species,
#     color = :species => (s -> b[s]) => "exponent b") * visual(Scatter; markersize = 10)
````
![](images/README-38.png)

## The mean of each bin

`bin` turns a diameter into the middle of its bin of 10 cm, so 23 becomes 25. `group =
bin(:diameter)` splits the trees of each species by bin, and `mean(:height)` gives the mean height
of each species in each bin. The diameter of each mean is the value `bin` gave, the middle of the
bin. The line joins the means in the order
of the rows, so the trees are sorted by diameter first.

````julia
bin(d) = 10 * floor(d / 10) + 5

@plot data(sort(trees; by = tree -> tree.diameter)) * mapping(:diameter, :height; color = :species) begin
    visual(Scatter; alpha = 0.4)
    mean(:height) * mapping(group = bin(:diameter)) * visual(ScatterLines)
end

# Without @plot:
# data(sort(trees; by = tree -> tree.diameter)) * mapping(:diameter, :height; color = :species) *
#     (visual(Scatter; alpha = 0.4) +
#      mapping(group = :diameter => bin) * apply(:height => mean) * visual(ScatterLines))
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


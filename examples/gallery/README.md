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

A plot type such as `Hist` makes elements of its own, its bars, from the rows it takes. `scaled(:y)`
reads the `y` of each bar, the count of trees in it, so each bar takes the colour of its count.

````julia
data(trees) * mapping(:height; color = scaled(:y)) * visual(Hist; bins = 12)
````
![](images/README-18.png)

## The mean of each group as a line

`c = mean(:diameter)` runs `mean` once for each group of rows, here each species, on the whole
column `diameter` of the group. Its result, `c`, is a new table with one row for each species, and
it keeps the roles of its columns: `diameter` is still the x of the plot, and `species` its colour.

````julia
@plot data(trees) * mapping(:diameter; color = :species) begin
    visual(Density; alpha = 0.4)
    c = mean(:diameter)
    c * visual(VLines; linestyle = :dash)
end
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
````
![](images/README-22.png)

## The share of each answer within each country

`group = :answer` adds the answer to the groups, so `length(:answer)` counts each answer in each
country, and `=> :count` names the column. A result drops the role `group`, so `share(:count)`
runs on the counts of each country, and divides each by their sum.

````julia
share(n) = n ./ sum(n)

@plot data(survey) * mapping(:answer; color = :country, dodge = :country, group = :answer) begin
    c = length(:answer) => :count
    s = c * share(:count) => :share
    s * mapping(:share) * visual(BarPlot)
end
````
![](images/README-24.png)

## Bars with their count written on top

Here the colour already splits the answers. The result `c` keeps the answer as x, so each line
that draws it adds only y, and the text.

````julia
@plot data(survey) * mapping(:answer; color = :answer, col = :country) begin
    c = length(:answer) => :count
    c * mapping(:count) * visual(BarPlot)
    c * mapping(:count; text = :count) * visual(Makie.Text; align = (:center, :bottom))
end
````
![](images/README-26.png)

## The mean and spread of each month, as points and error bars

Numbers do not split rows into groups, so `group = :month` adds the month to the groups: `spread`
then runs once for each city and month, on the temperatures of its four years.

````julia
spread(t) = (; temperature = mean(t), sd = std(t))

@plot data(weather) * mapping(:month, :temperature; color = :city, group = :month) begin
    s = spread(:temperature)
    s * visual(Scatter)
    mapping(s.month, s.temperature, s.sd) * visual(Errorbars)
end
````
![](images/README-28.png)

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
````
![](images/README-30.png)

## A curve fitted to each group

`fit(curve, starts)` makes a function of x and y that fits `curve`, a function of x with its
parameters as keywords, by least squares, from the values `starts`. It returns the curve, as the
columns `x` and `y`, and each parameter, with its uncertainty. The legend reads the parameter `b`
of each species.

````julia
power(d; a, b) = a * d^b
fit_power = fit(power, (a = 1.0, b = 0.5))

fitted = @plot data(trees) * mapping(:diameter, :height; color = :species) begin
    visual(Scatter)
    f = fit_power(:diameter, :height)
    mapping(f.x, f.y) * visual(Lines)
    legend(color = "$(:species): b = $(round(value(f.b); digits = 2))")
end
````
![](images/README-32.png)

`results(plot)` gives the tables that the lines of a plot computed, by name:

````julia
results(fitted).f
````

````
Result with 300 rows
 species  x      y      a            b            
 ───────  ─────  ─────  ───────────  ─────────────
 oak      14.1   8.456  1.94 ± 0.28  0.557 ± 0.039
 oak      14.51  8.591  1.94 ± 0.28  0.557 ± 0.039
 oak      14.91  8.724  1.94 ± 0.28  0.557 ± 0.039
 oak      15.32  8.855  1.94 ± 0.28  0.557 ± 0.039
 oak      15.72  8.985  1.94 ± 0.28  0.557 ± 0.039
 oak      16.13  9.114  1.94 ± 0.28  0.557 ± 0.039
 ⋮ 294 more rows
````

## Points coloured by their group's fitted value

A line can read a value of a result together with the columns of the rows: each tree takes the
exponent `b` of its species.

````julia
@plot data(trees) * mapping(:diameter, :height; marker = :species) begin
    f = fit_power(:diameter, :height)
    mapping(color = f.b => value => "exponent b") * visual(Scatter; markersize = 10)
end
````
![](images/README-36.png)

## The mean of each bin

`group = bin(:diameter)` splits the trees of each species by `bin`, an ordinary function of each
row's diameter, here the middle of its bin of 10 cm. `mean(:height)` then gives the mean height of
each species in each bin, and the result's diameter is the middle of the bin. A result keeps the
order of the rows it came from, and `Lines` joins points in that order, so the trees are sorted by
diameter first.

````julia
bin(d) = 10 * floor(d / 10) + 5

@plot data(sort(trees; by = tree -> tree.diameter)) * mapping(:diameter, :height; color = :species) begin
    visual(Scatter; alpha = 0.4)
    m = mean(:height) * mapping(group = bin(:diameter))
    m * visual(ScatterLines)
end
````
![](images/README-38.png)

## A running total for each group

`cumsum` returns a vector, one value for each row of the group: here the rainfall of each city
since January. The result keeps the other columns of the rows, such as `month`.

````julia
@plot data(filter(row -> row.year == 2024, weather)) * mapping(:month, :rainfall; color = :city) begin
    r = cumsum(:rainfall)
    r * visual(ScatterLines)
end
````
![](images/README-40.png)

## The largest value of each group, labelled

`apply(f)` passes the rows of each group, as the kind of table given to `data`, and `argmax` picks
the hottest row. A row gives a table
of one row, which keeps the roles of its columns, so the labels only add `text`.

````julia
hottest(rows) = argmax(row -> row.temperature, rows)

oslo_rome = filter(row -> row.year == 2024 && row.city != "Lima", weather)

@plot data(oslo_rome) * mapping(:month, :temperature; color = :city) begin
    visual(Lines)
    p = apply(hottest)
    p * visual(Scatter)
    p * mapping(text = :city) * visual(Makie.Text; align = (:left, :bottom))
end
````
![](images/README-42.png)

## Edges darker than their fill

`pixels(:color)` reads the colour of each point as it is drawn, after the colour scale has turned
the species into a colour, and `darker` makes the edge from it.

````julia
darker(c) = RGBAf(0.6c.r, 0.6c.g, 0.6c.b, c.alpha)

data(trees) * mapping(:diameter, :height; color = :species, strokecolor = pixels(:color => darker)) *
    visual(Scatter; markersize = 12, strokewidth = 2)
````
![](images/README-44.png)

## A theme

Multiplying a plot by a Makie `Theme` sets its appearance.

````julia
data(trees) * mapping(:diameter, :height; color = :species) * visual(Scatter) *
    Theme(fontsize = 18, Axis = (; xgridvisible = false, ygridvisible = false))
````
![](images/README-46.png)


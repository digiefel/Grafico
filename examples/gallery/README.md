# Gallery of plots that a design must handle

Each case below is a plot that people make in practice, chosen from the classic plotnine and ggplot2
examples or because it is awkward for a grammar of graphics. Each one shows the code written the way
it should read in Grafico, and then what Grafico does with it today. A design of Grafico's algebra
passes when every case can be written in one plot, without leaving Grafico to compute something by
hand.

The proposed code uses four ideas still under discussion. `apply(f)` runs a function `f` once per
group of a line's rows and collects what it returns into a table. A result drawn alone, as in
`f * visual(Lines)`, uses its own mapping. `mapping(color = f.k)` gives each data row the value of
the result row of its group. `scaled(f)` computes a role from the other roles' values after their
scales, given as vectors, one call for each group. Everything else, such as `group`, `color = nothing` and `layout`, exists in
Grafico today.

The examples use made-up data with these columns: `trees` has `species`, `site`, `diameter`,
`height` and `healthy`; `weather` has `city`, `month`, `temperature` and `rainfall`; `cups` has
`cup`, `minute` and `temperature`; `readings` has `station`, `time` and `value`, in the order they
were measured; and `survey` has `country` and `answer`.

## 1. Points coloured by a category

```julia
data(trees) * mapping(:diameter, :height; color = :species) * visual(Scatter)
```

Works today.

## 2. A smooth per group and one over all groups

```julia
@plot data(trees) * mapping(:diameter, :height; color = :species) begin
    visual(Scatter)
    smooth()                                  # one per species
    mapping(color = nothing) * smooth()       # one over all trees
end
```

Works today. Setting a role to `nothing` in a line removes it from the line's groups.

## 3. A histogram as a density, per group

```julia
data(trees) * mapping(:height; color = :species) * histogram(normalization = :pdf)
```

Works today. In ggplot2 this needs `y = after_stat(density)`; here the normalization is an option
of the analysis.

## 4. Proportions within each group (ggplot2's `after_stat(prop)`)

The share of each answer within each country, as bars.

```julia
share(answer) = (; answer = unique(answer), share = [count(==(a), answer) / length(answer) for a in unique(answer)])

@plot data(survey) * mapping(:answer; color = :country, dodge = :country) begin
    s = apply(share)
    mapping(s.answer, s.share) * visual(BarPlot)
end
```

Today `frequency()` gives counts only, and there is no way to divide by the group's total inside the
plot.

## 5. Bars with their value written on top

```julia
@plot data(survey) * mapping(:answer; color = :country, dodge = :country) begin
    c = apply(answer -> (; answer = unique(answer), n = [count(==(a), answer) for a in unique(answer)]))
    mapping(c.answer, c.n) * visual(BarPlot)
    mapping(c.answer, c.n; text = c.n => string) * visual(Text; align = (:center, :bottom))
end
```

Today the bars work through `frequency()`, but the counts cannot be read by a second line, so the
labels need the counts computed outside the plot.

## 6. Box plots with the points on top

```julia
@plot data(trees) * mapping(:species, :height) begin
    visual(BoxPlot)
    visual(Scatter; alpha = 0.5)
end
```

Works today, without jitter. Jitter is a change of position after the scale, so it belongs with
case 14.

## 7. Facets

```julia
data(trees) * mapping(:diameter, :height; color = :species, layout = :site) * visual(Scatter)
```

Fails today: Grafico rejects `layout` as a mapping of `Scatter` ("contains mapped attribute
`layout` which is not part of the aesthetic mapping"). AlgebraOfGraphics supports it, so this is a
regression in Grafico's copy.

## 8. A power law fitted on log axes

```julia
@plot data(trees) * mapping(:diameter, :height; color = :species) begin
    visual(Scatter)
    f = fit((d; a, b) -> a * d^b, (a = 1.0, b = 0.5))
    f * visual(Lines)
    coord(x = (; scale = log10), y = (; scale = log10))
end
```

Works today: the fit runs in the space of the axes, so the lines are straight.

## 9. Points coloured by their group's fitted value

```julia
@plot data(trees) * mapping(:diameter, :height; color = :species) begin
    f = fit((d; a, b) -> a * d^b, (a = 1.0, b = 0.5))
    mapping(color = f.b) * visual(Scatter)
end
```

Fails today ("type NamedTuple has no field `diameter`"): a line that names a result reads all its
values from the result, so it cannot draw the data's rows with one value taken from the result.

## 10. Mean and standard deviation per category, as points and error bars

```julia
@plot data(trees) * mapping(:species, :height; color = :site, dodge = :site) begin
    ag = aggregate(mean, std)
    mapping(ag.species, ag.mean; color = ag.site, dodge = ag.site) * visual(Scatter)
    ag * visual(Errorbars)
end
```

Needs checking against today's Grafico: the README draws errorbars this way with numeric x, and
`dodge` on a result's points has not been tried.

## 11. A rose chart: bars in polar coordinates

```julia
data(weather) * mapping(:month, :rainfall; color = :city, stack = :city) * visual(BarPlot) *
    coord(polar)
```

Fails today: `coord(f)` moves points, so it cannot bend a bar, and Grafico has no access to
Makie's `PolarAxis`.

## 12. A statistic grouped differently from the colours

The mean height at each site over all species, drawn on the trees coloured by species.

```julia
@plot data(trees) * mapping(:diameter, :height; color = :species) begin
    visual(Scatter)
    m = mapping(color = nothing, group = :site) * apply((d, h) -> (; mean = mean(h)))
    mapping(m.mean; linestyle = m.site) * visual(HLines)
end
```

Today the regrouping works with `aggregate`, but `aggregate` also splits by x, so an overall mean
per site needs the means computed outside the plot.

## 13. A statistic of a statistic

Fit each species at each site, then average the exponent over the sites: the second line groups the
fits by species alone.

```julia
@plot data(trees) * mapping(:diameter, :height; color = :species, marker = :site) begin
    f = fit((d; a, b) -> a * d^b, (a = 1.0, b = 0.5))
    g = mapping(f.species, f.b; color = f.species) * apply((s, b) -> (; b = mean(b)))
    mapping(g.species, g.b) * visual(BarPlot)
end
```

Fails today with the same error as case 9: a result can be drawn, but no analysis can run on it.

## 14. Edges and fills derived after the scale

Edges darker than their fill, and unhealthy trees drawn hollow.

```julia
darker(c) = RGBAf(0.6c.r, 0.6c.g, 0.6c.b, c.alpha)

data(trees) * mapping(:diameter, :height; color = :species,
        strokecolor = scaled(r -> darker.(r.color)),
        color = scaled(r -> ifelse.(r.data.healthy, r.color, RGBAf(0, 0, 0, 0)))) *
    visual(Scatter; strokewidth = 1.5)
```

Today `strokecolor = :species` gives the edges the same colours as the fills, and there is no
way to compute one role from another's colour.

## 15. A statistic that depends on the order of the rows

A rolling mean of each station's readings, in the order they were measured.

```julia
rolling(t, v) = (; time = t[5:end], mean = [mean(v[i-4:i]) for i in 5:length(v)])

@plot data(readings) * mapping(:time, :value; color = :station) begin
    visual(Scatter; markersize = 4)
    r = apply(rolling)
    r * visual(Lines)
end
```

Today no analysis sees the rows in their order, so the rolling mean is computed outside the plot.

## 16. Data and residuals in two panels

The fit on top and each point's distance from its curve below, with the same x axis.

```julia
cooling(t; T0, k) = 20 + T0 * exp(-k * t)

@plot data(cups) * mapping(:minute, :temperature; color = :cup) begin
    visual(Scatter)
    f = fit(cooling, (T0 = 60.0, k = 0.1))
    f * visual(Lines)
    r = apply((t, T) -> (; minute = t, residual = T .- f.curve(t)))
    mapping(r.minute, r.residual) * visual(Scatter) * layout(row = 2)
end
```

Today a plot is one panel; the residuals need a second plot built from numbers computed outside.
How a line reaches its own group's fitted curve, written above as `f.curve`, is still open.

## 17. The largest value of each group labelled with its name

```julia
@plot data(weather) * mapping(:month, :temperature; color = :city) begin
    visual(Lines)
    p = apply((m, t) -> (; month = m[argmax(t)], temperature = maximum(t)))
    mapping(p.month, p.temperature; text = p.city) * visual(Text; align = (:left, :bottom))
end
```

Today this needs the maxima computed outside the plot.

## 18. Highlighting the three largest points of each group

```julia
data(trees) * mapping(:diameter, :height; color = :species,
        markersize = scaled(r -> [rank > length(r.y) - 3 ? 14 : 6 for rank in invperm(sortperm(r.y))])) *
    visual(Scatter)
```

This needs a role computed from the whole group's values after the scale, not row by row. Today
it is not possible.

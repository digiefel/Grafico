# Gallery

Plots that people make every day, and some awkward ones, each written as one Grafico plot.

The examples use five tables. `trees` has the columns `species`, `site`, `diameter`, `height` and
`healthy`. `weather` has `city`, `month`, `temperature` and `rainfall`. `cups` has `cup`, `minute`
and `temperature`. `readings` has `station`, `time` and `value`, in the order they were measured.
`survey` has `country` and `answer`.

## 1. Points coloured by a category

```julia
data(trees) * mapping(:diameter, :height; color = :species) * visual(Scatter)
```

## 2. A smooth per group and one over all groups

```julia
@plot data(trees) * mapping(:diameter, :height; color = :species) begin
    visual(Scatter)
    smooth()                                  # one per species
    mapping(color = nothing) * smooth()       # one over all trees
end
```

## 3. A histogram as a density, per group

```julia
data(trees) * mapping(:height; color = :species) * histogram(normalization = :pdf)
```

## 4. Proportions within each group (ggplot2's `after_stat(prop)`)

The share of each answer within each country, as bars.

```julia
share(answer) = (; answer = unique(answer), share = [count(==(a), answer) / length(answer) for a in unique(answer)])

@plot data(survey) * mapping(:answer; color = :country, dodge = :country) begin
    s = apply(share)
    mapping(s.answer, s.share) * visual(BarPlot)
end
```

## 5. Bars with their value written on top

```julia
@plot data(survey) * mapping(:answer; color = :country, dodge = :country) begin
    c = apply(answer -> (; answer = unique(answer), n = [count(==(a), answer) for a in unique(answer)]))
    mapping(c.answer, c.n) * visual(BarPlot)
    mapping(c.answer, c.n; text = c.n => string) * visual(Text; align = (:center, :bottom))
end
```

## 6. Box plots with the points on top

```julia
@plot data(trees) * mapping(:species, :height) begin
    visual(BoxPlot)
    visual(Scatter; alpha = 0.5)
end
```

## 7. Facets

```julia
data(trees) * mapping(:diameter, :height; color = :species, layout = :site) * visual(Scatter)
```

## 8. A power law fitted on log axes

```julia
@plot data(trees) * mapping(:diameter, :height; color = :species) begin
    visual(Scatter)
    f = fit((d; a, b) -> a * d^b, (a = 1.0, b = 0.5))
    f * visual(Lines)
    coord(x = (; scale = log10), y = (; scale = log10))
end
```

## 9. Points coloured by their group's fitted value

```julia
@plot data(trees) * mapping(:diameter, :height; color = :species) begin
    f = fit((d; a, b) -> a * d^b, (a = 1.0, b = 0.5))
    mapping(color = f.b) * visual(Scatter)
end
```

## 10. Mean and standard deviation per category, as points and error bars

```julia
@plot data(trees) * mapping(:species, :height; color = :site, dodge = :site) begin
    ag = aggregate(mean, std)
    mapping(ag.species, ag.mean; color = ag.site, dodge = ag.site) * visual(Scatter)
    ag * visual(Errorbars)
end
```

## 11. A rose chart: bars in polar coordinates

```julia
data(weather) * mapping(:month, :rainfall; color = :city, stack = :city) * visual(BarPlot) *
    coord(polar)
```

## 12. A statistic grouped differently from the colours

The mean height at each site over all species, drawn on the trees coloured by species.

```julia
@plot data(trees) * mapping(:diameter, :height; color = :species) begin
    visual(Scatter)
    m = mapping(color = nothing, group = :site) * apply((d, h) -> (; mean = mean(h)))
    mapping(m.mean; linestyle = m.site) * visual(HLines)
end
```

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

## 14. Edges and fills derived after the scale

Edges darker than their fill, and unhealthy trees drawn hollow.

```julia
darker(c) = RGBAf(0.6c.r, 0.6c.g, 0.6c.b, c.alpha)

data(trees) * mapping(:diameter, :height; color = :species,
        strokecolor = scaled(r -> darker.(r.color)),
        color = scaled(r -> ifelse.(r.data.healthy, r.color, RGBAf(0, 0, 0, 0)))) *
    visual(Scatter; strokewidth = 1.5)
```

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

## 17. The largest value of each group labelled with its name

```julia
@plot data(weather) * mapping(:month, :temperature; color = :city) begin
    visual(Lines)
    p = apply((m, t) -> (; month = m[argmax(t)], temperature = maximum(t)))
    mapping(p.month, p.temperature; text = p.city) * visual(Text; align = (:left, :bottom))
end
```

## 18. Highlighting the three largest points of each group

```julia
data(trees) * mapping(:diameter, :height; color = :species,
        markersize = scaled(r -> [rank > length(r.y) - 3 ? 14 : 6 for rank in invperm(sortperm(r.y))])) *
    visual(Scatter)
```

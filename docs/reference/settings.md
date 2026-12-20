# Axes, Scales, Layout, Theme & Annotations

Plot-wide modifiers can be placed inside a [`@plot`](@ref) block or multiplied onto any plot or
[`ComposedFigure`](@ref) in any order:

```julia
plt *
    Scales(color = [:seagreen, :darkorange, :purple]) *
    Axes(y = (; limits = (-10, 30))) *
    Theme(Axis = (; xgridvisible = false), Legend = (; position = :bottom))
```

## Axes & Coordinate Systems

```@docs
Axes
```

## Visual Channel Scales

```@docs
Scales
```

## Layout, Faceting & Multi-Panel Composition

```@docs
Layout
ComposedFigure
wrapped
clipped
FacetSize
from_continuous
hideinnerdecorations!
deleteemptyaxes!
```

## Theming & Guides (`Theme`)

Grafico uses Makie's standard `Theme(...)` directly for colors, fonts, grid lines, spines, and
block defaults (`Axis`, `Axis3`, `PolarAxis`, `Legend`, `Colorbar`). Multiplying multiple `Theme`s
merges them recursively.

In addition to all standard Makie `Legend` and `Colorbar` attributes, Grafico recognizes the
following guide-placement keys inside `Theme`:

| Block | Key | Values / Meaning |
| --- | --- | --- |
| `Legend` | `show` | `true` (default) or `false` to hide the legend. |
| `Legend` | `position` | `:right` (default), `:left`, `:top`, `:bottom`, or `:inside`. |
| `Legend` | `merge` | `false`, `true` (merge legends across panels or roles), or a vector of role symbols. |
| `Legend` | `orientation` | `:vertical` or `:horizontal` (defaults to match `position`). |
| `Legend` | `halign`, `valign` | Fractions in `[0, 1]` used when `position = :inside` (default `0.95`). |
| `Legend` | `backgroundcolor` | Panel fill when `position = :inside` (default `(:white, 0.92)`). |
| `Legend` | `titlevisible` | `true` (default) or `false` to hide legend section titles. |
| `Colorbar` | `show` | `true` (default) or `false` to hide the colorbar. |
| `Colorbar` | `position` | `:right` (default), `:left`, `:top`, or `:bottom`. |
| `Colorbar` | `vertical` | `true` or `false` (defaults to match `position`). |

## Annotations, Insets & Hover Inspection

```@docs
annotate
inset
Inspector
```

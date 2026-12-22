"""
The editor of a figure: what a plot editor shows, what each of its edits does, and undo. A panel made
of Makie blocks and the editor in WgpuMakie's window use the same [`FigureEditor`](@ref):

```text
┌────────────────┐  editor(Dict("cmd" => "set_visual", "layer_id" => 1,   ┌──────────────────┐
│ a panel or a   │              "key" => "color", "expr" => ":red"))       │ FigureEditor     │
│ window         ├───────────────────────────────────────────────────────▶│ edits the figure │
│                │◀───────────────────────────────────────────────────────┤ and saves undo   │
└────────────────┘  editor.state[]: the layers, the code, the last error  └──────────────────┘
```

For a figure that `figure(plot)` made, an edit makes a new plot and draws it, so the code of the plot
always matches the figure. For any other Makie figure, an edit sets attributes of its axes and plots.
"""
module FigureEditing

using ..Grafico: Grafico
using Colors: Colors
using GeometryBasics: Rect2d, widths
using GridLayoutBase: GridLayoutBase
using Makie: Makie, AbstractPlot, Figure, Observable, on

include("history.jl")
include("annotations.jl")
include("layout.jl")
include("editor.jl")
include("state.jl")
include("edits.jl")

end

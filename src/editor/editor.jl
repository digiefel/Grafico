"""
    FigureEditor

The editor of one figure, which [`editor`](@ref) returns. `state` is an Observable with what the
editor shows, updated after each edit and after each change of the plot from code. `selection` holds
the plot and the element that the user clicked, as `(plot, index)`, and `brush_selection` what the
user selected with a rectangle, as `(; axis, rect, plots)`.

Call the editor with a command to edit the figure:

```julia
fig = figure(plot)
edit = editor(fig)
edit(Dict("cmd" => "set_visual", "layer_id" => 1, "key" => "markersize", "expr" => "12"))
undo!(fig)
```

An edit that fails leaves the figure as it was, and `edit.error` says why.
"""
mutable struct FigureEditor
    const figure::Figure
    const history::EditHistory
    const annotations::Vector{AnnotationLine}
    # What `restore_layout` exchanges with the present layout, by the undo id of each change of the
    # layout: an `Arrangement`, or the plot of a figure made by `figure(plot)`.
    const saved_layouts::Dict{UInt64, Any}
    const state::Observable{Any}
    const selection::Observable{Any}
    const brush_selection::Observable{Any}
    # Whether the code starts with `using` and ends with the drawing of the figure.
    include_imports::Bool
    include_figure::Bool
    error::Union{Nothing, String}
    # Whether an edit is running, which then changes the plot itself.
    is_editing::Bool
    # Follows changes of the plot from code, for as long as the editor exists.
    follows_plot::Any
end

function FigureEditor(figure::Figure)
    editor = FigureEditor(figure, EditHistory(), AnnotationLine[], Dict{UInt64, Any}(), Observable{Any}(nothing),
        Observable{Any}(nothing), Observable{Any}(nothing), false, false, nothing, false, nothing)
    source = Grafico.graphic(figure)
    source === nothing && return editor
    weak = WeakRef(editor)
    editor.follows_plot = on(source; weak = true) do _
        editor = weak.value
        (editor === nothing || editor.is_editing) && return
        ## Undo would bring back a plot without this change.
        empty!(editor.history)
        update_state!(editor)
    end
    return editor
end

Base.show(io::IO, editor::FigureEditor) = print(io, "FigureEditor(", length(editor.history.done), " edits to undo)")

"""
    editor(fig::Makie.Figure) -> FigureEditor

The editor of `fig`, a new one the first time. `figure(plot)` makes one for each figure that it draws.
Call this once for any other Makie figure to edit it in the window of WgpuMakie, which finds the editor
in `fig.attributes[:figure_editor]`.
"""
function editor(figure::Figure)
    haskey(figure.attributes, :figure_editor) || (figure.attributes[:figure_editor] = FigureEditor(figure))
    return figure.attributes[:figure_editor][]::FigureEditor
end
editor(figure::Makie.FigureAxisPlot) = editor(figure.figure)

# The figure as the edits see it: the parts that a command gives by their id, which is their
# `objectid`, and `nothing` for one that the figure no longer has.
function find_block(editor::FigureEditor, id)
    i = findfirst(block -> objectid(block) == id, editor.figure.content)
    return i === nothing ? nothing : editor.figure.content[i]
end
find_axis(editor::FigureEditor, id) = (block = find_block(editor, id); block isa Makie.AbstractAxis ? block : nothing)
find_plot(editor::FigureEditor, id) = find_plot(editor.figure.scene, id)
function find_plot(parent::Union{Makie.Scene, AbstractPlot}, id)
    for plot in parent.plots
        objectid(plot) == id && return plot
        found = find_plot(plot, id)
        found === nothing || return found
    end
    parent isa AbstractPlot && return nothing
    for scene in parent.children
        found = find_plot(scene, id)
        found === nothing || return found
    end
    return nothing
end

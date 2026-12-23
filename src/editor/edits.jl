# The edits. A command is a `Dict`, such as `{"cmd": "set_visual", "layer_id": 2, "key": "color",
# "expr": ":red"}`, because the editor in WgpuMakie's window sends it as a message.

"""
    editor(command::AbstractDict)

Run a command. An edit changes the figure, and then `editor.state`. Other commands only answer:

- `request_code` returns the code, and sets whether it has `using` and the drawing of the figure
- `read_state` returns the state
- `select` and `select_brush` set the selection. `select` returns the layer that drew the plot
- `preview_layout` returns the boxes of the blocks after each of the given changes of the layout
- `layout_handles` returns what the user can move in the figure
- `edited_setting` returns what the given command changes, equal for two edits of the same setting
"""
(editor::FigureEditor)(command::AbstractDict) = editor(Dict{String, Any}(string(k) => v for (k, v) in pairs(command)))
function (editor::FigureEditor)(command::Dict{String, Any})
    kind = string(command["cmd"])
    if kind == "read_state"
        return read_state(editor)
    elseif kind == "layout_handles"
        return _layout_handles(editor)
    elseif kind == "preview_layout"
        return [_preview_boxes(editor, change) for change in command["changes"]]
    elseif kind == "edited_setting"
        return edited_setting(command["command"])
    elseif kind == "request_code"
        editor.include_imports = Bool(get(command, "include_imports", false))
        editor.include_figure = Bool(get(command, "include_figure", false))
        editor.state[] = read_state(editor)
        return editor.state[]["code"]
    elseif kind == "select"
        plot = command["plot_id"] === nothing ? nothing : find_plot(editor, command["plot_id"])
        editor.selection[] = plot === nothing ? nothing : (plot, command["index"])
        return plot === nothing ? nothing : layer_of(editor, plot)
    elseif kind == "select_brush"
        select_brush!(editor, command)
        return nothing
    end
    edit!(editor, kind, command)
    return nothing
end

# Select what lies in the rectangle `rect` of an axis, as `(x0, y0, x1, y1)`, or nothing.
function select_brush!(editor::FigureEditor, command)
    rect = command["rect"]
    if rect === nothing
        editor.brush_selection[] = nothing
        return
    end
    x0, y0, x1, y1 = Float64.(rect)
    found = [find_plot(editor, id) => Int.(indices) for (id, indices) in command["plots"]]
    editor.brush_selection[] = (;
        axis = find_axis(editor, command["axis_id"]),
        rect = Rect2d(x0, y0, x1 - x0, y1 - y0),
        plots = filter(pair -> first(pair) !== nothing, found),
    )
    return
end

# The parts of a command that name the setting that it changes. A command that is not here, such as
# `add_layer`, changes no single setting.
const SETTING_OF_COMMAND = Dict(
    "set_visual" => ("layer_id", "key"),
    "set_plot_attr" => ("plot_id", "key"),
    "set_axis_attr" => ("axis_id", "key"),
    "set_theme" => ("key",),
    "set_legend" => ("key",),
    "set_coord" => ("key",),
    "set_scale" => ("role", "key"),
    "set_mark" => ("id",),
    "move_mark" => ("id", "handle"),
    "set_inspector" => (),
)

function edited_setting(command::AbstractDict)
    parts = get(SETTING_OF_COMMAND, command["cmd"], nothing)
    return parts === nothing ? nothing : (command["cmd"], (get(command, part, nothing) for part in parts)...)
end

# Run the edit, and save what undoes it. A plot that fails to draw gives way to the one before.
function edit!(editor::FigureEditor, kind::String, command::Dict{String, Any})
    editor.is_editing = true
    editor.error = nothing
    try
        source = Grafico.graphic(editor.figure)
        if kind in ("undo", "redo")
            (; done, undone) = editor.history
            from, to = kind == "undo" ? (done, undone) : (undone, done)
            isempty(from) || exchange_last!(from, to)
        elseif source === nothing || kind in ("set_axis_attr", "set_plot_attr")
            exchange! = plain_exchange(editor, kind, command)
            exchange! === nothing && return
            edit_plain!(editor, kind, command)
            save_edit!(editor.history, edited_setting(command), exchange!)
        else
            before = source[]
            after = _edited_graphic(editor, before, kind, command)
            try
                source[] = after
            catch
                source[] = before
                rethrow()
            end
            save_edit!(editor.history, edited_setting(command), exchange(() -> source[], plot -> source[] = plot, before))
        end
    catch err
        editor.error = sprint(showerror, err)
    finally
        editor.is_editing = false
        update_state!(editor)
    end
    return
end

"""
    undo!(fig) -> Bool
    redo!(fig) -> Bool

Undo the last edit that the plot editor made in a figure, or redo the last one that was undone. Returns
`false` if there is none. When code changes the plot of the figure, the edits before that change can no
longer be undone.
"""
undo!(figure) = _run_history!(editor(figure), "undo")
@doc (@doc undo!) redo!(figure) = _run_history!(editor(figure), "redo")

function _run_history!(editor::FigureEditor, kind)
    isempty(kind == "undo" ? editor.history.done : editor.history.undone) && return false
    editor(Dict{String, Any}("cmd" => kind))
    editor.error === nothing || error(editor.error)
    return true
end

# ── Edits of a figure that `figure(plot)` did not draw ──

# The value of the code that the user typed for an attribute of Makie, with the names of Makie, also
# those that it does not export, and those of Colors.
function evaluate_attribute(code::AbstractString)
    parsed = Meta.parse(code)
    if parsed isa Symbol
        parsed === :nothing && return nothing
        for m in (Makie, Colors, Base)
            isdefined(m, parsed) && return getglobal(m, parsed)
        end
    end
    return Base.invokelatest(Core.eval, Makie, parsed)
end

function edit_plain!(editor::FigureEditor, kind::String, cmd::Dict{String, Any})
    value() = evaluate_attribute(string(cmd["expr"]))
    if kind == "set_axis_attr"
        _set_axis_attr!(find_axis(editor, cmd["axis_id"]), Symbol(cmd["key"]), value())
    elseif kind == "set_plot_attr"
        setproperty!(find_plot(editor, cmd["plot_id"]), Symbol(cmd["key"]), value())
    elseif kind == "set_layout_attr"
        grid, key = _active_gridlayout(editor.figure), Symbol(cmd["key"])
        key === :colgaps && Makie.colgap!(grid, Float32(value()))
        key === :rowgaps && Makie.rowgap!(grid, Float32(value()))
    elseif kind == "change_layout"
        # TODO: a figure that combines several plots made by `@plot` has no code for its layout, so its
        # next update can undo this change.
        editor.saved_layouts[UInt64(cmd["undo_id"])] = arrangement(editor.figure.layout)
        root = arrangement(editor.figure.layout)
        change_layout!(root, editor, cmd["change"])
        apply_layout!(root)
    elseif kind == "restore_layout"
        ## Undo and redo in WgpuMakie's window: exchange the layout of the figure and the saved one.
        before = arrangement(editor.figure.layout)
        _restore_layout!(editor, editor.saved_layouts[UInt64(cmd["undo_id"])])
        editor.saved_layouts[UInt64(cmd["undo_id"])] = before
    else
        _edit_annotations!(editor, kind, cmd)
    end
    return
end

# Set an attribute of an axis. If Makie can't draw the axis with a new scale, such as `log10` with
# negative limits, the axis gets its old scale and limits back.
function _set_axis_attr!(axis, key::Symbol, value)
    (axis isa Makie.Axis && key in (:xscale, :yscale)) || return setproperty!(axis, key, value)
    scales = axis.xscale[], axis.yscale[]
    transformation = axis.scene.transformation.transform_func[]
    final, target = axis.finallimits[], axis.targetlimits[]
    try
        setproperty!(axis, key, value)
    catch
        ## `val` sets the value without the updates that would fail again.
        axis.xscale.val, axis.yscale.val = scales
        axis.scene.transformation.transform_func[] = transformation
        axis.targetlimits.val = target
        axis.finallimits[] = final
        rethrow()
    end
    return
end

# What undoes the command `cmd` in a figure that `figure(plot)` did not draw, or `nothing` for a command
# that changes nothing. The command runs after this.
function plain_exchange(editor::FigureEditor, kind::String, cmd::Dict{String, Any})
    if kind == "set_axis_attr"
        axis = find_axis(editor, cmd["axis_id"])
        axis === nothing && return nothing
        key = Symbol(cmd["key"])
        return exchange(() -> getproperty(axis, key)[], value -> _set_axis_attr!(axis, key, value), getproperty(axis, key)[])
    elseif kind == "set_plot_attr"
        plot = find_plot(editor, cmd["plot_id"])
        plot === nothing && return nothing
        key = Symbol(cmd["key"])
        return exchange(() -> written_value(plot, key), value -> setproperty!(plot, key, value), written_value(plot, key))
    elseif kind in ("change_layout", "restore_layout", "set_layout_attr")
        root() = arrangement(editor.figure.layout)
        return exchange(root, saved -> _restore_layout!(editor, saved), root())
    end
    lines() = [(line, line.code, line.plot !== nothing) for line in editor.annotations]
    return exchange(lines, saved -> _restore_annotations!(editor, saved), lines())
end

# Give the figure the layout `saved`, which holds the same blocks.
function _restore_layout!(editor::FigureEditor, saved)
    blocks(a) = Set(objectid(c.content) for g in _grids(a) for c in g.cells if !(c.content isa Arrangement))
    blocks(saved) == blocks(arrangement(editor.figure.layout)) ||
        error("The figure has gained or lost blocks since this change of its layout.")
    apply_layout!(saved)
    return nothing
end

# ── Edits of a figure that `figure(plot)` drew ──

# The plot after a change of its layout, read from the arrangement that its preview shows.
function _change_grafico_layout(editor::FigureEditor, plot, change)
    root = arrangement(editor.figure.layout)
    change_layout!(root, editor, change)
    if change["kind"] == "resize_split"
        dim = Bool(change["is_vertical"]) ? COLS : ROWS
        sizes = _find_grid(root, _active_gridlayout(editor.figure)).sizes[dim]
        return Grafico.set_layout(plot, dim == COLS ? :colsizes : :rowsizes, sizes)
    end
    blk = find_block(editor, change["block_id"])
    _, cell = _find(root, blk)
    s = cell.settings
    if blk isa Makie.AbstractAxis
        ## The figure has an axis for each visible inset, in the order of the plot.
        shown = [b for b in editor.figure.content if b isa Makie.AbstractAxis && !isnothing(_find(root, b)[2].parent)]
        index = findall(ins -> ins.visible, plot.insets)[findfirst(==(blk), shown)]
        side(size, align) = (start = align * (1 - size); (start, start + size))
        bbox = round.((side(s[:width].x, s[:halign])..., side(s[:height].x, s[:valign])...); digits = 4)
        return Grafico.set_inset(plot, index, :bbox, bbox)
    elseif blk isa Makie.Colorbar
        return Grafico.set_theme(plot, :Colorbar, :position, _grafico_side(root, blk))
    end
    position = _grafico_side(root, blk)
    plot = Grafico.set_theme(plot, :Legend, :position, position)
    position === :inside || return plot
    return Grafico.set_theme(Grafico.set_theme(plot, :Legend, :halign, s[:halign]), :Legend, :valign, s[:valign])
end

# The plot with the setting `key` of its legend. A role such as `:color` sets the text of its entries.
_set_legend(plot, key::Symbol, value) =
    key in (:color, :marker, :linestyle, :markersize, :linewidth) ? Grafico.set_scale(plot, key, :labels, value) :
        Grafico.set_theme(plot, :Legend, key, value)

# The plot after the editor command `cmd`, such as `{"cmd": "set_visual", "layer_id": 2, "key":
# "color", "expr": ":red"}`. A `layer_id` or an `id` is the place of a line among the lines of the
# plot, a `layer_id` after them is a named line, such as `f = fit(...)`, and a `layer_id` of `nothing`
# or 0 is the header.
function _edited_graphic(editor::FigureEditor, plot, kind::String, cmd::Dict{String, Any})
    value(key) = Grafico.evaluate_code(string(cmd[key]))
    function line()
        (cmd["layer_id"] === nothing || cmd["layer_id"] == 0) && return nothing
        id = Int(cmd["layer_id"])
        return id > length(plot.lines) ? first(plot.steps[id - length(plot.lines)]) : id
    end
    key() = Symbol(cmd["key"])
    floats(v) = v === nothing ? nothing : Tuple(round(Float64(x); sigdigits = 5) for x in v)
    if kind == "set_visual"
        return Grafico.set_visual(plot, line(), key(), value("expr"))
    elseif kind == "remove_visual"
        return Grafico.set_visual(plot, line(), key(), nothing)
    elseif kind == "set_layer_visible"
        return Grafico.set_visible(plot, line(), Bool(cmd["visible"]))
    elseif kind == "set_layer_plottype"
        return Grafico.set_plottype(plot, line(), value("plottype_expr"))
    elseif kind == "add_layer"
        return Grafico.add_line(plot, Grafico.visual(value("plottype_expr")))
    elseif kind == "remove_layer"
        return Grafico.remove_line(plot, line())
    elseif kind == "move_layer"
        return Grafico.move_line(plot, line(), Int(cmd["delta"]))
    elseif kind in ("set_mapping", "remove_mapping")
        ## A mapping such as `:V => log10 => "V (log)"`: the value, its function and its label.
        parts = kind == "remove_mapping" ? String[] : String[string(cmd["value_expr"])]
        isempty(parts) || get(cmd, "transform_expr", nothing) === nothing || push!(parts, string(cmd["transform_expr"]))
        isempty(parts) || get(cmd, "label", nothing) === nothing || push!(parts, repr(string(cmd["label"])))
        mapped = isempty(parts) ? nothing : _eval_mapped(join(parts, " => "))
        return Grafico.set_mapping(plot, line(), Symbol(cmd["role"]), mapped)
    elseif kind == "set_analysis"
        return Grafico.set_analysis(plot, line(), cmd["analysis_expr"] === nothing ? nothing : _eval_line(string(cmd["analysis_expr"])))
    elseif kind == "set_scale"
        return _set_scale(plot, Symbol(cmd["role"]), key(), value("expr"))
    elseif kind == "remove_scale"
        role = Symbol(cmd["role"])
        cmd["key"] === nothing || return _set_scale(plot, role, key(), nothing)
        role in (:x, :y, :z) && return Grafico.set_axes(plot, role, nothing)
        keys = [k for (r, settings) in plot.scales if r === role for k in Base.keys(settings)]
        return foldl((p, k) -> Grafico.set_scale(p, role, k, nothing), keys; init = plot)
    elseif kind == "set_coord"
        return Grafico.set_axes(plot, key(), value("expr"))
    elseif kind == "set_legend"
        return _set_legend(plot, key(), value("expr"))
    elseif kind == "remove_legend"
        return _set_legend(plot, key(), nothing)
    elseif kind == "set_theme"
        base = cmd["base"] === nothing ? nothing : Symbol(cmd["base"])
        cmd["key"] === nothing && return Grafico.set_theme(plot; base)
        return Grafico.set_theme(plot; base, key = key(), value = cmd["expr"] === nothing ? nothing : value("expr"))
    elseif kind == "set_inspector"
        return Grafico.set_inspector(plot, Grafico.Inspector(Symbol.(cmd["fields"])...; show = Bool(cmd["show"]),
            title = cmd["title"], show_coords = Bool(cmd["show_coords"]), digits = Int(cmd["digits"])))
    elseif kind == "add_mark"
        return Grafico.add_line(plot, value("code"))
    elseif kind == "set_mark"
        return Grafico.set_line(plot, Int(cmd["id"]), value("code"))
    elseif kind == "move_mark"
        coord(v) = v === nothing ? nothing : Float64(v)
        relative = get(cmd, "relative", nothing)
        unit = relative === nothing ? nothing : relative ? :relative : :data
        id = Int(cmd["id"])
        moved = Grafico.move_mark(plot.lines[id].layers.layer, Symbol(cmd["handle"]), coord(cmd["x"]), coord(cmd["y"]); unit)
        return Grafico.set_line(plot, id, moved)
    elseif kind == "add_inset"
        settings = (; bbox = floats(cmd["bbox"]), xlimits = floats(get(cmd, "xlimits", nothing)), ylimits = floats(get(cmd, "ylimits", nothing)))
        return Grafico.add_inset(plot, Grafico.inset(; (k => v for (k, v) in pairs(settings) if v !== nothing)...))
    elseif kind == "set_inset_attr"
        return Grafico.set_inset(plot, Int(cmd["id"]), key(), value("expr"))
    elseif kind == "remove_inset"
        return Grafico.remove_inset(plot, Int(cmd["id"]))
    elseif kind == "set_layout_attr"
        return Grafico.set_layout(plot, key(), value("expr"))
    elseif kind == "set_colorbar_attr"
        return Grafico.set_theme(plot, :Colorbar, key(), value("expr"))
    elseif kind == "change_layout"
        editor.saved_layouts[UInt64(cmd["undo_id"])] = plot
        return _change_grafico_layout(editor, plot, cmd["change"])
    elseif kind == "restore_layout"
        saved = editor.saved_layouts[UInt64(cmd["undo_id"])]
        editor.saved_layouts[UInt64(cmd["undo_id"])] = plot
        return saved
    end
    return plot
end

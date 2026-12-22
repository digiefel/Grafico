# The editor of a figure: each test edits a figure as a plot editor does, with commands, and looks at
# the figure and at the state that the plot editor shows.

run_edit(fig, cmd; settings...) =
    (editor = Grafico.editor(fig); editor(Dict("cmd" => cmd, (string(k) => v for (k, v) in settings)...)); editor.error)
shown_state(fig) = Grafico.editor(fig)(Dict("cmd" => "read_state"))
id(x) = UInt64(objectid(x))

@testset "An edit changes the plot and its code, and one that fails leaves both" begin
    rows = [(x = Float64(i), y = Float64(i)^1.5, grp = iseven(i) ? "even" : "odd") for i in 1:8]
    fig = figure(@plot data(rows) * mapping(:x, :y; color = binned(:grp)) begin
        visual(Scatter; markersize = 8, color = :steelblue)
    end)
    source = Grafico.graphic(fig)
    state = shown_state(fig)
    @test state["has_grafico"]
    @test state["available_columns"] == ["grp", "x", "y"]
    @test startswith(state["code"], "@plot data(")

    # The code holds the value of the expression that the user typed.
    @test run_edit(fig, "set_visual"; layer_id = 1, key = "markersize", expr = "6 * 4") === nothing
    @test occursin("markersize = 24", shown_state(fig)["code"])
    run_edit(fig, "add_layer"; plottype_expr = "Lines")
    run_edit(fig, "move_layer"; layer_id = 2, delta = -1)
    @test occursin(r"visual\(Lines\)\n.*visual\(Scatter", repr(source[]))
    run_edit(fig, "set_coord"; key = "xscale", expr = "log10")
    @test only(axes_of(fig)).xscale[] === log10

    before = source[]
    @test run_edit(fig, "set_visual"; layer_id = 2, key = "markersize", expr = "1 + * )") isa String
    @test source[] === before
    @test shown_state(fig)["error"] isa String
    @test run_edit(fig, "set_visual"; layer_id = 2, key = "markersize", expr = "12") === nothing
    @test shown_state(fig)["error"] === nothing

    code = Grafico.editor(fig)(Dict("cmd" => "request_code", "include_imports" => true, "include_figure" => true))
    @test startswith(code, "using Makie, Grafico")
    @test occursin("fig = figure(plot)", code)
end

@testset "The state follows the edits and the code" begin
    fig = figure(@plot data((; x = 1:3, y = 1:3)) * mapping(:x, :y) * visual(Scatter; markersize = 9))
    states = Any[]
    Makie.on(state -> push!(states, state), Grafico.editor(fig).state)
    run_edit(fig, "set_visual"; layer_id = 1, key = "markersize", expr = "20")
    @test occursin("markersize = 20", only(states)["code"])
    source = Grafico.graphic(fig)
    source[] = Grafico.set_visual(source[], 1, :markersize, 30)
    @test occursin("markersize = 30", last(states)["code"])
end

@testset "Undo and redo edits of a figure of Makie alone" begin
    fig = Figure(size = (300, 200))
    ax = Axis(fig[1, 1]; title = "Wind")
    dots = scatter!(ax, 1:3; color = :red)
    @test !Grafico.undo!(fig)
    run_edit(fig, "set_axis_attr"; axis_id = id(ax), key = "title", expr = "\"Rain\"")
    # A drag sends many edits of one setting, and they are undone together.
    for color in (":blue", ":green")
        run_edit(fig, "set_plot_attr"; plot_id = id(dots), key = "color", expr = color)
    end
    run_edit(fig, "add_mark"; axis_id = id(ax), code = "hlines!(ax, 2)")
    run_edit(fig, "set_layout_attr"; key = "colgaps", expr = "3")
    # An edit that fails is not in the history.
    run_edit(fig, "set_plot_attr"; plot_id = id(dots), key = "color", expr = "no_such_name")
    shown() = (ax.title[], dots.color[] == Makie.to_color(:red), length(ax.scene.plots))
    @test shown() == ("Rain", false, 2)
    foreach(_ -> @test(Grafico.undo!(fig)), 1:2)
    @test shown() == ("Rain", false, 1)
    @test Grafico.undo!(fig)
    @test shown() == ("Rain", true, 1)
    @test Grafico.undo!(fig)
    @test shown() == ("Wind", true, 1)
    @test !Grafico.undo!(fig)
    foreach(_ -> Grafico.redo!(fig), 1:4)
    @test shown() == ("Rain", false, 2)
    Grafico.undo!(fig)
    # After a new edit, there is nothing to redo.
    run_edit(fig, "set_axis_attr"; axis_id = id(ax), key = "title", expr = "\"Sun\"")
    @test !Grafico.redo!(fig)
end

@testset "An axis keeps its scale and limits when it can't take a new scale" begin
    fig = Figure()
    ax = Axis(fig[1, 1])
    lines!(ax, -1:1, -1:1)
    run_edit(fig, "set_axis_attr"; axis_id = id(ax), key = "limits", expr = "((-1, 1), nothing)")
    @test run_edit(fig, "set_axis_attr"; axis_id = id(ax), key = "xscale", expr = "log10") isa String
    @test ax.xscale[] === identity
    @test minimum(ax.finallimits[])[1] ≈ -1
end

@testset "Undo and redo edits of a plot" begin
    fig = figure(@plot data((; x = 1:3, y = 1:3)) * mapping(:x, :y) * visual(Scatter; markersize = 9))
    source = Grafico.graphic(fig)
    first_plot = source[]
    run_edit(fig, "set_visual"; layer_id = 1, key = "markersize", expr = "20")
    run_edit(fig, "add_layer"; plottype_expr = "Lines")
    second_plot = source[]
    Grafico.undo!(fig); Grafico.undo!(fig)
    @test source[] === first_plot
    Grafico.redo!(fig); Grafico.redo!(fig)
    @test source[] === second_plot
    # The code changes the plot, which undo would take back without a trace.
    source[] = first_plot
    @test !Grafico.undo!(fig)
end

@testset "A mark of a plot moves, hides and goes" begin
    fig = figure(@plot data((; x = 1:5, y = 1:5)) * mapping(:x, :y) * visual(Scatter))
    source = Grafico.graphic(fig)
    run_edit(fig, "add_mark"; code = "T(2, 5) * visual(RectMark; w = 2, h = 6)")
    mark = only(shown_state(fig)["marks"])
    @test only(mark["handles"])["x"] == [2, false]
    run_edit(fig, "move_mark"; id = mark["id"], handle = "place", x = 2.5, y = nothing)
    @test occursin("T(2.5, 5) * visual(", repr(source[]))
    run_edit(fig, "set_layer_visible"; layer_id = mark["id"], visible = false)
    @test !only(shown_state(fig)["marks"])["visible"]
    run_edit(fig, "remove_layer"; layer_id = mark["id"])
    @test isempty(shown_state(fig)["marks"])
end

@testset "The user selects a point and a rectangle" begin
    fig = figure(@plot data((; x = 1:3, y = 1:3)) * mapping(:x, :y) begin
        visual(Lines)
        visual(Scatter)
    end)
    editor, ax, dots = Grafico.editor(fig), only(axes_of(fig)), only(plots_of(fig, Scatter))
    @test editor(Dict("cmd" => "select", "plot_id" => id(dots), "index" => 2)) == 2
    @test editor.selection[] == (dots, 2)
    editor(Dict("cmd" => "select_brush", "axis_id" => id(ax), "rect" => [0, 1, 2, 3], "plots" => [(id(dots), [1, 2])]))
    @test editor.brush_selection[].axis === ax
    @test only(editor.brush_selection[].plots) == (dots => [1, 2])
end

@testset "A block lands where its preview shows it, and undo moves it back" begin
    fig = Figure(size = (900, 600))
    left = Axis(fig[1, 1])
    lines!(left, 1:5, 1:5; label = "a")
    right = Axis(fig[1, 2])
    legend = Legend(fig[1, 3], left)
    colorbar = Colorbar(fig[2, 1:2]; vertical = false, limits = (0, 1))
    box(block) = (b = block.layoutobservables.computedbbox[]; Float32[minimum(b)..., widths(b)...])
    boxes() = box.(fig.content)
    start = boxes()

    split = only(Grafico.editor(fig)(Dict("cmd" => "layout_handles"))["splits"])
    change = Dict("kind" => "resize_split", "grid_id" => split["grid_id"], "is_vertical" => true, "index" => 1, "share" => 0.72)
    @test run_edit(fig, "change_layout"; undo_id = 0, change) === nothing
    @test box(left)[3] > 1.5 * box(right)[3]
    run_edit(fig, "restore_layout"; undo_id = 0)

    places = [
        (legend, Dict("at" => "edge", "side" => "right")),
        (colorbar, Dict("at" => "edge", "side" => "bottom")),
        (legend, Dict("at" => "inside", "target_id" => id(right), "bbox_px" => Float32[600, 400, 60, 40])),
        (legend, Dict("at" => "beside", "side" => "top", "target_id" => id(left))),
        (left, Dict("at" => "swap", "target_id" => id(right))),
        (left, Dict("at" => "beside", "side" => "bottom", "target_id" => id(right))),
        (colorbar, Dict("at" => "beside_all", "side" => "right")),
    ]
    for (undo_id, (block, place)) in enumerate(places)
        change = Dict("kind" => "move_block", "block_id" => id(block), "place" => place)
        preview = Dict(only(Grafico.editor(fig)(Dict("cmd" => "preview_layout", "changes" => [change]))))
        @test run_edit(fig, "change_layout"; undo_id, change) === nothing
        @test all(b -> maximum(abs.(preview[id(b)] .- box(b))) < 2, fig.content)
        # Every row and column of the figure holds a block.
        spans = [c.span for c in fig.layout.content]
        @test all(row -> any(s -> row in s.rows, spans), 1:size(fig.layout)[1])
        @test all(col -> any(s -> col in s.cols, spans), 1:size(fig.layout)[2])
    end
    moved = boxes()
    foreach(undo_id -> run_edit(fig, "restore_layout"; undo_id), reverse(eachindex(places)))
    @test boxes() ≈ start
    foreach(undo_id -> run_edit(fig, "restore_layout"; undo_id), eachindex(places))
    @test boxes() ≈ moved
end

@testset "A legend moved inside a plot and back has no alignment left" begin
    rows = [(x = x, y = x + k, series = s) for (k, s) in enumerate(["alpha", "beta"]) for x in 1.0:4.0]
    fig = figure(@plot data(rows) * mapping(:x, :y; color = binned(:series)) begin
        visual(Scatter)
        Theme(Legend = (; position = :right))
    end)
    legend() = only(filter(b -> b isa Legend, fig.content))
    settings() = Grafico.graphic(fig)[].theme.settings.Legend
    function move(undo_id, place)
        change = Dict("kind" => "move_block", "block_id" => id(legend()), "place" => place)
        @test run_edit(fig, "change_layout"; undo_id, change) === nothing
    end
    move(1, Dict("at" => "inside", "target_id" => id(only(axes_of(fig))), "bbox_px" => Float32[300, 300, 60, 40]))
    @test haskey(settings(), :halign)
    move(2, Dict("at" => "beside_all", "side" => "right"))
    @test !haskey(settings(), :halign) && !haskey(settings(), :valign)
end

@testset "Each scale, theme and mapping of the plot editor draws" begin
    rows = [(x = x, y = sin(x) + 2, series = s) for s in ("alpha", "beta") for x in 0.1:0.5:6]
    fig = figure(@plot data(rows) * mapping(:x, :y; color = binned(:series)) begin
        visual(Scatter)
        visual(Lines)
        Scales(color = (; categories = ["alpha", "beta"]))
    end)
    for value in (":y", "binned(:series)")
        @test run_edit(fig, "set_mapping"; layer_id = nothing, role = "color", value_expr = value) === nothing
    end
    for (value, label) in (":y" => "y", "binned(:series)" => "series", ":x" => "x")
        @test run_edit(fig, "set_mapping"; layer_id = nothing, role = "x", value_expr = value) === nothing
        @test last(axes_of(fig)).xlabel[] == label
    end
    legends() = filter(b -> b isa Legend, fig.content)
    run_edit(fig, "set_legend"; key = "show", expr = "false")
    @test isempty(legends())
    run_edit(fig, "set_legend"; key = "show", expr = "true")
    @test length(legends()) == 1
    @test run_edit(fig, "set_theme"; base = "dark", key = "fontsize", expr = "20") === nothing
    @test only(legends()).labelsize[] == 20
    @test Makie.to_color(fig.scene.backgroundcolor[]).r < 0.25
    @test run_edit(fig, "set_theme"; base = nothing, key = "fontsize", expr = nothing) === nothing
    @test Makie.to_color(fig.scene.backgroundcolor[]).r > 0.9
end

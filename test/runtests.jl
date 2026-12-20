using Test, CairoMakie, Grafico

axes_of(fig) = filter(x -> x isa Axis,fig.content)
function plots_of(fig,T)
    found=Any[]
    function visit(p)
        p isa T && push!(found,p)
        foreach(visit,p.plots)
    end
    for axis in axes_of(fig), p in axis.scene.plots
        visit(p)
    end
    found
end

@testset "A plot that follows an Observable takes its theme when the figure is built" begin
    rows = Observable((x = [1., 2.], y = [1., 2.], z = [1., 2.]))
    plot = @plot data(rows) begin
        mapping(:x, :y, :z) * visual(Lines)
        Theme(size = (321, 234), Axis3 = (; azimuth = 0.3))
    end
    @test plot isa Observable
    fig = figure(plot)
    @test size(fig.scene) == (321, 234)
    @test only(filter(block -> block isa Axis3, fig.content)).azimuth[] == 0.3
end

@testset "Observable data and mappings" begin
    rows=Observable((x=[1.,2.,3.],y=[2.,4.,6.],z=[3.,6.,9.]))
    selected=Observable(:y)
    colour=Observable(:red)
    declaration=data(rows)*mapping(:x,selected)*visual(Lines;color=colour)
    @test declaration isa Observable
    @test spec(declaration) isa Makie.GridLayoutSpec
    fig=figure(declaration)
    axis=only(axes_of(fig))
    line=only(plots_of(fig,Lines))
    @test last.(line[1][]) ≈ [2,4,6]
    colour[]=:blue
    @test line.color[] == RGBAf(0,0,1,1)
    rows[]=(x=[1.,2.,3.],y=[4.,8.,12.],z=[5.,10.,15.])
    @test only(axes_of(fig)) === axis
    @test only(plots_of(fig,Lines)) === line
    @test last.(line[1][]) ≈ [4,8,12]
    selected[]=:z
    @test last.(only(plots_of(fig,Lines))[1][]) ≈ [5,10,15]
    colour[]=:green
    @test only(plots_of(fig,Lines)).color[] == Makie.to_color(:green)

    column=Observable([1.,3.,2.])
    fig=figure(data((x=[1.,2.,3.],y=column))*mapping(:x,:y)*visual(Scatter))
    points=only(plots_of(fig,Scatter))
    column[]=[2.,6.,4.]
    @test last.(points[1][]) ≈ [2,6,4]

    transform=Observable{Function}(identity)
    fig=figure(data((x=[1.,2.],y=[2.,3.]))*mapping(:x,:y=>transform)*visual(Lines))
    transform[]=x->x^2
    @test last.(only(plots_of(fig,Lines))[1][]) ≈ [4,9]
end

@testset "@plot keeps Observable sources" begin
    rows=Observable((x=[1.,2.],y=[2.,3.]))
    declaration=@plot data(rows)*mapping(:x,:y) begin
        visual(Lines)
        visual(Scatter)
    end
    fig=figure(declaration)
    rows[]=(x=[1.,2.],y=[5.,8.])
    @test last.(only(plots_of(fig,Lines))[1][]) ≈ [5,8]
    @test last.(only(plots_of(fig,Scatter))[1][]) ≈ [5,8]
end

@testset "Appearance and coordinate changes preserve scientific work" begin
    calls=Ref(0)
    counted=transformation(p->(calls[]+=1;p))
    colour=Observable(:red)
    window=Observable((0.,4.))
    graph=data((x=[1.,2.,3.],y=[2.,3.,4.]))*mapping(:x,:y)*counted*visual(Lines;color=colour)
    graph=graph*coord(x=(;limits=window))
    fig=figure(graph|graph)
    before=calls[]
    original=plots_of(fig,Lines)
    window[]=(.5,2.5)
    colour[]=:blue
    @test calls[] == before
    @test plots_of(fig,Lines) == original
    @test all(p->p.color[]==RGBAf(0,0,1,1),original)
    @test all(ax->ax.limits[][1]==(.5,2.5),axes_of(fig))
    @test size(colorbuffer(fig),1)>0
end

@testset "Reactive children and empty grid cells" begin
    rows=(x=[1.,2.],y=[2.,3.])
    base=data(rows)*mapping(:x,:y)*visual(Lines)
    calls=Ref(0)
    sibling=data(rows)*mapping(:x,:y)*transformation(p->(calls[]+=1;p))*visual(Scatter)
    child=Observable{Any}(base)
    fig=figure([base child; nothing sibling])
    @test length(axes_of(fig)) == 3
    initial=calls[]
    child[]=data((x=[1.,2.],y=[7.,9.]))*mapping(:x,:y)*visual(Lines)
    @test any(p->last.(p[1][])≈[7,9],plots_of(fig,Lines))
    @test calls[] == initial
    child[]=nothing
    @test length(axes_of(fig)) == 2
    @test calls[] == initial
    child[]=base
    @test length(axes_of(fig)) == 3
    @test calls[] == initial
    dynamic=Observable(rows)
    child[]=data(dynamic)*mapping(:x,:y)*visual(Lines)
    GC.gc()
    dynamic[]=(x=[1.,2.],y=[11.,13.])
    @test any(p->last.(p[1][])≈[11,13],plots_of(fig,Lines))
    child[]=base
    dynamic[]=(x=[1.,2.],y=[21.,23.])
    @test !any(p->last.(p[1][])≈[21,23],plots_of(fig,Lines))
    @test calls[] == initial

    live=Observable(base)
    @test length(axes_of(figure(live|base))) == 2
    @test length(axes_of(figure(live/base))) == 2
    @test length(axes_of(figure([base live; live base]))) == 4
    @test length(axes_of(figure(nothing|base))) == 1
    @test length(axes_of(figure(base/nothing))) == 1
    @test_throws ArgumentError figure([1 2;3 4])
    @test hcat(Observable(1),Observable(2)) isa Matrix
    @test vcat(Observable(1),Observable(2)) isa Vector
end

@testset "Existing author syntax with reactive data" begin
    rows=Observable((x=[1.,1.,2.,2.],y=[1.,3.,2.,4.]))
    declaration=@plot data(rows)*mapping(:x,:y;group=:x) begin
        result=apply(:y=>sum)
        result*visual(Scatter)
    end
    fig=figure(declaration)
    @test only(plots_of(fig,Scatter))[1][] ≈ Point2d[(1.,4.),(2.,6.)]
    rows[]=(x=[1.,1.,2.,2.],y=[2.,6.,4.,8.])
    @test only(plots_of(fig,Scatter))[1][] ≈ Point2d[(1.,8.),(2.,12.)]

    ## The straight line through the points by least squares, at the first and the last x.
    function line_fit(x,y)
        mx,my=sum(x)/length(x),sum(y)/length(y)
        a=sum((x.-mx).*(y.-my))/sum(abs2,x.-mx)
        ends=[first(x),last(x)]
        (; x=ends, y=a.*(ends.-mx).+my)
    end
    measurements=Observable((x=[1.,2.,3.,4.],y=[3.,5.,7.,9.]))
    fitted=@plot data(measurements)*mapping(:x,:y) begin
        result=apply([:x,:y]=>line_fit)
        mapping(result.x,result.y)*visual(Lines)
    end
    fig=figure(fitted)
    @test first(only(plots_of(fig,Lines))[1][]) ≈ Point2d(1,3)
    measurements[]=(x=[1.,2.,3.,4.],y=[4.,7.,10.,13.])
    @test last(only(plots_of(fig,Lines))[1][]) ≈ Point2d(4,13)

    fig=figure(data(rows)*mapping(:x,:y)*(visual(Lines)+visual(Scatter)))
    rows[]=(x=[1.,1.,2.,2.],y=[3.,9.,6.,12.])
    @test last.(only(plots_of(fig,Lines))[1][]) ≈ [3,9,6,12]
    @test last.(only(plots_of(fig,Scatter))[1][]) ≈ [3,9,6,12]
end

@testset "Live coordinates survive other panel changes" begin
    rows=(x=[1.,2.,3.],y=[2.,3.,4.])
    window=Observable((0.,4.))
    sibling=data(rows)*mapping(:x,:y)*visual(Lines)*coord(x=(limits=window,))
    child=Observable{Any}(data(rows)*mapping(:x,:y)*visual(Scatter))
    fig=figure(child|sibling)
    axis=axes_of(fig)[2]
    line=only(plots_of(fig,Lines))
    window[]=(.5,2.5)
    child[]=nothing
    child[]=data(rows)*mapping(:x,:y)*visual(Scatter)
    @test axis in axes_of(fig)
    @test axis.limits[][1] == (.5,2.5)
    @test only(plots_of(fig,Lines)) === line
    @test length(axes_of(figure(sibling|Observable{Any}(nothing)))) == 1
    @test length(axes_of(figure(Observable{Any}(nothing)/sibling))) == 1

    empty=figure([nothing sibling];figure_kw=(size=(800,400),))
    colorbuffer(empty)
    viewport=only(axes_of(empty)).scene.viewport[]
    @test viewport.origin[1] > 400
end

@testset "Native palette indices survive compilation" begin
    rows = Observable((x = [1., 2., 3.], y = [2., 3., 4.]))
    opacity = Observable(1.0)
    graph = data(rows) * mapping(:x, :y) * visual(Lines; color = Cycled(2), alpha = opacity)
    palette = [Makie.to_color(:red), Makie.to_color(:green), Makie.to_color(:blue)]
    fig = Makie.with_theme(palette = (color = palette,)) do
        figure(graph)
    end
    line = only(plots_of(fig, Lines))
    @test line.color[] == palette[2]
    @test size(colorbuffer(fig), 1) > 0
    rows[] = (x = [1., 2., 3.], y = [4., 5., 6.])
    @test only(plots_of(fig, Lines)) === line
    @test line.color[] == palette[2]
    opacity[] = 0.5
    @test line.alpha[] == 0.5

    index = Observable(Cycled(1))
    live = figure(data(rows) * mapping(:x, :y) * visual(Lines; color = index))
    native_palette = Makie.to_value(Makie.current_default_theme().palette.color)
    native_line = only(plots_of(live, Lines))
    @test native_line.color[] == native_palette[1]
    index[] = Cycled(3)
    @test native_line.color[] == native_palette[3]
    @test size(colorbuffer(live), 1) > 0

    flexible_color = Observable{Any}(:red)
    flexible = figure(data(rows) * mapping(:x, :y) * visual(Lines; color = flexible_color))
    flexible_color[] = Cycled(2)
    @test only(plots_of(flexible, Lines)).color[] == native_palette[2]

    styled = figure(data((x = [1., 2.], y = [2., 3.])) * mapping(:x, :y) *
        visual(Lines; cycle = [:color, :linestyle], color = Cycled(2)))
    @test only(plots_of(styled, Lines)).cycle[] !== nothing
end

@testset "Bars coloured by their own categories have a legend" begin
    rows = [(chip = c, I = v) for c in ("A", "B") for v in (1.0, 2.0)]
    fig = figure(data(rows) * mapping(binned(:chip), :I; color = binned(:chip)) * apply(:I => sum) * visual(BarPlot))
    legend = only(filter(block -> block isa Legend, fig.content))
    @test length(only(legend.entrygroups[])[2]) == 2
end

@testset "A second y with a function and a title" begin
    rows = (x = [1.0, 2.0], I = [1.0, 2.0])
    two = @plot data(rows) * mapping(; x = :x, y = :I => "I", y2 = (:I => v -> 10v) => "10 I", color = ydims()) begin
        visual(Lines)
    end
    @test sort([maximum(last.(line[1][])) for line in plots_of(figure(two), Lines)]) ≈ [2.0, 20.0]
    scaled = @plot data(rows) * mapping(; x = :x, y = :I, y2 = :I => v -> 10v) begin
        visual(Lines)
        scales(y2 = (; scale = log10))
    end
    @test sort([axis.yaxisposition[] for axis in axes_of(figure(scaled))]) == [:left, :right]
end

@testset "Marks with units drawn per row have a legend" begin
    rows = (x = [1.0, 2.0], y = [1.0, 2.0], group = ["a", "b"])
    fig = figure(data(rows) * mapping(:x, :y; color = binned(:group)) * visual(CircleMark; r = Grafico.pixels(10)))
    legend = only(filter(block -> block isa Legend, fig.content))
    @test length(only(legend.entrygroups[])[2]) == 2
end

@testset "Marks drawn per row take colours from a continuous scale" begin
    rows = (x = [1.0, 2.0], y = [1.0, 2.0], v = [0.0, 1.0])
    fig = figure(data(rows) * mapping(:x, :y; color = :v) * visual(CircleMark; r = Grafico.pixels(10)))
    ## One plot draws both disks, with a colour for each.
    disks = only(only(plots_of(fig, Grafico.PlacedMark)).plots)
    @test length(disks.color[]) == 2 && disks.color[][1] != disks.color[][2]
    @test count(block -> block isa Colorbar, fig.content) == 1
end

@testset "A morph ends on a palette index" begin
    x = collect(0.0:0.5:3.0)
    palette = [:navy, :teal, :plum, :tomato]
    fig = figure(data((; x, y = x)) * mapping(:x, :y) * visual(Lines); figure_kw = (palette = (color = palette,),))
    target = data((; x, y = 2x)) * mapping(:x, :y) * visual(Lines; color = Cycled(4))
    Grafico.seek!(Grafico.plan(to(fig => target; duration = 1)), 1)
    @test only(plots_of(fig, Lines)).color[] == Makie.to_color(:tomato)
    @test size(colorbuffer(fig), 1) > 0
end

@testset "coord chooses the axis type" begin
    rows = (angle = [0.0, 1.0, 2.0], radius = [1.0, 2.0, 3.0])
    graph = data(rows) * mapping(:angle, :radius) * visual(Lines)
    polar = only(filter(block -> block isa PolarAxis, figure(graph * coord(PolarAxis; rlimits = (0, 4), direction = -1)).content))
    @test polar.rlimits[] == (0, 4) && polar.direction[] == -1
    macro_form = @plot data(rows) * mapping(:angle, :radius) begin
        visual(Lines)
        coord(PolarAxis; theta_0 = π / 2)
    end
    @test only(filter(block -> block isa PolarAxis, figure(macro_form).content)).theta_0[] ≈ π / 2
    @test occursin("coord(PolarAxis; theta_0", sprint(show, macro_form))
    turned = data((x = [1., 2.], y = [1., 2.], z = [1., 2.])) * mapping(:x, :y, :z) * visual(Scatter) * coord(Axis3; azimuth = 1.0)
    @test only(filter(block -> block isa Axis3, figure(turned).content)).azimuth[] == 1.0
    @test_throws ArgumentError coord(PolarAxis; rgridcolor = :grey)
    @test_throws ArgumentError coord(Axis; azimuth = 1.0)
    @test_throws ArgumentError figure(graph * coord(PolarAxis) * coord(Axis3))
    ## `coord(Axis)` is the default axis, with its limits.
    flat = only(filter(block -> block isa Axis, figure(graph * coord(Axis; x = (; limits = (-1, 5)))).content))
    @test flat.limits[][1] == (-1, 5)
end

@testset "Coordinates exclude labels and appearance" begin
    @test_throws ArgumentError coord(x = (label = "Time",))
    @test_throws ArgumentError coord(y = (ticklabelsvisible = false,))
    @test_throws ArgumentError coord(title = "Signal")
    graph = data((x = [1., 2.], y = [2., 3.])) *
        mapping(:x => "Time", :y => "Current") * visual(Lines) *
        coord(x = (limits = (0., 4.),)) *
        Theme(Axis = (ylabelvisible = false,))
    axis = only(axes_of(figure(graph)))
    @test axis.xlabel[] == "Time"
    @test axis.ylabel[] == "Current"
    @test axis.ylabelvisible[] == false
end

@testset "The weights role reaches visual(Hist)" begin
    rows = (current = [0., 1., 2., 3.], weight = [1., 2., 4., 8.])
    edges = [0., 1., 2., 3.5]
    plain = data(rows) * mapping(:current) * visual(Hist; bins = edges)
    @test last.(only(plots_of(figure(plain), Hist)).points[])[1:3] == [1, 1, 2]
    weighted = data(rows) * mapping(:current; weights = :weight) * visual(Hist; bins = edges)
    @test last.(only(plots_of(figure(weighted), Hist)).points[])[1:3] == [1, 2, 12]
end

include("test_motion.jl")
include("test_derive.jl")
include("test_morph.jl")

@testset "Y-series selectors survive reactive macro inputs" begin
    rows = Observable((x = [0., 1., 2.], a = [1., 2., 3.], b = [4., 5., 6.]))
    graph = @plot data(rows) * mapping(; x = :x, y = :a, y2 = :b, color = ydims()) begin
        visual(Lines)
    end
    fig = figure(graph)
    lines = plots_of(fig, Lines)
    @test length(lines) == 2
    @test [last.(line[1][]) for line in lines] == [[1., 2., 3.], [4., 5., 6.]]
    rows[] = (x = [0., 1., 2.], a = [3., 6., 9.], b = [2., 4., 8.])
    @test plots_of(fig, Lines) == lines
    @test [last.(line[1][]) for line in lines] == [[3., 6., 9.], [2., 4., 8.]]
end

include("test_plotmarks.jl")


include("test_annotations.jl")
include("test_apply.jl")
include("test_arguments.jl")
include("test_bins.jl")
include("test_shapes.jl")
include("test_editing.jl")

@testset "A plot takes its items from data(items) and displays as its figure" begin
    items = (plant = ["basil", "mint"], data = (day = [[0, 7], [0, 7]], height = [[2.0, 5.5], [3.0, 7.0]]))
    growth = @plot mapping(:data.day, :data.height; color = binned(:plant)) begin
        visual(Scatter)
        visual(Lines)
    end
    png = MIME"image/png"()
    @test !showable(png, growth)
    @test !showable(png, visual(Lines))
    bound = data(items) * growth
    @test showable(png, bound)
    @test length(plots_of(figure(bound), Lines)) == 2
    @test !isempty(sprint(show, png, bound))
    @test showable(png, data((x = [1, 2], y = [3, 4])) * mapping(:x, :y) * visual(Lines))
end

@testset "Settings multiply a plot in any order" begin
    graph = data((x = [1., 2.], y = [2., 3.])) * mapping(:x, :y) * visual(Lines)
    limits(plot) = only(axes_of(figure(plot))).finallimits[]
    a = graph * coord(x = (limits = (0., 4.),)) * legend(position = :bottom)
    b = legend(position = :bottom) * (coord(x = (limits = (0., 4.),)) * graph)
    @test limits(a) == limits(b)
    @test first(limits(a).origin) == 0
end

# A name of `Main` used by plot code, such as a function of the project.
grafico_code_scale(v) = 10v
const grafico_code_x = 1

@testset "evaluate_code takes from Main only the names that the code does not give a value" begin
    @test Grafico.evaluate_code("grafico_code_scale(2)") == 20
    # Names that the code defines stay its own, and leave those of `Main` as they are.
    @test Grafico.evaluate_code("grafico_code_x(v) = 2v\ngrafico_code_x(3)") == 6
    @test Grafico.evaluate_code("grafico_code_scale(v, w) = v + w\ngrafico_code_scale(1, 2)") == 3
    @test length(methods(grafico_code_scale)) == 1
    @test Grafico.evaluate_code("[grafico_code_x for grafico_code_x in 1:3]") == [1, 2, 3]
    @test Grafico.evaluate_code("let grafico_code_x = 5; grafico_code_x end") == 5
end

@testset "a plot without lines gives itself again through its code, also with settings" begin
    for code in ("@plot mapping(:a, :b) begin end", "@plot mapping(:a, :b) begin\n    nothing\n    Theme(fontsize = 20)\nend")
        plot = Grafico.evaluate_code(code)
        @test isempty(plot.lines)
        @test repr(Grafico.evaluate_code(repr(plot))) == repr(plot)
    end
    # A block of settings alone draws the header.
    @test length(Grafico.evaluate_code("@plot mapping(:a, :b) begin\n    Theme(fontsize = 20)\nend").lines) == 1
end

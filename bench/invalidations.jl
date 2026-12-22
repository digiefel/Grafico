# Whether the code that Grafico's workload compiles stays valid once Grafico and CairoMakie are loaded.
#
#     julia --project=bench bench/invalidations.jl
#
# Run it in a fresh session. It loads the packages while SnoopCompile watches for invalidations, the
# compiled code that a new method makes Julia discard, and prints how many method instances each
# package loses, with the methods that caused the most. Then it checks whether the main entry points
# of a figure still have valid compiled code, as the workload left them.

using SnoopCompileCore
invalidations = @snoop_invalidations using Grafico, CairoMakie
using SnoopCompile, MethodAnalysis

lost = uinvalidated(invalidations)
by_module = Dict{Module,Int}()
for mi in lost
    mi isa Core.MethodInstance && mi.def isa Method || continue
    by_module[mi.def.module] = get(by_module, mi.def.module, 0) + 1
end
println("invalidated method instances: ", length(lost))
for (mod, n) in sort!(collect(by_module); by = last, rev = true)
    println("  ", rpad(n, 7), mod)
end
trees = invalidation_trees(invalidations)
println("\nthe methods whose definition invalidated the most:")
for tree in last(trees, 10)
    println("  ", rpad(SnoopCompile.countchildren(tree), 7), tree.method)
end

# A method instance has valid compiled code when one of its cached versions is valid in the current world.
function valid(mi::Core.MethodInstance)
    isdefined(mi, :cache) || return false
    code = mi.cache
    while true
        code.max_world == typemax(UInt) && return true
        isdefined(code, :next) || return false
        code = code.next
    end
end
println("\nentry points with valid compiled code:")
for (f, types) in ((Grafico._compile_plain_plot, (Grafico.Layer,)), (Grafico._compile_plot, (Grafico.Layer,)),
                   (Grafico.panels_spec, (Grafico.Graphic,)), (Grafico.compute_axes_grid, (Grafico.ProcessedLayers, Any)))
    found = methodinstances(f)
    println("  ", rpad(nameof(f), 22), count(valid, found), " of ", length(found), " instances")
end

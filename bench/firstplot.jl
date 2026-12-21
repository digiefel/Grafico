# Time to first figure: how long a fresh Julia session takes to load Grafico and draw typical figures.
#
#     julia --project=bench bench/firstplot.jl           # Grafico first
#     julia --project=bench bench/firstplot.jl makie     # the same figures in plain Makie first
#
# Run each in a fresh process: the first figure of a session is the one that compiles. For each
# figure the script prints three times, in this order:
#
#   spec    Grafico builds the description of the figure (`spec(plot)`), a `Makie.SpecApi` value
#   figure  `figure(plot)`: Grafico builds the spec again, then Makie builds the figure from it
#   draw    CairoMakie draws the figure into an image (`colorbuffer`)
#
# Each time is followed by the share that Julia spent compiling, from `@timed`. The figures are drawn
# twice: the first round compiles, the second ("warm") shows the cost of the work itself.
#
# With `makie`, the script first draws figures of the same kind with plain Makie, so that the
# Grafico figures after them pay only for what Grafico adds on top of Makie.
#
# To measure Grafico without its precompile workload, write a file `bench/LocalPreferences.toml`
# with the two lines `[Grafico]` and `precompile_workload = false`; Julia then precompiles Grafico
# again. Git ignores that file.

t_using = @timed using Grafico, CairoMakie
const MAKIE_FIRST = "makie" in ARGS

include("figures.jl")

# Print each line as soon as it is known, also when the output goes to a file.
say(parts...) = (println(parts...); flush(stdout))

seconds(t) = rpad(string(round(t.time; digits = 2), " s"), 9) *
             lpad(string(round(Int, 100 * t.compile_time / max(t.time, 1e-9)), "%"), 4)

say("using Grafico, CairoMakie   ", seconds(t_using))

if MAKIE_FIRST
    for round_name in ("first", "warm")
        say("\nplain Makie, $round_name round")
        for (name, make) in makie_figures()
            fig = Ref{Any}()
            tf = @timed (fig[] = make())
            td = @timed colorbuffer(fig[])
            say("  ", rpad(name, 32), "figure ", seconds(tf), "   draw ", seconds(td))
        end
    end
end

for round_name in ("first", "warm")
    say("\nGrafico, $round_name round")
    tb = @timed grafico_figures()
    say("  ", rpad("build the six plots", 32), seconds(tb))
    total = tb.time
    for (name, plot) in tb.value
        ts = @timed spec(plot)
        fig = Ref{Any}()
        tf = @timed (fig[] = figure(plot))
        td = @timed colorbuffer(fig[])
        total += ts.time + tf.time + td.time
        say("  ", rpad(name, 32), "spec ", seconds(ts), "   figure ", seconds(tf), "   draw ", seconds(td))
    end
    say("  ", rpad("total", 32), round(total; digits = 2), " s")
end

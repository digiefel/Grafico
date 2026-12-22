# The timeline of the edits of a figure. Each edit is one step of it, as in an animation, and undo is a
# move back along the timeline:
#
#     seconds            0           1           2           3
#                        ├───────────┼───────────┼───────────┤
#     title of the axis  "Wind"      "Rain"      "Rain"      "Rain"
#     color of the plot  :red        :red        :blue       :green
#
#     Ctrl+Z at 3 s moves to 2 s, where the plot is blue. A new edit there replaces what follows.
#
# A timeline sets Observables. The plot of a Grafico figure is in one already. In any other figure, a
# `Setting` holds the Observable of each attribute that the editor has changed.

"""
Something that the editor changes in a figure that `figure(plot)` did not draw, such as the color of a
plot: `observable` sets it, `present()` reads it from the figure, and `exists()` tells whether the
figure still has it.
"""
struct Setting
    observable::Observable{Any}
    present::Any
    exists::Any
end

function follow_setting(set!, present, exists = () -> true)
    observable = Observable{Any}(present())
    on(set!, observable)
    return Setting(observable, present, exists)
end

const SECONDS_OF_EDIT = 1.0

# The steps that a timeline keeps.
const LONGEST_HISTORY = 256

# A drag of a number sends many edits. Those of one setting that follow each other within this many
# seconds become one step.
const SAME_EDIT_SECONDS = 1.0

# The channels of the timeline, each with the value that it has at the present time.
_present_values(timeline) = [(channel, Grafico._motion_value(channel, timeline.time[])) for channel in timeline.channels]

# Take over what code has changed in the figure since the last edit. Returns whether it changed something.
function follow_code!(editor::FigureEditor)
    (; timeline, settings) = editor
    ## Between two steps, the figure shows values that belong to no edit.
    Grafico._is_between_steps(timeline) && return false
    for (key, setting) in collect(settings)
        if setting.exists()
            value = setting.present()
            ## Makie has this value already, so nothing needs to hear of it.
            isequal(setting.observable[], value) || (setting.observable.val = value)
        else
            delete!(settings, key)
            filter!(channel -> channel.observable !== setting.observable, timeline.channels)
        end
    end
    timeline.time[] == timeline.stop || return false
    changed = [channel.observable for (channel, value) in _present_values(timeline) if !isequal(channel.observable[], value)]
    ## Undo of the edits before this change must bring back the values from before it.
    isempty(changed) || Grafico._append!(timeline, Grafico.to((o => o[] for o in changed)...; duration = 0); live = true)
    return !isempty(changed)
end

# Move to the closest step before an edit, because the values between two steps can't be edited.
function settle!(timeline)
    Grafico._is_between_steps(timeline) || return
    before, after, now = Grafico.previous_step(timeline), Grafico.next_step(timeline), timeline.time[]
    Grafico.seek!(timeline, now - before < after - now ? before : after)
    return
end

# Save the value that an edit has just given to `observable` as a step at the present time. It replaces
# the steps that follow. `setting` is equal for two edits of the same setting, and `nothing` for an edit
# that is always a step of its own.
function save_edit!(editor::FigureEditor, observable::Observable, setting; joins = true, now = time())
    (; timeline, last_edit) = editor
    Grafico._cut!(timeline, timeline.time[])
    joins &= setting !== nothing && isequal(setting, last_edit.setting)
    if joins && now - last_edit.time < SAME_EDIT_SECONDS && last_edit.stop == timeline.stop
        Grafico._cut!(timeline, Grafico.previous_step(timeline))
    end
    Grafico._append!(timeline, Grafico.to(observable => observable[]; duration = SECONDS_OF_EDIT); live = true)
    editor.last_edit = (; setting, time = now, stop = timeline.stop)
    ends = sort!(unique!([s.stop for channel in timeline.channels for s in channel.segments]))
    length(ends) > LONGEST_HISTORY && Grafico._forget!(timeline, ends[end - LONGEST_HISTORY])
    ## The figure has these values already, so this moves only the time.
    Grafico.seek!(timeline, timeline.stop)
    return
end

function clear_edits!(editor::FigureEditor)
    (; timeline) = editor
    editor.last_edit = (; setting = nothing, time = 0.0, stop = 0.0)
    map!(c -> typeof(c)(c.observable, c.observable[], empty!(c.segments)), timeline.channels, timeline.channels)
    timeline.start = timeline.stop = 0.0
    timeline.time[] = 0.0
    return
end

# Save a change of the plot of a Grafico figure from code. A plot of other data starts a new timeline,
# because the plots before it would keep their data in memory.
function save_change_from_code!(editor::FigureEditor, source)
    (; timeline) = editor
    plot = source[]
    channel = Grafico._follow!(timeline, source)
    before = Grafico._motion_value(channel, timeline.time[])
    ## The timeline itself has moved to this plot, or an animation is between two plots.
    (isequal(plot, before) || plot isa Grafico._MorphedPlot) && return
    editor.is_editing = true
    try
        _has_same_data(before, plot) ? save_edit!(editor, source, :code) : clear_edits!(editor)
    finally
        editor.is_editing = false
    end
    update_state!(editor)
    return
end

# The tables that the layers of a plot take their data from.
_data_tables(plot::Grafico.Graphic) = reduce(vcat, [[_data_tables(plot.header)]; [_data_tables(line.layers) for line in plot.lines];
    [_data_tables(line) for (_, line) in plot.steps]; [_data_tables(cell) for (_, cell) in plot.cells]]; init = Any[])
_data_tables(line::Grafico.InputLine) = _data_tables(line.layer)
_data_tables(layers::Grafico.Layers) = mapreduce(_data_tables, vcat, layers.layers; init = Any[])
_data_tables(layer::Grafico.Layer) = layer.data === nothing ? Any[] : Any[layer.data isa Grafico.Columns ? layer.data.columns : layer.data]
_data_tables(plot::Observable) = _data_tables(plot[])
_data_tables(other) = Any[]

function _has_same_data(a, b)
    before = _data_tables(a)
    return all(table -> any(old -> old === table, before), _data_tables(b))
end

# The value of a setting of a plot as the user wrote it, such as `:red`. Makie keeps the color itself
# in the plot's output.
function written_value(plot::AbstractPlot, key::Symbol)
    input = get(plot.attributes.inputs, key, nothing)
    value = input === nothing ? nothing : Makie.to_value(input.value)
    return value === nothing || value === :cycled || value isa Makie.Automatic ? getproperty(plot, key)[] : value
end

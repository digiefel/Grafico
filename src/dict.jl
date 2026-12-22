using Makie: automatic

const KeyType = Union{Symbol, Int}

const Arguments = Vector{Any}
const NamedArguments = OrderedDict{Symbol, Any}
const MixedArguments = OrderedDict{KeyType, Any}

# make a copy with distinct keys
set(d::AbstractDict, ps::Pair...) = merge(d, OrderedDict(ps))

filterkeys(f, d::AbstractDict) = filter(((k, _),) -> f(k), d)

function separate_by_key_value(f, d::AbstractDict)
    d1, d2 = empty(d), empty(d)
    for (k, v) in pairs(d)
        target = ifelse(f(k, v), d1, d2)
        target[k] = v
    end
    return d1, d2
end

valid_options(; options...) = valid_options(values(options))

function valid_options(nt)
    ks = filter(k -> nt[k] !== automatic, keys(nt))
    return NamedTuple{ks}(nt)
end

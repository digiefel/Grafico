using Makie: Makie, Attributes, Poly, poly!, @recipe

"""
    choropleth(geometries; transformation, attributes...)

Choropleth map, where regions are defined by `geometries`. The geometries are those of GeoInterface,
such as the countries that GeoJSON or Shapefile read, so load one of these packages first.
Use `transformation` to transform coordinates
(see [Proj.jl](https://github.com/JuliaGeo/Proj.jl) for more information).

!!! warning

    The `transformation` keyword argument is experimental and could be deprecated
    (even in a non-breaking release) in favor of a different syntax.
"""
@recipe Choropleth (geometries,) begin
    Makie.documented_attributes(Poly)...
end

function Makie.plot!(p::Choropleth)
    poly!(p, Attributes(p), p.geometries)
    return p
end

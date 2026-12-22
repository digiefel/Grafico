"""
Draws the geometries of GeoInterface, such as the countries that GeoJSON or Shapefile read, with
`Choropleth`, and treats a column of them as geometries.
"""
module GraficoGeoInterfaceExt

using Grafico: Grafico, Choropleth
using GeoInterface: MultiPolygonTrait, PolygonTrait, coordinates, geomtrait, isgeometry
using GeometryBasics: MultiPolygon, Polygon
using Makie: Makie, Point2f

struct TrivialTransformation end

const trivialtransformation = TrivialTransformation()

(::TrivialTransformation)(pt) = pt[1], pt[2]

to_points(transf, ring) = map(Point2f ∘ transf, ring)

function to_polygon(transf, rings)
    exterior, interiors... = map(Base.Fix1(to_points, transf), rings)
    return Polygon(exterior, interiors)
end

function to_multipolygon(transf, coords)
    polygons = map(Base.Fix1(to_polygon, transf), coords)
    return MultiPolygon(polygons)
end

function to_geometry(transf, shape)
    if !isgeometry(shape)
        msg = "Argument must be a geometry"
        throw(ArgumentError(msg))
    end
    trait = geomtrait(shape)
    coords = coordinates(shape)
    if trait isa PolygonTrait
        return to_polygon(transf, coords)
    elseif trait isa MultiPolygonTrait
        return to_multipolygon(transf, coords)
    else
        msg = "Only `Polygon` and `MultiPolygon` are supported"
        throw(ArgumentError(msg))
    end
end

Makie.used_attributes(::Type{<:Choropleth}, v::AbstractVector) = (:transformation,)

function Makie.convert_arguments(
        ::Type{<:Choropleth}, v::AbstractVector;
        transformation = trivialtransformation
    )
    geometries = map(Base.Fix1(to_geometry, transformation), v)
    return (geometries,)
end

end

"""
    simplify(mp::V; tolerance=1e-5) where V<:Union{Polygon,MultiPolygon}

Modifies the polygon (currently using the ArchGDAL `simplify` implementation) to
reduce its complexity.
"""
function simplify(mp::V; tolerance=1e-5) where {V<:Union{Polygon,MultiPolygon,Line,MultiLine}}
    sgeom = SimpleSDMPolygons.AG.simplify(mp.geometry, tolerance)
    trait = SimpleSDMPolygons.GI.trait(sgeom)
    T = if trait isa SimpleSDMPolygons.GI.PolygonTrait
        Polygon
    elseif trait isa SimpleSDMPolygons.GI.MultiPolygonTrait
        MultiPolygon
    elseif trait isa SimpleSDMPolygons.GI.LineStringTrait
        Line
    elseif trait isa SimpleSDMPolygons.GI.MultiLineStringTrait
        MultiLine
    else
        error("Unsupported geometry trait: $(typeof(trait))")
    end
    return T(sgeom)
end

"""
    simplify(f::Feature; kw...)

Simplifies a `Feature` and keeps its properties.
"""
simplify(f::Feature; kw...) = Feature(simplify(f.geometry; kw...), f.properties)

"""
    simplify(fc::FeatureCollection; kw...)

Simplifies a `FeatureCollection`, by simplifying all of its features and keeps their properties.
"""
simplify(fc::FeatureCollection; kw...) = FeatureCollection(simplify.(fc.features; kw...))

@testitem "We can simplify a Polygon" begin
    url = "https://nominatim.openstreetmap.org/search?q=Iceland&format=geojson&polygon_geojson=1&limit=1"
    headers = ["User-Agent" => "SimpleSDMPolygons-tests/1.0"]
    body = String(take!(SimpleSDMPolygons.Downloads.download(url, IOBuffer(); headers)))
    geom = first(SimpleSDMPolygons._polygonize(SimpleSDMPolygons.GJ.read(body)).features).geometry

    s = simplify(geom; tolerance=1e-2)
    @test s isa MultiPolygon
    @test !isnothing(SimpleSDMPolygons.GI.crs(s))
    @test SimpleSDMPolygons.GI.npoint(s) < SimpleSDMPolygons.GI.npoint(geom)
end

@testitem "We can simplify a MultiPolygon" begin
    url = "https://nominatim.openstreetmap.org/search?q=Hawaii&format=geojson&polygon_geojson=1&limit=1"
    headers = ["User-Agent" => "SimpleSDMPolygons-tests/1.0"]
    body = String(take!(SimpleSDMPolygons.Downloads.download(url, IOBuffer(); headers)))
    geom = first(SimpleSDMPolygons._polygonize(SimpleSDMPolygons.GJ.read(body)).features).geometry

    s = simplify(geom; tolerance=1e-2)
    @test s isa MultiPolygon
    @test !isnothing(SimpleSDMPolygons.GI.crs(s))
    @test SimpleSDMPolygons.GI.npoint(s) < SimpleSDMPolygons.GI.npoint(geom)
end

@testitem "We can simplify a Line" begin
    url = "https://nominatim.openstreetmap.org/search?q=Saint+Lawrence+River&format=geojson&polygon_geojson=1&limit=1"
    headers = ["User-Agent" => "SimpleSDMPolygons-tests/1.0"]
    body = String(take!(SimpleSDMPolygons.Downloads.download(url, IOBuffer(); headers)))
    geom = first(SimpleSDMPolygons._polygonize(SimpleSDMPolygons.GJ.read(body)).features).geometry

    s = simplify(geom; tolerance=1e-2)
    @test s isa MultiLine
    @test !isnothing(SimpleSDMPolygons.GI.crs(s))
    @test SimpleSDMPolygons.GI.npoint(s) < SimpleSDMPolygons.GI.npoint(geom)
end

@testitem "We can simplify a MultiLine" begin
    url = "https://nominatim.openstreetmap.org/search?q=Trans-Canada+Highway&format=geojson&polygon_geojson=1&limit=1"
    headers = ["User-Agent" => "SimpleSDMPolygons-tests/1.0"]
    body = String(take!(SimpleSDMPolygons.Downloads.download(url, IOBuffer(); headers)))
    geom = first(SimpleSDMPolygons._polygonize(SimpleSDMPolygons.GJ.read(body)).features).geometry

    s = simplify(geom; tolerance=1e-2)
    @test s isa MultiLine
    @test !isnothing(SimpleSDMPolygons.GI.crs(s))
    @test SimpleSDMPolygons.GI.npoint(s) < SimpleSDMPolygons.GI.npoint(geom)
end

@testitem "We can simplify a FeatureCollection" begin
    url = "https://nominatim.openstreetmap.org/search?q=Saint+Lawrence+River&format=geojson&polygon_geojson=1&limit=1"
    headers = ["User-Agent" => "SimpleSDMPolygons-tests/1.0"]
    body = String(take!(SimpleSDMPolygons.Downloads.download(url, IOBuffer(); headers)))
    fc = SimpleSDMPolygons._polygonize(SimpleSDMPolygons.GJ.read(body))

    s = simplify(fc; tolerance=1e-2)
    @test s isa FeatureCollection
    @test !isnothing(SimpleSDMPolygons.GI.crs(first(s.features).geometry))
    @test sum(f -> SimpleSDMPolygons.GI.npoint(f.geometry), s.features) < sum(f -> SimpleSDMPolygons.GI.npoint(f.geometry), fc.features)
end

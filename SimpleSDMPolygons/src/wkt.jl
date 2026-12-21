"""
    to_wkt(geom::AbstractGeometry)

Exports a geometry (`Polygon`, `MultiPolygon`, `Line`, `MultiLine`) to its WKT string representation.
For a `Feature`, exports its underlying geometry (properties are dropped).
For a `FeatureCollection`, exports a `GEOMETRYCOLLECTION`.

When `filepath` is provided, writes the WKT string to that file and returns `filepath`.
"""
wkt(geom::Union{Polygon, MultiPolygon, Line, MultiLine}) = SimpleSDMPolygons.AG.toWKT(geom.geometry)
wkt(feat::Feature) = wkt(feat.geometry)
function wkt(fc::FeatureCollection)
    geoms = join(wkt.(fc.features), ", ")
    return "GEOMETRYCOLLECTION ($geoms)"
end

function wkt(filepath::AbstractString, geom::AbstractGeometry)
    write(filepath, wkt(geom))
    return filepath
end

@testitem "We can export geometries to WKT" begin
    poly = Polygon([(0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0)])
    line = Line([(0.0, 0.0), (1.0, 1.0)])
    feat = Feature(poly, Dict("name" => "test"))
    fc = FeatureCollection([feat, Feature(line, Dict("name" => "test2"))])

    @test startswith(wkt(poly), "POLYGON")
    @test startswith(wkt(line), "LINESTRING")
    @test wkt(feat) == wkt(poly)
    @test startswith(wkt(fc), "GEOMETRYCOLLECTION")

    path = tempname() * ".wkt"
    @test wkt(path, poly) == path
    @test read(path, String) == wkt(poly)
    rm(path; force=true)
end

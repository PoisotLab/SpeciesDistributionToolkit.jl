"""
    buffer(geom::T, radius::F) where {T <: AbstractGeometry, F <: AbstractFloat}

Applies a buffer (in _degrees_) to any linear geometry. The use-case for this is to grab a linear object, usually a river from `OpenStreetMap`, and turn it into a buffered polygon.
"""
function buffer(geom::T, radius::F) where {T <: AbstractGeometry, F <: AbstractFloat}
    buffered_geom = AG.buffer(geom.geometry, radius)
    target_crs = AG.importEPSG(4326)
    _add_crs(buffered_geom, target_crs)
    if AG.getgeomtype(buffered_geom) == AG.wkbMultiPolygon
        return MultiPolygon(buffered_geom)
    else
        return Polygon(buffered_geom)
    end
end

function buffer(feat::Feature, radius::F) where {F <: AbstractFloat}
    return Feature(
        buffer(feat.geometry, radius),
        feat.properties,
    )
end

function buffer(collec::FeatureCollection, radius::F) where {F <: AbstractFloat}
    return FeatureCollection(buffer.(collec.features, radius))
end

@testitem "We can buffer an OpenStreetMap output" begin

    url = "https://nominatim.openstreetmap.org/search?q=Saint+Lawrence+River&format=geojson&polygon_geojson=1&limit=1"
    headers = ["User-Agent" => "SimpleSDMPolygons-tests/1.0"]
    body = String(take!(SimpleSDMPolygons.Downloads.download(url, IOBuffer(); headers)))

    gj_fc = SimpleSDMPolygons.GJ.read(body)
    fc = SimpleSDMPolygons._polygonize(gj_fc)

    radius = 0.01
    buffered_fc = buffer(fc, radius)
    buffered_feat = buffer(first(fc.features), radius)
    buffered_geom = buffer(first(fc.features).geometry, radius)

    @test buffered_fc isa FeatureCollection
    @test buffered_feat isa Feature
    @test buffered_geom isa Union{Polygon, MultiPolygon}
    @test !isnothing(SimpleSDMPolygons.GI.crs(buffered_geom))

    ext_orig = SimpleSDMPolygons.GI.extent(first(fc.features).geometry)
    ext_buf = SimpleSDMPolygons.GI.extent(buffered_geom)
    @test ext_buf.X[1] < ext_orig.X[1] && ext_buf.X[2] > ext_orig.X[2]
    @test ext_buf.Y[1] < ext_orig.Y[1] && ext_buf.Y[2] > ext_orig.Y[2]
end

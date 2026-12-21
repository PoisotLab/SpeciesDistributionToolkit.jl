"""
    buffer(geom::T, radius::F; tolerance::Float64=0.0) where {T <: AbstractGeometry, F <: AbstractFloat}

Applies a buffer (in _degrees_) to any linear geometry. The use-case for this is to grab a linear object, usually a river from `OpenStreetMap`, and turn it into a buffered polygon.

Optionally, when `tolerance` is larger than `0.0` (the default), the returned buffered polygon will be simplified.
"""
function buffer(geom::T, radius::F; tolerance::Float64=0.0) where {T <: AbstractGeometry, F <: AbstractFloat}
    buffered_geom = AG.buffer(geom.geometry, radius)
    target_crs = AG.importEPSG(4326)
    _add_crs(buffered_geom, target_crs)
    buffered = if AG.getgeomtype(buffered_geom) == AG.wkbMultiPolygon
        MultiPolygon(buffered_geom)
    else
        Polygon(buffered_geom)
    end
    if iszero(tolerance)
        return buffered
    else
        return simplify(buffered; tolerance=tolerance)
    end
end

"""
    buffer(feat::Feature, radius::F; kwargs...) where {F <: AbstractFloat}

Applies the `buffer` operation to the geometry within a `Feature`, and keeps the properties.
"""
function buffer(feat::Feature, radius::F; kwargs...) where {F <: AbstractFloat}
    return Feature(
        buffer(feat.geometry, radius; kwargs...),
        feat.properties,
    )
end

"""
    buffer(collec::FeatureCollection, radius::F; kwargs...) where {F <: AbstractFloat}

Applies the `buffer` operations to all features within a `FeatureCollection` and keeps the properties.
"""
function buffer(collec::FeatureCollection, radius::F; kwargs...) where {F <: AbstractFloat}
    return FeatureCollection(buffer.(collec.features, radius; kwargs...))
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

@testitem "We can simplify while buffering a geometry" begin
    url = "https://nominatim.openstreetmap.org/search?q=Saint+Lawrence+River&format=geojson&polygon_geojson=1&limit=1"
    headers = ["User-Agent" => "SimpleSDMPolygons-tests/1.0"]
    body = String(take!(SimpleSDMPolygons.Downloads.download(url, IOBuffer(); headers)))
    geom = first(SimpleSDMPolygons._polygonize(SimpleSDMPolygons.GJ.read(body)).features).geometry

    buf_raw = buffer(geom, 0.01)
    buf_simp = buffer(geom, 0.01; tolerance=1e-2)

    @test buf_simp isa Union{Polygon, MultiPolygon}
    @test !isnothing(SimpleSDMPolygons.GI.crs(buf_simp))
    @test SimpleSDMPolygons.GI.npoint(buf_simp) < SimpleSDMPolygons.GI.npoint(buf_raw)
end

@testitem "We can simplify while buffering a Feature" begin
    url = "https://nominatim.openstreetmap.org/search?q=Saint+Lawrence+River&format=geojson&polygon_geojson=1&limit=1"
    headers = ["User-Agent" => "SimpleSDMPolygons-tests/1.0"]
    body = String(take!(SimpleSDMPolygons.Downloads.download(url, IOBuffer(); headers)))
    feat = first(SimpleSDMPolygons._polygonize(SimpleSDMPolygons.GJ.read(body)).features)

    buf_raw = buffer(feat, 0.01)
    buf_simp = buffer(feat, 0.01; tolerance=1e-2)

    @test buf_simp isa Feature
    @test buf_simp.properties == feat.properties
    @test !isnothing(SimpleSDMPolygons.GI.crs(buf_simp.geometry))
    @test SimpleSDMPolygons.GI.npoint(buf_simp.geometry) < SimpleSDMPolygons.GI.npoint(buf_raw.geometry)
end

@testitem "We can simplify while buffering a FeatureCollection" begin
    url = "https://nominatim.openstreetmap.org/search?q=Saint+Lawrence+River&format=geojson&polygon_geojson=1&limit=1"
    headers = ["User-Agent" => "SimpleSDMPolygons-tests/1.0"]
    body = String(take!(SimpleSDMPolygons.Downloads.download(url, IOBuffer(); headers)))
    fc = SimpleSDMPolygons._polygonize(SimpleSDMPolygons.GJ.read(body))

    buf_raw = buffer(fc, 0.01)
    buf_simp = buffer(fc, 0.01; tolerance=1e-2)

    @test buf_simp isa FeatureCollection
    @test !isnothing(SimpleSDMPolygons.GI.crs(first(buf_simp.features).geometry))
    @test sum(f -> SimpleSDMPolygons.GI.npoint(f.geometry), buf_simp.features) < sum(f -> SimpleSDMPolygons.GI.npoint(f.geometry), buf_raw.features)
end

const GeoBoundariesDatasets = Union{
    Countries
}

SimpleSDMDatasets.provides(::Type{GeoBoundaries}, ::Type{T}) where {T<:GeoBoundariesDatasets} = true
SimpleSDMDatasets.downloadtype(::PolygonData{GeoBoundaries, Countries}) = _File
SimpleSDMDatasets.filetype(::PolygonData{GeoBoundaries, Countries}) = _GeoJSON
root(::PolygonData{GeoBoundaries, Countries}) = "https://www.geoboundaries.org/api/current/gbOpen/"

levels(::PolygonData{GeoBoundaries, Countries}) = (0,1,2,3,4,5)

function _geo_boundaries_resource(gbc::PolygonData{GeoBoundaries, Countries}; country::String="CAN", level::Int=0, simplified::Bool=false)
    if length(country) != 3
        throw(ArgumentError("The country must be given as a three-letters ISO code"))
    end
    if !(level in levels(gbc))
        throw(ArgumentError("The level must be 0-5"))
    end
    uri = root(gbc) * "$(country)/ADM$(level)/"
    f = tempname()
    try
        Downloads.download(uri, f)
    catch err
        throw(err)
    else
        data = JSON.parsefile(f)
        if simplified
            return data["simplifiedGeometryGeoJSON"]
        else
            return data["gjDownloadURL"]
        end
    end
end

function source(data::PolygonData{GeoBoundaries, Countries}; country = "CAN", level = 0, simplified=false)
    stem = simplified ? "$(country)_ADM$(level)_simplified.json" : "$(country)_ADM$(level).json"
    return (
        url = _geo_boundaries_resource(data; country=country, level=level, simplified=simplified),
        filename = stem,
        outdir = destination(data)
    )
end

function _fields_to_extract(::PolygonData{GeoBoundaries,Countries})
    return Dict(:shapeName=>"Name")
end

function postprocess(data::PolygonData{GeoBoundaries,T}, res::R; kw...) where {T,R}
    level = haskey(kw, :level) ? kw[:level] : 0
    fields = _fields_to_extract(data)
    return FeatureCollection(map(feat -> Feature(_polygonize(feat.geometry), Dict([v=>feat.properties[k] for (k,v) in fields])), res.features))
end

@testitem "We have correctly implemented traits and metadata" begin
    @test SimpleSDMDatasets.provides(GeoBoundaries, Countries)

    pd = PolygonData(GeoBoundaries, Countries)
    @test SimpleSDMDatasets.downloadtype(pd) == SimpleSDMDatasets._File
    @test SimpleSDMDatasets.filetype(pd) == SimpleSDMDatasets._GeoJSON
    @test SimpleSDMPolygons.root(pd) == "https://www.geoboundaries.org/api/current/gbOpen/"
    @test SimpleSDMPolygons.levels(pd) == (0, 1, 2, 3, 4, 5)
    @test SimpleSDMPolygons._fields_to_extract(pd) == Dict(:shapeName => "Name")
end

@testitem "We can resolve the arguments to their correct filenames" begin
    pd = PolygonData(GeoBoundaries, Countries)

    # Standard geometry
    src_full = SimpleSDMPolygons.source(pd; country="FRA", level=0, simplified=false)
    @test src_full.filename == "FRA_ADM0.json"
    @test startswith(src_full.url, "http")
    @test endswith(src_full.url, ".geojson")
    @test src_full.outdir == SimpleSDMPolygons.destination(pd)

    # Simplified geometry
    src_simp = SimpleSDMPolygons.source(pd; country="FRA", level=0, simplified=true)
    @test src_simp.filename == "FRA_ADM0_simplified.json"
    @test startswith(src_simp.url, "http")
    @test src_simp.url != src_full.url

    # Default arguments (CAN, level 0, simplified=false)
    src_default = SimpleSDMPolygons.source(pd)
    @test src_default.filename == "CAN_ADM0.json"
end

@testitem "We can catch the right errors from GeoBoundaries" begin
    pd = PolygonData(GeoBoundaries, Countries)

    # Invalid country code should fail before download
    @test_throws Exception SimpleSDMPolygons._geo_boundaries_resource(pd, "INVALID_ISO", 0, false)

    # Invalid administrative level should fail
    @test_throws Exception SimpleSDMPolygons._geo_boundaries_resource(pd, "FRA", 99, false)
end

@testitem "We can extrac the right fields from GeoBoundaries" begin
    pd = PolygonData(GeoBoundaries, Countries)

    # Mock a minimal GeoJSON FeatureCollection-like structure
    mock_geom = (type = "Polygon", coordinates = [[[0.0, 0.0], [1.0, 0.0], [1.0, 1.0], [0.0, 0.0]]])
    mock_feat = (geometry = mock_geom, properties = Dict(:shapeName => "France", :otherProp => 123))
    mock_res = (features = [mock_feat],)

    fc = SimpleSDMPolygons.postprocess(pd, mock_res; level=0)
    @test fc isa FeatureCollection
    @test length(fc.features) == 1
    @test haskey(fc.features[1].properties, "Name")
    @test fc.features[1].properties["Name"] == "France"
    @test !haskey(fc.features[1].properties, :otherProp)
end

@testitem "We can get ADM0 data from GeoBoundaries" begin
    p = getpolygon(PolygonData(GeoBoundaries, Countries); country="FRA", level=0, simplified=true)
    @test p isa FeatureCollection
    @test !isempty(p)
    @test haskey(p[1].properties, "Name")
    @test p[1].properties["Name"] == "France"
end

@testitem "We can get ADM1 data from GeoBoundaries" begin
    p = getpolygon(PolygonData(GeoBoundaries, Countries); country="CAN", level=1, simplified=true)
    @test p isa FeatureCollection
    @test length(p) == 13 # 10 provinces + 3 territories
    @test all(feat -> haskey(feat.properties, "Name"), p)
end

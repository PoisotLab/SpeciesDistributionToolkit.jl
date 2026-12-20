"""
    AbstractGeometry
"""
abstract type AbstractGeometry end

"""
    Polygon
"""
struct Polygon <: AbstractGeometry
    geometry::AG.IGeometry{AG.wkbPolygon}
end
GI.isgeometry(::Polygon)::Bool = true
GI.geomtrait(::Polygon) = GI.PolygonTrait()
GI.ngeom(::GI.PolygonTrait, geom::Polygon)::Integer = GI.ngeom(geom.geometry)
GI.getgeom(::GI.PolygonTrait, geom::Polygon, i) = GI.getgeom(geom.geometry, i)
GI.crs(::GI.PolygonTrait, geom::Polygon) = GI.crs(geom.geometry)
GI.extent(::GI.PolygonTrait, geom::Polygon)::GI.Extents.Extent = GI.extent(geom.geometry)

Polygon(coords::Vector{<:Tuple{<:Real, <:Real}}) = Polygon(coords...)
function Polygon(coords::Tuple{<:Real, <:Real}...)
    target_crs = AG.importEPSG(4326)
    if coords[begin] != coords[end]
        return Polygon(_add_crs(AG.createpolygon([coords..., coords[begin]]), target_crs))
    else
        return Polygon(_add_crs(AG.createpolygon([coords..., coords[begin]]), target_crs))
    end
end

"""
    MultiPolygon
"""
struct MultiPolygon <: AbstractGeometry
    geometry::AG.IGeometry{AG.wkbMultiPolygon}
end
Base.show(io::IO, mp::MultiPolygon) =
    print(io, "MultiPolygon with $(GI.ngeom(mp.geometry)) subpolygons")
GI.isgeometry(::MultiPolygon)::Bool = true
GI.geomtrait(::MultiPolygon) = GI.MultiPolygonTrait()
GI.ngeom(::GI.MultiPolygonTrait, geom::MultiPolygon)::Integer = GI.ngeom(geom.geometry)
GI.getgeom(::GI.MultiPolygonTrait, geom::MultiPolygon, i) = GI.getgeom(geom.geometry, i)
GI.crs(::GI.MultiPolygonTrait, geom::MultiPolygon) = GI.crs(geom.geometry)
GI.extent(::GI.MultiPolygonTrait, geom::MultiPolygon)::GI.Extents.Extent =
    GI.extent(geom.geometry)

const POLY_AND_MP = Union{Polygon, MultiPolygon}


"""
    Line
"""
struct Line <: AbstractGeometry
    geometry::AG.IGeometry{AG.wkbLineString}
end

# GeoInterface trait implementation for LineString
GI.isgeometry(::Line)::Bool = true
GI.geomtrait(::Line) = GI.LineStringTrait()
GI.ngeom(::GI.LineStringTrait, geom::Line)::Integer = GI.ngeom(geom.geometry)
GI.getgeom(::GI.LineStringTrait, geom::Line, i) = GI.getgeom(geom.geometry, i)
GI.crs(::GI.LineStringTrait, geom::Line) = GI.crs(geom.geometry)
GI.extent(::GI.LineStringTrait, geom::Line)::GI.Extents.Extent = GI.extent(geom.geometry)

function Line(coords::Vector{<:Tuple{<:Real, <:Real}})
    target_crs = AG.importEPSG(4326)
    return Line(_add_crs(AG.createlinestring(coords), target_crs))
end

Line(coords::Tuple{<:Real, <:Real}...) = Line(collect(coords))


"""
    MultiLine
"""
struct MultiLine <: AbstractGeometry
    geometry::AG.IGeometry{AG.wkbMultiLineString}
end

# GeoInterface trait implementation for MultiLineString
GI.isgeometry(::MultiLine)::Bool = true
GI.geomtrait(::MultiLine) = GI.MultiLineStringTrait()
GI.ngeom(::GI.MultiLineStringTrait, geom::MultiLine)::Integer = GI.ngeom(geom.geometry)
GI.getgeom(::GI.MultiLineStringTrait, geom::MultiLine, i) = GI.getgeom(geom.geometry, i)
GI.crs(::GI.MultiLineStringTrait, geom::MultiLine) = GI.crs(geom.geometry)
GI.extent(::GI.MultiLineStringTrait, geom::MultiLine)::GI.Extents.Extent = GI.extent(geom.geometry)

function MultiLine(lines::Vector{<:Vector{<:Tuple{<:Real, <:Real}}})
    target_crs = AG.importEPSG(4326)
    return MultiLine(_add_crs(AG.createmultilinestring(lines), target_crs))
end
MultiLine(lines::Vector{<:Tuple{<:Real, <:Real}}...) = MultiLine(collect(lines))
MultiLine(lines::Line...) = MultiLine(collect(lines))
function MultiLine(lines::Vector{Line})
    target_crs = AG.importEPSG(4326)
    coords = [GI.coordinates(l.geometry) for l in lines]
    return MultiLine(_add_crs(AG.createmultilinestring(coords), target_crs))
end

"""
    Feature
"""
struct Feature{T <: Union{Polygon, MultiPolygon, Line, MultiLine}} <: AbstractGeometry
    geometry::T
    properties::Dict
end
Base.show(io::IO, feat::Feature{T}) where {T} = begin
    feat_str = "$T Feature"
    props = [(k, v) for (k, v) in feat.properties]
    if length(feat.properties) > 0
        for p in props[1:(end - 1)]
            feat_str = feat_str * "\n├ $(p[1]) => $(p[2])"
        end
        feat_str = feat_str * "\n└ $(props[end][1]) => $(props[end][2])"
    end
    print(io, feat_str)
end
GI.isgeometry(::GI.FeatureTrait)::Bool = true
GI.geomtrait(::Feature) = GI.FeatureTrait()
GI.ngeom(::GI.FeatureTrait, geom::Feature)::Integer = GI.ngeom(geom.geometry)
GI.getgeom(::GI.FeatureTrait, geom::Feature, i) = GI.getgeom(geom.geometry, i)
GI.crs(::GI.FeatureTrait, geom::Feature) = GI.crs(geom.geometry)
GI.extent(::GI.FeatureTrait, geom::Feature)::GI.Extents.Extent =
    GI.extent(geom.geometry)

Base.getproperty(feat::Feature, propname::String) =
    haskey(feat.properties, propname) ? feat.properties[propname] : nothing

getname(feat::Feature) = getproperty(feat, "Name")

"""
    FeatureCollection
"""
struct FeatureCollection{T} <: AbstractGeometry
    features::Vector{T}
end
FeatureCollection(f::Feature) = FeatureCollection([f])

GI.isgeometry(::GI.FeatureCollectionTrait)::Bool = true
GI.geomtrait(::FeatureCollection) = GI.FeatureCollectionTrait()
GI.ngeom(::GI.FeatureCollectionTrait, geom::FeatureCollection)::Integer =
    length(geom.features)
GI.getgeom(::GI.FeatureCollectionTrait, geom::FeatureCollection, i) = geom.features[i]
GI.crs(::GI.FeatureCollectionTrait, geom::FeatureCollection) = GI.crs(first(geom.features))
GI.extent(::GI.FeatureCollectionTrait, geom::FeatureCollection)::GI.Extents.Extent =
    reduce(GI.Extents.union, [GI.extent(f) for f in geom.features])

Base.show(io::IO, fc::FeatureCollection) = print(
    io,
    "FeatureCollection with $(length(fc)) features, each with $(length(first(fc.features).properties)) properties",
)
Base.vcat(fcs::FeatureCollection...) =
    FeatureCollection(vcat([fc.features for fc in fcs]...))

Base.length(fc::FeatureCollection) = length(fc.features)
Base.firstindex(::FeatureCollection) = 1
Base.lastindex(fc::FeatureCollection) = length(fc)
Base.eachindex(fc::FeatureCollection) = eachindex(fc.features)
Base.iterate(fc::FeatureCollection) = iterate(fc.features)
Base.iterate(fc::FeatureCollection, i) = iterate(fc.features, i)

getname(fc::FeatureCollection) = getname.(fc.features)

"""
    uniqueproperties(fc::FeatureCollection)

Shows the properties that are contained within a given `FeatureCollection`. The properties are returned as a dictionary that maps the property to all its possible values. The features that match a given property/value pair can be selected with `fc[key => value]`. If one of the properties is _exactly_ `"Name"`, then the features can be queried directly with `fc[value]`.
"""
function uniqueproperties(fc::FeatureCollection)
    propkeys = collect(keys(fc[1].properties))
    return Dict([k => unique([f.properties[k] for f in fc]) for k in propkeys])
end

Base.getindex(fc::FeatureCollection, i) = getindex(fc.features, i)
Base.getindex(fc::FeatureCollection, str::String) = begin
    names = getname.(fc)
    idx = findfirst(isequal(str), names)
    isnothing(idx) && return nothing
    return fc[idx]
end
Base.getindex(fc::FeatureCollection, pr::Pair) = begin
    vals = getproperty.(fc.features, pr[1])
    idx = findall(isequal(pr[2]), vals)
    isempty(idx) && return nothing
    FeatureCollection(fc[idx])
end

# --------------------------------------------------------------
# boundingbox
# --------------------------------------------------------------

_padbbox(l, r, b, t, p) = (left = l - p, right = r + p, bottom = b - p, top = t + p)

function boundingbox(p::Union{Polygon, MultiPolygon}; padding = 0.0)
    (l, r), (b, t) = GI.extent(p)
    return _padbbox(l, r, b, t, padding)
end

function boundingbox(f::Feature; padding = 0.0)
    (l, r), (b, t) = GI.extent(f.geometry)
    return _padbbox(l, r, b, t, padding)
end

function boundingbox(fc::FeatureCollection; padding = 0.0)
    bboxs = map(boundingbox, fc)
    l, r = minimum([b.left for b in bboxs]), maximum([b.right for b in bboxs])
    b, t = minimum([b.bottom for b in bboxs]), maximum([b.top for b in bboxs])
    return _padbbox(l, r, b, t, padding)
end

# This is (somehow) that most straightforward way to take an ArchGDAL geometry without an associated CRS and add one to it. Don't ask.
function _add_crs(geom::AG.IGeometry, target_crs)
    source_crs = isnothing(GI.crs(geom)) ? AG.importEPSG(4326) : AG.importCRS(GI.crs(geom))
    AG.createcoordtrans(source_crs, target_crs) do transform
        return AG.transform!(geom, transform)
    end
end

# --------------------------------------------------------------
# Handle conversion from GeoJSON
# --------------------------------------------------------------
function _polygonize(mp::GJ.MultiPolygon)
    agdal_mp = AG.createmultipolygon(GI.coordinates(mp))
    target_crs = AG.importEPSG(4326)
    _add_crs(agdal_mp, target_crs)
    return MultiPolygon(agdal_mp)
end

function _polygonize(poly::GJ.Polygon)
    agdal_poly = AG.createpolygon(GI.coordinates(poly))
    target_crs = AG.importEPSG(4326)
    _add_crs(agdal_poly, target_crs)
    return Polygon(agdal_poly)
end

function _polygonize(line::GJ.LineString)
    agdal_line = AG.createlinestring(GI.coordinates(line))
    target_crs = AG.importEPSG(4326)
    _add_crs(agdal_line, target_crs)
    return Line(agdal_line)
end

function _polygonize(mline::GJ.MultiLineString)
    agdal_mline = AG.createmultilinestring(GI.coordinates(mline))
    target_crs = AG.importEPSG(4326)
    _add_crs(agdal_mline, target_crs)
    return MultiLine(agdal_mline)
end

function _polygonize(feat::GJ.Feature)
    return Feature(
        _polygonize(GJ.geometry(feat)),
        GJ.properties(feat),
    )
end

function _polygonize(collec::GJ.FeatureCollection)
    return FeatureCollection(_polygonize.(GJ.features(collec)))
end

# ----------------- TESTS
@testitem "We can define MultiLine" begin
    coords1 = [(0.0, 0.0), (1.0, 1.0)]
    coords2 = [(2.0, 2.0), (3.0, 1.0), (4.0, 3.0)]

    l1 = Line(coords1)
    l2 = Line(coords2)

    # Constructors
    ml_vec_coords = MultiLine([coords1, coords2])
    ml_varargs_coords = MultiLine(coords1, coords2)
    ml_vec_lines = MultiLine([l1, l2])
    ml_varargs_lines = MultiLine(l1, l2)
    ml_single_line = MultiLine(l1)

    for ml in (ml_vec_coords, ml_varargs_coords, ml_vec_lines, ml_varargs_lines)
        @test ml isa SimpleSDMPolygons.AbstractGeometry
        @test SimpleSDMPolygons.GI.isgeometry(ml) == true
        @test SimpleSDMPolygons.GI.geomtrait(ml) == SimpleSDMPolygons.GI.MultiLineStringTrait()
        @test SimpleSDMPolygons.GI.ngeom(ml) == 2
        @test !isnothing(SimpleSDMPolygons.GI.crs(ml))
        @test SimpleSDMPolygons.GI.extent(ml) == SimpleSDMPolygons.GI.Extents.Extent(X=(0.0, 4.0), Y=(0.0, 3.0))
    end

    # Single Line constructor
    @test ml_single_line isa MultiLine
    @test SimpleSDMPolygons.GI.ngeom(ml_single_line) == 1
    @test SimpleSDMPolygons.GI.extent(ml_single_line) == SimpleSDMPolygons.GI.extent(l1)
end

@testitem "We can define Line" begin
    coords_vec = [(0.0, 0.0), (1.0, 1.0), (2.0, 0.0)]
    l1 = Line(coords_vec)
    l2 = Line((0.0, 0.0), (1.0, 1.0), (2.0, 0.0))

    @test l1 isa SimpleSDMPolygons.AbstractGeometry
    @test l2 isa SimpleSDMPolygons.AbstractGeometry

    # GeoInterface traits
    @test SimpleSDMPolygons.GI.isgeometry(l1) == true
    @test SimpleSDMPolygons.GI.geomtrait(l1) == SimpleSDMPolygons.GI.LineStringTrait()
    @test SimpleSDMPolygons.GI.ngeom(l1) == 3
    @test SimpleSDMPolygons.GI.getgeom(l1, 1) isa Any
    @test SimpleSDMPolygons.GI.extent(l1) == SimpleSDMPolygons.GI.Extents.Extent(X=(0.0, 2.0), Y=(0.0, 1.0))

    # CRS check (EPSG:4326)
    @test !isnothing(SimpleSDMPolygons.GI.crs(l1))

    # Both constructors produce equivalent geometries
    @test SimpleSDMPolygons.GI.ngeom(l1) == SimpleSDMPolygons.GI.ngeom(l2)
    @test SimpleSDMPolygons.GI.extent(l1) == SimpleSDMPolygons.GI.extent(l2)
end

@testitem "We can _polygonize Line and MultiLine data" begin
    # LineString
    gj_line = SimpleSDMPolygons.GJ.read("""{"type":"LineString","coordinates":[[0.0,0.0],[1.0,1.0],[2.0,0.0]]}""")
    line = SimpleSDMPolygons._polygonize(gj_line)

    @test line isa Line
    @test SimpleSDMPolygons.GI.geomtrait(line) == SimpleSDMPolygons.GI.LineStringTrait()
    @test SimpleSDMPolygons.GI.ngeom(line) == 3
    @test SimpleSDMPolygons.GI.extent(line) == SimpleSDMPolygons.GI.Extents.Extent(X=(0.0, 2.0), Y=(0.0, 1.0))
    @test !isnothing(SimpleSDMPolygons.GI.crs(line))

    # MultiLineString
    gj_mline = SimpleSDMPolygons.GJ.read("""{"type":"MultiLineString","coordinates":[[[0.0,0.0],[1.0,1.0]],[[2.0,2.0],[3.0,1.0],[4.0,3.0]]]}""")
    mline = SimpleSDMPolygons._polygonize(gj_mline)

    @test mline isa MultiLine
    @test SimpleSDMPolygons.GI.geomtrait(mline) == SimpleSDMPolygons.GI.MultiLineStringTrait()
    @test SimpleSDMPolygons.GI.ngeom(mline) == 2
    @test SimpleSDMPolygons.GI.extent(mline) == SimpleSDMPolygons.GI.Extents.Extent(X=(0.0, 4.0), Y=(0.0, 3.0))
    @test !isnothing(SimpleSDMPolygons.GI.crs(mline))

    # Feature wrapping LineString
    gj_feat = SimpleSDMPolygons.GJ.read("""
    {
        "type": "Feature",
        "geometry": {"type":"LineString","coordinates":[[0.0,0.0],[1.0,1.0]]},
        "properties": {"name": "trail"}
    }
    """)
    feat = SimpleSDMPolygons._polygonize(gj_feat)

    @test feat isa Feature
    @test feat.geometry isa Line # adjust field name if different in your Feature struct

    # FeatureCollection mixing LineString and MultiLineString
    gj_fc = SimpleSDMPolygons.GJ.read("""
    {
        "type": "FeatureCollection",
        "features": [
            {
                "type": "Feature",
                "geometry": {"type":"LineString","coordinates":[[0.0,0.0],[1.0,1.0]]},
                "properties": {"id": 1}
            },
            {
                "type": "Feature",
                "geometry": {"type":"MultiLineString","coordinates":[[[0.0,0.0],[1.0,1.0]],[[2.0,2.0],[3.0,3.0]]]},
                "properties": {"id": 2}
            }
        ]
    }
    """)
    fc = SimpleSDMPolygons._polygonize(gj_fc)

    @test fc isa FeatureCollection
    @test SimpleSDMPolygons.GI.ngeom(fc) == 2
    @test length(fc) == 2
end

@testitem "We can fetch and polygonize Rivière Rigaud (MultiLine) from OpenStreetMap" begin
    url = "https://nominatim.openstreetmap.org/search?q=Rivi%C3%A8re+Rigaud&format=geojson&polygon_geojson=1&limit=1"
    io = IOBuffer()
    SimpleSDMPolygons.Downloads.download(url, io; headers = ["User-Agent" => "SimpleSDMPolygons-tests/1.0"])
    seekstart(io)

    gj_fc = SimpleSDMPolygons.GJ.read(io)
    @test length(gj_fc) >= 1

    fc = SimpleSDMPolygons._polygonize(gj_fc)
    @test fc isa SimpleSDMPolygons.FeatureCollection
    @test length(fc) >= 1
    @test fc[1].geometry isa Union{SimpleSDMPolygons.Line, SimpleSDMPolygons.MultiLine}
    @test !isnothing(SimpleSDMPolygons.GI.crs(fc))
end

@testitem "We can fetch and polygonize Rue Jean Talon (Line) from OpenStreetMap" begin
    url = "https://nominatim.openstreetmap.org/search?q=Rue+Jean+Talon&format=geojson&polygon_geojson=1&limit=1"
    io = IOBuffer()
    SimpleSDMPolygons.Downloads.download(url, io; headers = ["User-Agent" => "SimpleSDMPolygons-tests/1.0"])
    seekstart(io)

    gj_fc = SimpleSDMPolygons.GJ.read(io)
    @test length(gj_fc) >= 1

    fc = SimpleSDMPolygons._polygonize(gj_fc)
    @test fc isa SimpleSDMPolygons.FeatureCollection
    @test length(fc) >= 1
    @test fc[1].geometry isa Union{SimpleSDMPolygons.Line, SimpleSDMPolygons.MultiLine}
    @test !isnothing(SimpleSDMPolygons.GI.crs(fc))
end

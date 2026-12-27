function _projector(source, target)
    return SimpleSDMLayers.Proj.Transformation(
        source,
        target;
        always_xy = true,
    )
end

"""
    reproject(pol::SimpleSDMPolygons.FeatureCollection, dest::String)

Converts the points in a feature collection to a different destination CRS, defined by its
WKT. The properties of the features are conserved.
"""
function reproject(fc::SimpleSDMPolygons.FeatureCollection, dest::String)
    reprojected_features = [Feature(reproject(ft, dest), ft.properties) for ft in fc.features]
    return FeatureCollection(reprojected_features)
end

"""
    reproject(pol::SimpleSDMPolygons.Feature, dest::String)

Converts the points in a feature to a different destination CRS, defined by its
WKT.
"""
function reproject(ft::SimpleSDMPolygons.Feature, dest::String)
    source = SimpleSDMPolygons.GI.crs(ft).val
    return SpeciesDistributionToolkit._reproject(_projector(source, dest), ft.geometry)
end

"""
    reproject(pol::SimpleSDMPolygons.MultiPolygon, dest::String)

Converts the points in a multipolygon to a different destination CRS, defined by its
WKT.
"""
function reproject(mp::SimpleSDMPolygons.MultiPolygon, dest::String)
    source = SimpleSDMPolygons.GI.crs(mp).val
    return SpeciesDistributionToolkit._reproject(_projector(source, dest), mp)
end

"""
    reproject(pol::SimpleSDMPolygons.Polygon, dest::String)

Converts the points in a polygon to a different destination CRS, defined by its
WKT.
"""
function reproject(p::SimpleSDMPolygons.Polygon, dest::String)
    source = SimpleSDMPolygons.GI.crs(p).val
    return SpeciesDistributionToolkit._reproject(_projector(source, dest), p)
end

"""
    reproject(occ::AbstractOccurrenceCollection, dest::String)

Converts the points in an abstract occurrence collection to a different CRS,
defined by its WKT. Note that this only returns the coordinates, and not the
rest of the occurrence information.
"""
function reproject(occ::AbstractOccurrenceCollection, dest::String)
    source = "+proj=longlat +datum=WGS84 +no_defs"
    target = dest
    return _projector(source, target).(place(occ))
end

"""
    reproject(sdm::AbstractSDM, dest)

Converts the georeferences instances in an SDM to a different CRS, defined by
its WKT. Note that this only returns the coordinates, and not the rest of the
model.
"""
function reproject(sdm::AbstractSDM, dest::String)
    if isgeoreferenced(sdm)
        source = "+proj=longlat +datum=WGS84 +no_defs"
        target = dest
        return _projector(source, target).(sdm.coordinates)
    else
        error("This model has no georeferenced instances and cannot be projected")
    end
end

"""
    reproject(ob, srs::SimpleSDMLayers.AG.ISpatialRef)

A generic method that allows `reproject` to work from the output of the
`projection` method. The first argument can be any variable that supports
reprojection.
"""
function reproject(ob, srs::SimpleSDMLayers.AG.ISpatialRef)
    proj = SimpleSDMLayers.AG.toPROJ4(srs)
    return reproject(ob, proj)
end

"""
    reproject(ob, L::SDMLayer)

A generic method that allows `reproject` to work from a layer. The first argument can be any variable that supports
reprojection.
"""
function reproject(ob, L::SDMLayer)
    return reproject(ob, projection(L))
end

@testitem "We can reproject based on a string" begin
    occ = OccurrencesInterface.__demodata()
    target = "+proj=eqearth"
    out = reproject(occ, target)
    for o in rand(out, 50)
        @test abs(o[1]) >= 1e5
    end
end

@testitem "We can reproject based on the output of projection" begin
    occ = OccurrencesInterface.__demodata()
    l = SDMLayer(rand(10, 10))
    l = interpolate(l, dest="+proj=eqearth")
    target = projection(l)
    out = reproject(occ, target)
    for o in rand(out, 50)
        @test abs(o[1]) >= 1e5
    end
end

@testitem "We can reproject based on the output of projection or a string with same result" begin
    occ = OccurrencesInterface.__demodata()
    l = SDMLayer(rand(10, 10))
    l = interpolate(l, dest="+proj=eqearth")
    target = projection(l)
    out = reproject(occ, target)
    out2 = reproject(occ, "+proj=eqearth")
    for i in rand(eachindex(out), 50)
        @test out[i] == out2[i]
    end
end

@testitem "We can reproject with a layer as second argument" begin
    occ = OccurrencesInterface.__demodata()
    l = interpolate(SDMLayer(rand(10, 10)), dest="+proj=eqearth")
    target = projection(l)
    out = reproject(occ, l)
    for o in rand(out, 50)
        @test abs(o[1]) >= 1e5
    end
end

@testitem "We can reproject based on the output of projection or a layer with same result" begin
    occ = OccurrencesInterface.__demodata()
    l = SDMLayer(rand(10, 10))
    l = interpolate(l, dest="+proj=eqearth")
    target = projection(l)
    out = reproject(occ, l)
    out2 = reproject(occ, target)
    for i in rand(eachindex(out), 50)
        @test out[i] == out2[i]
    end
end

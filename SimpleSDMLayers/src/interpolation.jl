"""
    interpolate!(destination::SDMLayer, source::SDMLayer)

Interpolates the data from the source layer into the destination layer. This is
useful when the two layers have different resolutions, or different projections.
"""
function interpolate!(destination::SDMLayer, source::SDMLayer)
    EL = eastings(source)
    NL = northings(source)
    EI = eastings(destination)
    NI = northings(destination)

    # Functions for projection
    dest, src = SimpleSDMLayers.AG.toPROJ4(projection(destination)), SimpleSDMLayers.AG.toPROJ4(projection(source))
    revprj =
        SimpleSDMLayers.Proj.Transformation(dest, src; always_xy = true)

    Threads.@threads for i in axes(destination, 2)
        dx = EI[i]
        for j in axes(destination, 1)
            dy = NI[j]
            x, y = revprj(dx, dy)
            i1 = findlast(EL .< x)
            i2 = findfirst(EL .> x)
            j1 = findlast(NL .< y)
            j2 = findfirst(NL .> y)
            if !any(isnothing, [i1, i2, j1, j2])
                x1 = EL[i1]
                x2 = EL[i2]
                y1 = NL[j1]
                y2 = NL[j2]
                Q11 = source[j1, i1]
                Q12 = source[j1, i2]
                Q21 = source[j2, i1]
                Q22 = source[j2, i2]
                if !any(isnothing, [Q11, Q12, Q21, Q22])
                    destination[j, i] = SimpleSDMLayers.polynomialinterpolation(
                        x1,
                        x,
                        x2,
                        y1,
                        y,
                        y2,
                        Q11,
                        Q12,
                        Q21,
                        Q22,
                    )
                    SimpleSDMLayers.reveal!(destination, i, j)
                else
                    SimpleSDMLayers.hide!(destination, i, j)
                end
            end
        end
    end
    return destination
end

"""
    _create_destination_layer(source::SDMLayer, dest::String, newsize)

Returns the destination layer in the new destination CRS when the CRS is given
as a string.
"""
function _create_destination_layer(source::SDMLayer, dest::String, newsize)
    return _create_destination_layer(source, _parse_projection_from_string(dest), newsize)
end

"""
    _create_destination_layer(source::SDMLayer, dest, newsize)

Returns the destination layer in the new destination CRS when the CRS is given
as the output of a projection.
"""
function _create_destination_layer(source::SDMLayer, dest, newsize)
    EL = eastings(source)
    NL = northings(source)
    src = SimpleSDMLayers.AG.toPROJ4(projection(source))
    dst = SimpleSDMLayers.AG.toPROJ4(dest)
    prj = SimpleSDMLayers.Proj.Transformation(src, dst; always_xy = true)

    b1 = [prj(EL[1], n) for n in NL]
    b2 = [prj(EL[end], n) for n in NL]
    b3 = [prj(e, NL[1]) for e in EL]
    b4 = [prj(e, NL[end]) for e in EL]
    bands = vcat(b1, b2, b3, b4)

    nx = extrema(first.(bands))
    ny = extrema(last.(bands))

    destination = SDMLayer(zeros(Float32, newsize); crs = dst, x = nx, y = ny)
    nodata!(destination, zero(eltype(destination)))
    return destination
end

"""
    interpolate(layer::SDMLayer; dest="+proj=natearth2", newsize=nothing)

Returns an interpolated version of the later under the new destination CRS
(natearth2 by default), and with optionally a new size of `newsize`. The
destination CRS can be given as a string, or as the output of the `projection`
function.
"""
function interpolate(layer::SDMLayer; dest = "+proj=natearth2", newsize = nothing)
    destination =
        _create_destination_layer(layer, dest, isnothing(newsize) ? size(layer) : newsize)
    interpolate!(destination, layer)
    return destination
end

"""
    interpolate(layer::SDMLayer, dest::String; kwargs...)

Simplified method to call `interpolate` on a projection given directly as a string.
"""
interpolate(layer::SDMLayer, dest::String; kwargs...) = interpolate(layer; dest=dest, kwargs...)

"""
    interpolate(layer::SDMLayer, dest::ISpatialRef; kwargs...)

Simplified method to call `interpolate` on a projection given directly as a spatial reference.
"""
interpolate(layer::SDMLayer, dest::SimpleSDMLayers.AG.ISpatialRef; kwargs...) = interpolate(layer; dest=dest, kwargs...)

"""
    interpolate(layer::SDMLayer, destination::SDMLayer)

Interpolates a layer `target` so that it uses the same grid, crs, etc as
`destination`.
"""
interpolate(layer::SDMLayer, destination::SDMLayer) =
    interpolate!(similar(destination, eltype(layer)), layer)

@testitem "We can interpolate a layer given a new destination crs given as a string" begin
    layer = SimpleSDMLayers.__demodata(; reduced = true)
    dest = interpolate(layer; dest = "+proj=natearth2")
    @test SimpleSDMLayers.AG.toPROJ4(projection(dest)) == SimpleSDMLayers.AG.toPROJ4(SimpleSDMLayers._parse_projection_from_string("+proj=natearth2"))
end

@testitem "We can interpolate a layer given a new destination crs" begin
    layer = SimpleSDMLayers.__demodata(; reduced = true)
    crs = SimpleSDMLayers._parse_projection_from_string("+proj=natearth2")
    dest = interpolate(layer; dest = crs)
    @test SimpleSDMLayers.AG.toPROJ4(projection(dest)) == SimpleSDMLayers.AG.toPROJ4(SimpleSDMLayers._parse_projection_from_string("+proj=natearth2"))
end

@testitem "We can interpolate a layer given a new destination crs without the keyword" begin
    layer = SimpleSDMLayers.__demodata(; reduced = true)
    crs = SimpleSDMLayers._parse_projection_from_string("+proj=natearth2")
    dest = interpolate(layer, crs)
    @test SimpleSDMLayers.AG.toPROJ4(projection(dest)) == SimpleSDMLayers.AG.toPROJ4(SimpleSDMLayers._parse_projection_from_string("+proj=natearth2"))
end

@testitem "We can interpolate a layer with a CRS or a string and it doesn't matter" begin
    layer = SimpleSDMLayers.__demodata(; reduced = true)
    dest_str = "+proj=natearth2 +lon_0=25"
    dest_crs = SimpleSDMLayers._parse_projection_from_string(dest_str)
    D1 = SimpleSDMLayers._create_destination_layer(layer, dest_str, (50, 50))
    D2 = SimpleSDMLayers._create_destination_layer(layer, dest_crs, (50, 50))
    # Same projection
    @test SimpleSDMLayers.AG.toPROJ4(projection(D1)) == SimpleSDMLayers.AG.toPROJ4(projection(D2))
    # Same values
    @test all(D1.grid .== D2.grid)
end

@testitem "We can interpolate a layer given a new destination crs with arguments" begin
    layer = SimpleSDMLayers.__demodata(; reduced = true)
    dest = interpolate(layer; dest = "+proj=natearth2 +lon_0=25")
    @test SimpleSDMLayers.AG.toPROJ4(projection(dest)) == SimpleSDMLayers.AG.toPROJ4(SimpleSDMLayers._parse_projection_from_string("+proj=natearth2 +lon_0=25"))
end

@testitem "We can interpolate a layer with a new size" begin
    layer = SimpleSDMLayers.__demodata(; reduced = true)
    dest = interpolate(layer; newsize = (120, 120))
    @test size(dest) == (120, 120)
end

@testitem "We can interpolate a layer with a new size and a new crs" begin
    layer = SimpleSDMLayers.__demodata(; reduced = true)
    dest = interpolate(layer; newsize = (120, 120), dest = "+proj=natearth")
    @test size(dest) == (120, 120)
    @test SimpleSDMLayers.AG.toPROJ4(projection(dest)) == SimpleSDMLayers.AG.toPROJ4(SimpleSDMLayers._parse_projection_from_string("+proj=natearth"))
end

@testitem "We can interpolate a layer given a new destination crs as an EPSG string" begin
    layer = SimpleSDMLayers.__demodata(; reduced = true)
    dest = interpolate(layer; dest = "EPSG:3857")
    @test SimpleSDMLayers.AG.toPROJ4(projection(dest)) == SimpleSDMLayers.AG.toPROJ4(SimpleSDMLayers._parse_projection_from_string("EPSG:3857"))
end

@testitem "We can interpolate a layer given a new destination crs as an EPSG string without using the keyword" begin
    layer = SimpleSDMLayers.__demodata(; reduced = true)
    dest = interpolate(layer, "EPSG:3857")
    @test SimpleSDMLayers.AG.toPROJ4(projection(dest)) == SimpleSDMLayers.AG.toPROJ4(SimpleSDMLayers._parse_projection_from_string("EPSG:3857"))
end

function polynomialinterpolation(x1, x, x2, y1, y, y2, Q11, Q12, Q21, Q22)
    Q = [Q11; Q12; Q21; Q22]
    corr = (1.0 / ((x2 - x1) * (y2 - y1)))
    X = [x2*y2 -x2*y1 -x1*y2 x1*y1; -y2 y1 y2 -y1; -x2 x2 x1 -x1; 1 -1 -1 1]
    coeff = corr * X * Q
    return coeff[1] + coeff[2] * x + coeff[3] * y + coeff[4] * x * y
end

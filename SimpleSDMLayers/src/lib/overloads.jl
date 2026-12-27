Base.size(layer::SDMLayer) = size(layer.grid)
Base.size(layer::SDMLayer, i) = size(layer.grid, i)
Base.eltype(::SDMLayer{T}) where {T} = T
Base.IndexStyle(::Type{SDMLayer}) = IndexCartesian()
Base.CartesianIndices(layer::SDMLayer) = findall(layer.indices)
Base.count(layer::SDMLayer) = count(layer.indices)
Base.length(layer::SDMLayer) = count(layer)
Base.IteratorSize(::SDMLayer) = Base.HasLength()
Base.IteratorEltype(::SDMLayer) = Base.HasEltype()
Base.keys(layer::SDMLayer) = CartesianIndices(layer)
Base.values(layer::SDMLayer) = layer.grid[layer.indices]
Base.axes(layer::SDMLayer, i...) = axes(layer.grid, i...)

function Base.similar(layer::SDMLayer, el = eltype(layer))
    grd = similar(layer.grid, el)
    idx = copy(layer.indices)
    return SDMLayer(; grid = grd, indices = idx, x = layer.x, y = layer.y, crs = layer.crs)
end

@testitem "We can get a similar layer" begin
    d = SimpleSDMLayers.__demodata(; reduced = true)
    s = similar(d)
    @test eltype(s) == eltype(d)
    t = similar(d, Float64)
    @test eltype(t) == Float64
end

function Base.fill!(layer::SDMLayer{T}, val::T) where {T}
    fill!(layer.grid, val)
    return layer
end

function Base.fill(layer::SDMLayer{T}, val::T) where {T}
    out = similar(layer, T)
    fill!(out, val)
    return out
end

function Base.zeros(layer::SDMLayer, ::Type{T}) where {T}
    out = similar(layer, T)
    fill!(out, zero(T))
    return out
end

function Base.ones(layer::SDMLayer, ::Type{T}) where {T}
    out = similar(layer, T)
    fill!(out, one(T))
    return out
end

Base.zeros(layer::SDMLayer) = ones(layer, eltype(layer))
Base.ones(layer::SDMLayer) = zeros(layer, eltype(layer))

@testitem "We can generate a similar layer" begin
    layer = SimpleSDMLayers.__demodata(; reduced = true)
    sim = similar(layer)
    @test eltype(sim) == eltype(layer)
end

function Base.similar(layer::SDMLayer, ::Type{S}) where {S}
    grd = similar(layer.grid, S)
    idx = copy(layer.indices)
    return SDMLayer(; grid = grd, indices = idx, x = layer.x, y = layer.y, crs = layer.crs)
end

@testitem "We can generate a similar layer of a different type" begin
    layer = SimpleSDMLayers.__demodata(; reduced = true)
    sim = similar(layer, Int32)
    @test eltype(sim) == Int32
end

function Base.show(io::IO, ::MIME"text/plain", layer::SDMLayer)
    info_str = [
        "🗺️  A $(size(layer, 1)) × $(size(layer, 2)) layer with $(count(layer)) $(eltype(layer)) cells",
        "   $(projection(layer))",
    ]
    return print(io, join(info_str, "\n"))
end

function Base.show(io::IO, layer::SDMLayer)
    return print(
        io,
        "🗺️  A $(size(layer, 1)) × $(size(layer, 2)) layer ($(count(layer)) $(eltype(layer)) cells)",
    )
end

function Base.show(io::IO, ::MIME"text/plain", layers::Vector{T}) where {T <: SDMLayer}
    _types = unique(eltype.(layers))
    _cells = unique(count.(layers))
    
    types_str = ""
    cells_str = ""

    if length(_types) == 1
        types_str *= "\n\tall containing $(only(_types)) cells"
    else
        types_str *= "\n\twith types $(join(string.(_types), ", "))"
    end

    if length(_cells) == 1
        cells_str *= "\n\tall with $(only(_cells)) cells"
    else
        cells_str *= "\n\tand with $(join(string.(extrema(_cells)), "-")) cells"
    end
    
    try
        SimpleSDMLayers._layers_are_compatible(layers)
    catch
        print(
            io,
            "🗺️  A stack of $(length(layers)) incompatible layers" * types_str * cells_str
        )
    else
        print(
            io,
            "🗺️  A stack of $(length(layers)) compatible layers" * types_str * cells_str
        )
    end
    return nothing
end

function Base.copy(layer::SDMLayer)
    n = copy(layer.grid)
    i = copy(layer.indices)
    return SDMLayer(
        n;
        indices = i,
        crs = layer.crs,
        x = layer.x,
        y = layer.y,
    )
end

@testitem "We can copy a layer" begin
    layer = SimpleSDMLayers.__demodata()
    copied = copy(layer)
    copied[1, 1] *= 2
    @test layer[1, 1] != copied[1, 1]
end

Base.copy(layers::Vector{<:SDMLayer}) = copy.(layers)

@testitem "We can copy a vector of layers" begin
    layer = SimpleSDMLayers.__demodata()
    layers = [layer, layer, layer]
    copied = copy(layers)
    copied[1][1, 1] *= 2
    @test copied[1][1, 1] != layers[1][1, 1]
    @test layers[1][1, 1] == layer[1, 1]
end

function Base.convert(::Type{SDMLayer{T}}, layer::SDMLayer{N}) where {T, N}
    grd = convert(Matrix{T}, layer.grid)
    return SDMLayer(;
        grid = grd,
        indices = layer.indices,
        x = layer.x,
        y = layer.y,
        crs = layer.crs,
    )
end

"""
    Base.stride(layer::SDMLayer)

Return the stride (the length of half a cell) for a layer. The result is given
as northing, easting stride.
"""
function Base.stride(layer::SDMLayer)
    Δx = (layer.x[2] - layer.x[1]) / (2size(layer, 2))
    Δy = (layer.y[2] - layer.y[1]) / (2size(layer, 1))
    return (Δy, Δx)
end

"""
    Base.stride(layer::SDMLayer)

Return the stride for a single dimension, where 1 is northing and 2 is easting
"""
function Base.stride(layer::SDMLayer, i)
    return Base.stride(layer)[i]
end

function Base.:+(l1::SDMLayer, l2::SDMLayer)
    @assert SimpleSDMLayers._layers_are_compatible(l1, l2)
    r = copy(l1)
    r.grid = l1.grid .+ l2.grid
    r.indices = l1.indices .& l2.indices
    return r
end

function Base.:*(l1::SDMLayer, l2::SDMLayer)
    @assert SimpleSDMLayers._layers_are_compatible(l1, l2)
    r = copy(l1)
    r.grid = l1.grid .* l2.grid
    r.indices = l1.indices .& l2.indices
    return r
end

function Base.:/(l1::SDMLayer, l2::SDMLayer)
    @assert SimpleSDMLayers._layers_are_compatible(l1, l2)
    r = copy(l1)
    r.grid = l1.grid ./ l2.grid
    r.indices = l1.indices .& l2.indices
    return r
end

function Base.:-(l1::SDMLayer, l2::SDMLayer)
    @assert SimpleSDMLayers._layers_are_compatible(l1, l2)
    r = copy(l1)
    r.grid = l1.grid .- l2.grid
    r.indices = l1.indices .& l2.indices
    return r
end

@testitem "We can do + - / * on layers" begin
    l1 = SimpleSDMLayers.__demodata(; reduced = true)
    l2 = SimpleSDMLayers.__demodata(; reduced = true)
    plus = l1 + l2
    minus = l1 - l2
    multiply = l1 * l2
    divide = l1 / l2
    for i in eachindex(plus)
        @test plus[i] == l1[i] + l2[i]
        @test minus[i] == l1[i] - l2[i]
        @test multiply[i] == l1[i] * l2[i]
        @test divide[i] == l1[i] / l2[i]
    end
end

Base.:*(l::SDMLayer, x) = l .* x
Base.:*(x, l::SDMLayer) = x .* l
Base.:+(l::SDMLayer, x) = l .+ x
Base.:+(x, l::SDMLayer) = x .+ l
Base.:-(l::SDMLayer, x) = l .- x
Base.:-(x, l::SDMLayer) = x .- l
Base.:/(l::SDMLayer, x) = l ./ x
Base.:/(x, l::SDMLayer) = x ./ l
Base.:%(l::SDMLayer, x) = l .% x
Base.:%(x, l::SDMLayer) = x .% l
Base.:÷(l::SDMLayer, x) = l .÷ x
Base.:÷(x, l::SDMLayer) = x .÷ l

@testitem "We can multiply a layer and a number" begin
    l1 = SimpleSDMLayers.__demodata(; reduced = true)
    twice = 2l1
    for i in eachindex(twice)
        @test twice[i] == 2l1[i]
    end
end

@testitem "We can divide a layer by a number" begin
    l1 = SimpleSDMLayers.__demodata(; reduced = true)
    half = l1 / 2
    for i in eachindex(half)
        @test half[i] == l1[i] / 2
    end
end

@testitem "We can add a number to a layer" begin
    l1 = SimpleSDMLayers.__demodata(; reduced = true)
    chg = l1 + 1
    for i in eachindex(chg)
        @test chg[i] == l1[i] + 1
    end
end

@testitem "We can substract a number from a layer" begin
    l1 = SimpleSDMLayers.__demodata(; reduced = true)
    chg = l1 - 1
    for i in eachindex(chg)
        @test chg[i] == l1[i] - 1
    end
end

Base.:&(l1::SDMLayer{Bool}, l2::SDMLayer{Bool}) = l1 .& l2
Base.:|(l1::SDMLayer{Bool}, l2::SDMLayer{Bool}) = l1 .| l2
Base.:⊻(l1::SDMLayer{Bool}, l2::SDMLayer{Bool}) = l1 .⊻ l2
Base.:!(l1::SDMLayer{Bool}) = .!l1

function Base.clamp!(
    layer::SDMLayer{T},
    lo::L,
    hi::H,
) where {T <: Number, L <: Number, H <: Number}
    clamp!(layer.grid, lo, hi)
    return layer
end

function Base.clamp(
    layer::SDMLayer{T},
    lo::L,
    hi::H,
) where {T <: Number, L <: Number, H <: Number}
    cp = copy(layer)
    clamp!(cp, lo, hi)
    return cp
end

@testitem "We can clamp a layer" begin
    L = SimpleSDMLayers.__temperature()
    ext = extrema(L)
    clm = (ext[1] + 2, ext[2] - 2)
    @test extrema(clamp(L, clm...)) == clm
    @assert extrema(L) == ext
    clamp!(L, clm...)
    @assert extrema(L) == clm
end

function Base.Matrix(L::Vector{<:SDMLayer})
    reconcile!(L)
    return permutedims(hcat(values.(L)...))
end

@testitem "We can get a matrix from a series of layers" begin
    L = SimpleSDMLayers.__temperature()
    M = Matrix([L for _ in 1:4])
    @test size(M, 2) == length(L)
    @test size(M, 1) == 4
    @test allequal(M[:, 1])
end


"""
    Base.:∩(x::SDMLayer, y::SDMLayer)

Returns a boolean layer where the cells that are both in `x` and `y` are set to
`true`, and all other cells are inactivated.
"""
function Base.:∩(X::SDMLayer, Y::SDMLayer)
    SimpleSDMLayers._layers_are_compatible(X, Y)
    Z = ones(X, Bool)
    Z.indices = X.indices .& Y.indices
    nodata!(Z, false)
    return Z
end

"""
    Base.:∪(x::SDMLayer, y::SDMLayer)

Returns a boolean layer where the cells that are in `x` or `y` are set to
`true`, and all other cells are inactivated.
"""
function Base.:∪(X::SDMLayer, Y::SDMLayer)
    SimpleSDMLayers._layers_are_compatible(X, Y)
    Z = ones(X, Bool)
    Z.indices = X.indices .| Y.indices
    nodata!(Z, false)
    return Z
end

"""
    Base.setdiff(x::SDMLayer, y::SDMLayer)

Returns a boolean layer where the cells that are in `x` but not in `y` are set
to `true`, and all other cells are inactivated.
"""
function Base.setdiff(X::SDMLayer, Y::SDMLayer)
    SimpleSDMLayers._layers_are_compatible(X, Y)
    Z = ones(X, Bool)
    Z.indices = X.indices .& (.! Y.indices)
    nodata!(Z, false)
    return Z
end

@testitem "We can perform set operations on layers" begin
    m = [
        1 1 1 2 2 2;
        2 2 3 3 3 2;
        2 3 3 3 4 4;
        4 4 4 2 2 1
    ]
    
    # Intersect is 3, setdiff are 2 and 4, and union are all except 1
    X = nodata!(SDMLayer(m), x -> x in [1, 2]) # Only has values 3 and 4
    Y = nodata!(SDMLayer(m), x -> x in [1, 4]) # Only has values 2 and 3
    
    # Now we test
    @test (m.==3) == (X ∩ Y).indices
    @test (m.==4) == setdiff(X, Y).indices
    @test (m.==2) == setdiff(Y, X).indices
    @test (m.!=1) == (X ∪ Y).indices
end
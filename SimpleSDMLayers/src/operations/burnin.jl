"""
    burnin!(L::SDMLayer{T}, v::Vector{T})

Replaces the values of `L` by the values in the vector `v`.
"""
function burnin!(L::SDMLayer{T}, v::Vector{T}) where {T}
    @assert length(v) == count(L)
    L.grid[L.indices] .= v
    return L
end

"""
    burnin(L::SDMLayer, v::Vector{T}) where {T}

Writes the value of `v` in a layer similar to `L`, and returns it. It is ASSUMED
(but essentially impossible to check) that the values of `v` are presented in
the correct order. This uses `burnin!` internally.
"""
function burnin(L::SDMLayer, v::Vector{T}) where {T}
    X = similar(L, T)
    burnin!(X, v)
    return X
end

"""
    burnin!(L::SDMLayer{T}, M::SDMLayer{Bool}, v::T) where {T}

Replaces the values of `L` by the value `v` only at positions where the boolean
layer `M` is `true`. If `L` already has a value here, it will be over-written.
Any cell in `L` that receives a value this way will be unmasked.
"""
function burnin!(L::SDMLayer{T}, M::SDMLayer{Bool}, v::T) where {T}
    SimpleSDMLayers._layers_are_compatible(L, M)
    L.grid[nodata(M, false).indices] .= v
    L.indices[nodata(M, false).indices] .= true
    return L
end


"""
    burnin(L::SDMLayer{T}, M::SDMLayer{Bool}, v::T) where {T}

Non-mutating version of `burnin!`, returning a copy of `L`.
"""
function burnin(L::SDMLayer{T}, M::SDMLayer{Bool}, v::T) where {T}
    X = copy(L)
    burnin!(X, M, v)
    return X
end

@testitem "We can burn values in a layer" begin
    m = [
        1 1 1 2 2 2;
        2 2 3 3 3 2;
        2 3 3 3 4 4;
        4 4 4 2 2 1
    ]

    # Intersect is 3, setdiff are 2 and 4, and union are all except 1
    X = nodata!(SDMLayer(m), x -> x in [1, 2]) # Only has values 3 and 4
    Y = nodata!(SDMLayer(m), x -> x in [1, 4]) # Only has values 2 and 3

    O = burnin(X, ones(Int, count(X)))
    @test all(values(O) .== 1)
    @test all(O.indices .== X.indices)

    # Test that we can use the burnin function to turn cells on
    M = setdiff(Y, X)
    F = burnin(X, M, 0)
    @test 0 in values(F)
    @test count(F) == count(X ∪ Y)
end
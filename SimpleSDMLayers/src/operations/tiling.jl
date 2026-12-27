"""
    tiles(layer::SDMLayer, size::Tuple{Int64,Int64})

Splits a layer into a grid of tiles, where the number of tiles alongside each
dimension is given by the `size` argument. The tiles have approximately the same
number of cells (the last row and column may not).
"""
function tiles(layer::SDMLayer, s::Tuple{Int64,Int64}=(5,5))
    # Get the cell limits
    eastings = LinRange(layer.x..., size(layer.grid, 2) + 1)
    northings = LinRange(layer.y..., size(layer.grid, 1) + 1)

    # Get the cell splits
    il = floor.(Int, LinRange(1, size(layer, 2) + 1, s[2] + 1))
    jl = floor.(Int, LinRange(1, size(layer, 1) + 1, s[1] + 1))

    layers = Matrix{typeof(layer)}(undef, s)

    # Split
    for i in Base.OneTo(s[2])
        for j in Base.OneTo(s[1])
            grd = layer.grid[jl[j]:(jl[j+1]-1), il[i]:(il[i+1]-1)]
            idx = layer.indices[jl[j]:(jl[j+1]-1), il[i]:(il[i+1]-1)]
            x = (eastings[il[i]], eastings[il[i+1]])
            y = (northings[jl[j]], northings[jl[j+1]])
            layers[j,i] = SDMLayer(grid=grd, indices=idx, x=x, y=y, crs=layer.crs)
        end
    end

    return layers

end

@testitem "We can split a layer into tiles and they have the correct number of cells" begin
    L = SimpleSDMLayers.__demodata(; reduced=true)
    T = tiles(L, (5, 5))
    for i in eachindex(T)
        @test size(T[i]) == size(L)./5
    end
end

@testitem "We can split a layer into tiles and their bounding boxes are correct" begin
    L = SimpleSDMLayers.__demodata(; reduced=true)
    T = tiles(L, (5, 5))
    # Internally consistent
    @test last(T[1,1].x) == first(T[1,2].x)
    @test last(T[1,1].y) == first(T[2,1].y)
    # Covering the entire initial layer
    @test first(T[1,1].x) == first(L.x)
    @test last(T[end,end].x) == last(L.x)
    @test first(T[1,1].y) == first(L.y)
    @test last(T[end,end].y) == last(L.y)
end
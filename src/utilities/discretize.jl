"""
    discretize(layer, n::Integer)

Returns a layer that has discrete values, ranging from 1 to `n`. This is
different from the `quantize` functions, which ensures that each class has the
same proportion of values.
"""
function discretize(layer, n::Integer)
    categories = rescale(layer, 0.0, 1.0)
    map!(x -> round(x * (n - 1); digits = 0) / (n - 1), categories.grid, categories.grid)
    map!(x -> x * (n - 1) + 1, categories.grid, categories.grid)
    map!(x -> isnan(x) ? zero(eltype(categories.grid)) : x, categories.grid)
    return convert(SDMLayer{Int}, categories)
end

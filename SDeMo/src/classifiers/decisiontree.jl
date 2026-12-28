"""
    DecisionNode

Mutable node structure for a `DecisionTree`. Stores parent and child links,
the split `variable` index, split `value` threshold, node `prediction`,
and `visited` state.
"""
Base.@kwdef mutable struct DecisionNode
    parent::Union{DecisionNode, Nothing} = nothing
    left::Union{DecisionNode, Nothing} = nothing
    right::Union{DecisionNode, Nothing} = nothing
    variable::Int = 0
    value::Float64 = 0.0
    prediction::Float64 = 0.5
    visited::Bool = false
end

function _is_in_node_parent(::Nothing, X)
    return BitVector(ones(Bool, size(X, 2)))
end

function _is_in_node_parent(dn::DecisionNode, X)
    if isnothing(dn.parent)
        return BitVector(ones(Bool, size(X, 2)))
    end
    return_value = zeros(Bool, size(X, 2))
    for i in eachindex(return_value)
        is_left = X[dn.parent.variable, i] < dn.parent.value
        return_value[i] = dn == dn.parent.left ? is_left : !is_left
    end
    return return_value
end

_pool(::Nothing, X) = _is_in_node_parent(nothing, X)

function _pool(dn::DecisionNode, X)::BitVector
    in_parent = _is_in_node_parent(dn, X)
    if isnothing(dn.parent)
        return in_parent
    else
        in_pool = _pool(dn.parent, X)
        return  in_parent .& in_pool
    end
end

function train!(dn::DecisionNode, X, y; kwargs...)
    if dn.visited
        return dn
    end
    dn.visited = true
    current_entropy = SDeMo._entropy(y)
    dn.prediction = mean(y)
    if current_entropy > 0.0
        best_gain = -Inf
        best_split = (0, 0.0)
        found = false
        pl, pr = (0.0, 0.0)
        for vᵢ in axes(X, 1)
            for xᵢ in unique(X[vᵢ, :])
                n_left = 0
                s_left = 0
                for k in axes(X, 2)
                    if X[vᵢ, k] < xᵢ
                        n_left += 1
                        s_left += y[k]
                    end
                end
                n_right = length(y) - n_left
                p_left = n_left / length(y)
                p_right = 1.0 - p_left
                s_right = sum(y) - s_left
                e_left = SDeMo._entropy(s_left / n_left)
                e_right = SDeMo._entropy(s_right / n_right)
                IG = current_entropy - p_left * e_left - p_right * e_right
                if (IG > best_gain) & (IG > 0.0)
                    best_gain = IG
                    best_split = (vᵢ, xᵢ)
                    pl, pr = s_left / n_left, s_right / n_right
                    found = true
                end
            end
        end
        if found
            dn.variable, dn.value = best_split
            # New node
            vl = isone(pl) .| iszero(pl)
            vr = isone(pr) .| iszero(pr)
            dn.left = SDeMo.DecisionNode(; parent = dn, prediction = pl, visited = vl)
            dn.right = SDeMo.DecisionNode(; parent = dn, prediction = pr, visited = vr)
        end
    end
    return dn
end

@testitem "We can train a decision stump" begin
    X, y, C = SDeMo.__demodata()
    stump = DecisionTree()
    # Turn the tree into a stump - a single depth and two nodes
    hyperparameters!(stump, :maxdepth, 1)
    hyperparameters!(stump, :maxnodes, 2)
    # Train the stump
    train!(stump, y, X)
    @test SDeMo.depth(stump) == 1
    # Make a prediction
    ŷ = predict(stump, X)
    @test length(unique(ŷ)) == 2
end

"""
    DecisionTree

Binary decision tree classifier. Adjust maximum leaf count and depth with
`hyperparameters!`.
"""
Base.@kwdef mutable struct DecisionTree <: Classifier
    root::DecisionNode = DecisionNode()
    maxnodes::Int = 12
    maxdepth::Int = 7
end

"""
    hyperparameters(::Type{DecisionTree})

Return the tuple of tunable hyperparameter names for `DecisionTree`.
"""
hyperparameters(::Type{DecisionTree}) = (:maxnodes, :maxdepth)

@testitem "We have hyper-parameters on a DecisionTree" begin
    @test :maxnodes in hyperparameters(DecisionTree)
    @test :maxdepth in hyperparameters(DecisionTree)
end

@testitem "We can operate on the hyper-parameters of a DecisionTree" begin
    D = DecisionTree()
    hyperparameters!(D, :maxnodes, 8)
    @test hyperparameters(D, :maxnodes) == 8
    hyperparameters!(D, :maxdepth, 5)
    @test hyperparameters(D, :maxdepth) == 5
end

"""
    maxnodes!(dt::DecisionTree, n::Integer)

Deprecated. Use `hyperparameters!(dt, :maxnodes, n)` instead.
"""
function maxnodes!(dt::DecisionTree, n::Integer)
    @warn "DEPRECATED - use hyperparameters!(tree, :maxnodes, $(n))"
    dt.maxnodes = Int(n)
    return dt
end

"""
    maxdepth!(dt::DecisionTree, n::Integer)

Deprecated. Use `hyperparameters!(dt, :maxdepth, n)` instead.
"""
function maxdepth!(dt::DecisionTree, n::Integer)
    @warn "DEPRECATED - use hyperparameters!(tree, :maxdepth, $(n))"
    dt.maxdepth = Int(n)
    return dt
end

"""
    maxnodes!(sdm::SDM, n)

Deprecated. Use `hyperparameters!(classifier(sdm), :maxnodes, n)` instead.
"""
function maxnodes!(sdm::SDM, n)
    @warn "DEPRECATED - use hyperparameters!(classifier(sdm), :maxnodes, $(n))"
    if sdm.classifier isa DecisionTree
        maxnodes!(sdm.classifier, n)
    end
    return sdm
end

"""
    maxdepth!(sdm::SDM, n)

Deprecated. Use `hyperparameters!(classifier(sdm), :maxdepth, n)` instead.
"""
function maxdepth!(sdm::SDM, n)
    @warn "DEPRECATED - use hyperparameters!(classifier(sdm), :maxdepth, $(n))"
    if sdm.classifier isa DecisionTree
        maxdepth!(sdm.classifier, n)
    end
    return sdm
end

tips(::Nothing) = nothing
tips(dt::DecisionTree) = tips(dt.root)
function tips(dn::SDeMo.DecisionNode)
    if iszero(dn.variable)
        return [dn]
    else
        return vcat(tips(dn.left), tips(dn.right))
    end
end

depth(dt::DecisionTree) = maximum(depth.(tips(dt))) - 1
depth(dn::DecisionNode) = 1 + depth(dn.parent)
depth(::Nothing) = 0

function merge!(dn::DecisionNode)
    dn.variable = 0
    dn.value = 0
    dn.left = nothing
    dn.right = nothing
    return dn
end

function _entropy(x::T) where {T <: AbstractFloat}
    if (x == 0.0 || x == 1.0)
        return 0.0
    end
    return -(x * log2(x) + (1.0 - x) * log2(1.0 - x))
end
_entropy(x::Vector{Bool}) = _entropy(mean(x))

function twigs(dt::DecisionTree)
    leaves = SDeMo.tips(dt)
    leaf_parents = unique([leaf.parent for leaf in leaves])
    twig_nodes =
        filter(p -> iszero(p.left.variable) & iszero(p.right.variable), leaf_parents)
    return twig_nodes
end

"""
    _information_gain(dn::DecisionNode, X::AbstractMatrix, y::AbstractVector{Bool}) -> Float64

Compute the information gain of the split at `dn` over its active sample pool.
"""
function _information_gain(dn::DecisionNode, X::AbstractMatrix, y::AbstractVector{Bool})
    pool = _pool(dn, X)
    n_pool = count(pool)
    if n_pool == 0
        return 0.0
    end

    n_left = 0
    s_left = 0
    s_total = 0
    var = dn.variable
    val = dn.value

    @inbounds for i in eachindex(pool)
        if pool[i]
            yi = y[i]
            s_total += yi
            if X[var, i] < val
                n_left += 1
                s_left += yi
            end
        end
    end

    n_right = n_pool - n_left
    if n_left == 0 || n_right == 0
        return 0.0
    end

    s_right = s_total - s_left
    e_total = _entropy(s_total / n_pool)
    e_left = _entropy(s_left / n_left)
    e_right = _entropy(s_right / n_right)

    return e_total - (n_left / n_pool) * e_left - (n_right / n_pool) * e_right
end

"""
    _prune!(tree::DecisionTree, X::AbstractMatrix, y::AbstractVector{Bool}) -> DecisionTree

Merge the twig in `tree` with the lowest contribution to information gain.
"""
function _prune!(tree::DecisionTree, X::AbstractMatrix, y::AbstractVector{Bool})
    all_tree_twigs = _twigs(tree)
    if isempty(all_tree_twigs)
        return tree
    end
    worst_info = Inf
    worst_index = 1
    for i in eachindex(all_tree_twigs)
        ef = _information_gain(all_tree_twigs[i], X, y)
        if ef < worst_info
            worst_info = ef
            worst_index = i
        end
    end
    _merge!(all_tree_twigs[worst_index])
    return tree
end

Base.zero(::Type{DecisionTree}) = 0.5

function train!(
    dt::DecisionTree,
    y::Vector{Bool},
    X::Matrix{T};
    kwargs...,
) where {T <: Number}
    root = SDeMo.DecisionNode()
    root.prediction = mean(y)
    dt.root = root
    train!(dt.root, X, y)
    for _ in 1:(dt.maxdepth - 2)
        for tip in SDeMo.tips(dt)
            p = SDeMo._pool(tip, X)
            if !(tip.visited)
                inpool = findall(p)
                train!(tip, X[:, inpool], y[inpool])
            end
        end
    end

    while length(SDeMo.tips(dt)) > dt.maxnodes
        _prune!(dt, X, y)
    end

    return dt
end

function StatsAPI.predict(dt::DecisionTree, x::Vector{T}) where {T <: Number}
    return predict(dt.root, x)
end

function StatsAPI.predict(dn::DecisionNode, x::Vector{T}) where {T <: Number}
    if iszero(dn.variable)
        return dn.prediction
    else
        if x[dn.variable] < dn.value
            return predict(dn.left, x)
        else
            return predict(dn.right, x)
        end
    end
end

function StatsAPI.predict(dt::DecisionTree, X::Matrix{T}) where {T <: Number}
    return vec(mapslices(x -> predict(dt, x), X; dims = 1))
end

@testitem "We can train a decison tree" begin
    X, y, C = SDeMo.__demodata()
    model = SDM(MultivariateTransform{PCA}, DecisionTree, X, y)
    hyperparameters!(classifier(model), :maxdepth, 3)
    train!(model)
    @test model.classifier.maxdepth == 3
    @test SDeMo.depth(model.classifier) <= 3
    @test length(SDeMo.tips(model.classifier)) <= model.classifier.maxnodes
end

@testitem "We can train a decison tree and make a prediction with it" begin
    X, y, C = SDeMo.__demodata()
    model = SDM(MultivariateTransform{PCA}, DecisionTree, X, y)
    hyperparameters!(classifier(model), :maxdepth, 5)
    train!(model)
    @test model.classifier.maxdepth == 5
    pr = predict(model, X)
    @test eltype(pr) == Bool
    @test length(pr) == length(y)
end

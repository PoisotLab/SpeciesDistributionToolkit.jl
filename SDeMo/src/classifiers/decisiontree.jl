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

"""
    _is_in_node_parent(::Nothing, X) -> BitVector
    _is_in_node_parent(dn::DecisionNode, X) -> BitVector

Return a `BitVector` indicating which samples in `X` pass the split condition
from `dn.parent` to reach `dn`.
"""
function _is_in_node_parent(::Nothing, X)
    return trues(size(X, 2))
end

function _is_in_node_parent(dn::DecisionNode, X)
    parent = dn.parent
    if isnothing(parent)
        return trues(size(X, 2))
    end
    n = size(X, 2)
    mask = falses(n)
    var = parent.variable
    val = parent.value
    is_left_child = dn === parent.left
    @inbounds for i in 1:n
        cond = X[var, i] < val
        mask[i] = is_left_child ? cond : !cond
    end
    return mask
end

"""
    _pool(::Nothing, X) -> BitVector
    _pool(dn::DecisionNode, X) -> BitVector

Return a `BitVector` mask of all samples in `X` that reach `dn`.
"""
_pool(::Nothing, X) = _is_in_node_parent(nothing, X)

function _pool(dn::DecisionNode, X)::BitVector
    mask = _is_in_node_parent(dn, X)
    parent = dn.parent
    while !isnothing(parent)
        gp = parent.parent
        if !isnothing(gp)
            var = gp.variable
            val = gp.value
            is_left_child = parent === gp.left
            @inbounds for i in eachindex(mask)
                if mask[i]
                    cond = X[var, i] < val
                    mask[i] = is_left_child ? cond : !cond
                end
            end
        end
        parent = gp
    end
    return mask
end

"""
    _entropy(x::T) where {T <: AbstractFloat}
    _entropy(x::AbstractVector{Bool})

Compute the binary Shannon entropy for a probability `x` or a boolean vector.
"""
function _entropy(x::T) where {T <: AbstractFloat}
    if x <= zero(T) || x >= one(T)
        return zero(T)
    end
    return -(x * log2(x) + (one(T) - x) * log2(one(T) - x))
end

_entropy(x::AbstractVector{Bool}) = _entropy(mean(x))

"""
    _tips(::Nothing) -> Vector{DecisionNode}
    _tips(dt::DecisionTree) -> Vector{DecisionNode}
    _tips(dn::DecisionNode) -> Vector{DecisionNode}

Collect all leaf nodes of a tree or subtree into a single allocated vector.
"""
_tips(::Nothing) = DecisionNode[]
_tips(dt::DecisionTree) = _tips(dt.root)

function _tips(dn::DecisionNode)
    out = DecisionNode[]
    _collect_tips!(out, dn)
    return out
end

"""
    _collect_tips!(out::Vector{DecisionNode}, dn::DecisionNode)

Recursively append leaf nodes under `dn` to `out` without intermediate allocations.
"""
function _collect_tips!(out::Vector{DecisionNode}, dn::DecisionNode)
    if iszero(dn.variable)
        push!(out, dn)
    else
        if !isnothing(dn.left)
            _collect_tips!(out, dn.left)
        end
        if !isnothing(dn.right)
            _collect_tips!(out, dn.right)
        end
    end
    return out
end

"""
    _depth(dt::DecisionTree) -> Int
    _depth(dn::DecisionNode) -> Int
    _depth(::Nothing) -> Int

Compute the depth of a tree or node.
"""
_depth(dt::DecisionTree) = maximum(_depth, _tips(dt)) - 1
_depth(dn::DecisionNode) = isnothing(dn.parent) ? 1 : 1 + _depth(dn.parent)
_depth(::Nothing) = 0

"""
    _merge!(dn::DecisionNode) -> DecisionNode

Collapse `dn` into a leaf node by removing its children and resetting its split.
"""
function _merge!(dn::DecisionNode)
    dn.variable = 0
    dn.value = 0.0
    dn.left = nothing
    dn.right = nothing
    return dn
end

"""
    _twigs(dt::DecisionTree) -> Vector{DecisionNode}

Return all internal nodes whose left and right children are both leaves.
"""
function _twigs(dt::DecisionTree)
    leaves = _tips(dt)
    seen = Set{DecisionNode}()
    twig_nodes = DecisionNode[]
    for leaf in leaves
        p = leaf.parent
        if !isnothing(p) && !(p in seen)
            push!(seen, p)
            if !isnothing(p.left) && !isnothing(p.right) &&
                    iszero(p.left.variable) && iszero(p.right.variable)
                push!(twig_nodes, p)
            end
        end
    end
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

"""
    train!(dn::DecisionNode, X::AbstractMatrix, y::AbstractVector{Bool}; kwargs...) -> DecisionNode

Find the best binary split for `dn` in O(D * N log N) time by sorting each feature
once and scanning incrementally for maximum information gain.
"""
function train!(
        dn::DecisionNode,
        X::AbstractMatrix,
        y::AbstractVector{Bool};
        kwargs...,
    )
    if dn.visited
        return dn
    end
    dn.visited = true

    n_total = length(y)
    if n_total == 0
        return dn
    end

    total_y = count(y)
    p_total = total_y / n_total
    current_entropy = _entropy(p_total)
    dn.prediction = p_total

    if current_entropy > 0.0
        best_gain = -Inf
        best_var = 0
        best_val = 0.0
        best_pl = 0.0
        best_pr = 0.0
        found = false

        order = Vector{Int}(undef, n_total)
        for vᵢ in axes(X, 1)
            col = @view X[vᵢ, :]
            sortperm!(order, col)

            n_left = 0
            s_left = 0

            @inbounds for j in 1:(n_total - 1)
                idx = order[j]
                n_left += 1
                s_left += y[idx]

                next_val = col[order[j + 1]]
                if col[idx] == next_val
                    continue
                end

                n_right = n_total - n_left
                s_right = total_y - s_left

                pl = s_left / n_left
                pr = s_right / n_right
                p_left = n_left / n_total
                p_right = 1.0 - p_left

                ig = current_entropy - p_left * _entropy(pl) - p_right * _entropy(pr)
                if ig > best_gain && ig > 0.0
                    best_gain = ig
                    best_var = vᵢ
                    best_val = next_val
                    best_pl = pl
                    best_pr = pr
                    found = true
                end
            end
        end

        if found
            dn.variable = best_var
            dn.value = best_val
            vl = isone(best_pl) || iszero(best_pl)
            vr = isone(best_pr) || iszero(best_pr)
            dn.left = DecisionNode(; parent = dn, prediction = best_pl, visited = vl)
            dn.right = DecisionNode(; parent = dn, prediction = best_pr, visited = vr)
        end
    end
    return dn
end

"""
    Base.zero(::Type{DecisionTree})

Return the default baseline prediction value (`0.5`) for a `DecisionTree`.
"""
Base.zero(::Type{DecisionTree}) = 0.5

"""
    train!(dt::DecisionTree, y::AbstractVector{Bool}, X::AbstractMatrix{<:Real}; kwargs...) -> DecisionTree

Train a `DecisionTree` on target vector `y` and feature matrix `X` using views
to avoid copying subsets at each node.
"""
function train!(
        dt::DecisionTree,
        y::AbstractVector{Bool},
        X::AbstractMatrix{T};
        kwargs...,
    ) where {T <: Real}
    root = DecisionNode()
    root.prediction = mean(y)
    dt.root = root
    train!(dt.root, X, y)

    for _ in 1:(dt.maxdepth - 2)
        for tip in _tips(dt)
            if !tip.visited
                mask = _pool(tip, X)
                inpool = findall(mask)
                train!(tip, @view(X[:, inpool]), @view(y[inpool]))
            end
        end
    end

    while length(_tips(dt)) > dt.maxnodes
        _prune!(dt, X, y)
    end

    return dt
end

"""
    StatsAPI.predict(dt::DecisionTree, x::AbstractVector{<:Real}) -> Float64
    StatsAPI.predict(dn::DecisionNode, x::AbstractVector{<:Real}) -> Float64
    StatsAPI.predict(dt::DecisionTree, X::AbstractMatrix{<:Real}) -> Vector{Float64}

Predict the probability for a single feature vector `x` or each column of `X`.
"""
function StatsAPI.predict(dt::DecisionTree, x::AbstractVector{<:Real})
    return predict(dt.root, x)
end

function StatsAPI.predict(dn::DecisionNode, x::AbstractVector{<:Real})
    node = dn
    while !iszero(node.variable)
        if x[node.variable] < node.value
            node = node.left
        else
            node = node.right
        end
    end
    return node.prediction
end

function StatsAPI.predict(dt::DecisionTree, X::AbstractMatrix{<:Real})
    n = size(X, 2)
    preds = Vector{Float64}(undef, n)
    @inbounds for i in 1:n
        preds[i] = predict(dt.root, @view X[:, i])
    end
    return preds
end

@testitem "We can train a decision stump" begin
    X, y, C = SDeMo.__demodata()
    stump = DecisionTree()
    hyperparameters!(stump, :maxdepth, 1)
    hyperparameters!(stump, :maxnodes, 2)
    train!(stump, y, X)
    @test SDeMo._depth(stump) == 1
    ŷ = predict(stump, X)
    @test length(unique(ŷ)) == 2
end

@testitem "We can train a decision tree" begin
    X, y, C = SDeMo.__demodata()
    model = SDM(MultivariateTransform{PCA}, DecisionTree, X, y)
    hyperparameters!(classifier(model), :maxdepth, 3)
    train!(model)
    @test model.classifier.maxdepth == 3
    @test SDeMo._depth(model.classifier) <= 3
    @test length(SDeMo._tips(model.classifier)) <= model.classifier.maxnodes
end

@testitem "We can train a decision tree and make a prediction with it" begin
    X, y, C = SDeMo.__demodata()
    model = SDM(MultivariateTransform{PCA}, DecisionTree, X, y)
    hyperparameters!(classifier(model), :maxdepth, 5)
    train!(model)
    @test model.classifier.maxdepth == 5
    pr = predict(model, X)
    @test eltype(pr) == Bool
    @test length(pr) == length(y)
end

@testitem "We can predict with an AbstractVector view" begin
    X, y, C = SDeMo.__demodata()
    stump = DecisionTree()
    hyperparameters!(stump, :maxdepth, 1)
    hyperparameters!(stump, :maxnodes, 2)
    train!(stump, y, X)
    p = predict(stump, @view X[:, 1])
    @test p isa Float64
    @test 0.0 <= p <= 1.0
end

@testitem "We can prune a tree to respect maxnodes" begin
    X, y, C = SDeMo.__demodata()
    dt = DecisionTree()
    hyperparameters!(dt, :maxdepth, 6)
    hyperparameters!(dt, :maxnodes, 3)
    train!(dt, y, X)
    @test length(SDeMo._tips(dt)) <= 3
end

@testitem "We have type-stable entropy calculations" begin
    @test SDeMo._entropy(0.0) === 0.0
    @test SDeMo._entropy(1.0) === 0.0
    @test SDeMo._entropy(0.5) ≈ 1.0
    @test SDeMo._entropy(Float32(0.0)) === Float32(0.0)
    @test SDeMo._entropy(Float32(1.0)) === Float32(0.0)
end

@testitem "We can compute information gain on a split" begin
    X = [1.0 2.0 3.0 4.0]
    y = Bool[false, false, true, true]
    root = SDeMo.DecisionNode()
    SDeMo.train!(root, X, y)
    ig = SDeMo._information_gain(root, X, y)
    @test ig ≈ 1.0
end

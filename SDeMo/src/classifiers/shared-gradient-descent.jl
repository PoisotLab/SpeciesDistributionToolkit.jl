"""
    sigmoid(z::T) where {T<:Number}

Compute the logistic sigmoid of `z` with clamping to avoid floating-point
overflow.
"""
sigmoid(z::T) where {T <: Number} = one(T) / (one(T) + exp(-clamp(z, T(-500), T(500))))

"""
    _sigmoid!(store::AbstractVector{<:AbstractFloat}, z::AbstractVector{<:AbstractFloat})

Apply `sigmoid` element-wise to `z` and write the result in-place into `store`.
"""
function _sigmoid!(
        store::AbstractVector{<:AbstractFloat},
        z::AbstractVector{<:AbstractFloat},
    )
    @inbounds for i in eachindex(store, z)
        store[i] = sigmoid(z[i])
    end
    return store
end

"""
    _bce_loss(p::AbstractVector{<:AbstractFloat}, y::AbstractVector{Bool})

Compute mean binary cross-entropy (BCE) loss between predicted probabilities `p`
and binary labels `y` without heap allocations.
"""
function _bce_loss(
        p::AbstractVector{<:AbstractFloat},
        y::AbstractVector{Bool},
    )
    loss = 0.0
    n = length(y)
    @inbounds for i in Base.OneTo(n)
        pi = clamp(p[i], 1.0e-12, 1.0 - 1.0e-12)
        loss -= y[i] ? log(pi) : log(1.0 - pi)
    end
    return loss / n
end

"""
    _fit_standardizer!(μ::Vector{Float64}, σ::Vector{Float64}, X::AbstractMatrix, train_idx::AbstractVector{Int}=axes(X, 2))

Compute and store feature-wise mean `μ` and safe standard deviation `σ` from
`X[:, train_idx]`, and return the standardized `Float64` matrix for all columns
of `X`.
"""
function _fit_standardizer!(
        μ::Vector{Float64},
        σ::Vector{Float64},
        X::AbstractMatrix,
        train_idx::AbstractVector{Int} = axes(X, 2),
    )
    input_dim, n_samples = size(X)
    resize!(μ, input_dim)
    resize!(σ, input_dim)

    X_std = Matrix{Float64}(undef, input_dim, n_samples)
    @inbounds for i in Base.OneTo(input_dim)
        x_tr = @view X[i, train_idx]
        m = Float64(mean(x_tr))
        s = Float64(std(x_tr))
        s_safe = (isnan(s) || s <= 1.0e-12) ? 1.0 : s

        μ[i] = m
        σ[i] = s_safe

        inv_s = 1.0 / s_safe
        for j in Base.OneTo(n_samples)
            X_std[i, j] = (Float64(X[i, j]) - m) * inv_s
        end
    end
    return X_std
end

"""
    _standardize(μ::Vector{Float64}, σ::Vector{Float64}, X::AbstractMatrix)

Standardize feature matrix `X` using the stored `μ` and `σ` vectors.
"""
function _standardize(
        μ::Vector{Float64},
        σ::Vector{Float64},
        X::AbstractMatrix,
    )
    input_dim, n_samples = size(X)
    X_std = Matrix{Float64}(undef, input_dim, n_samples)
    @inbounds for i in Base.OneTo(input_dim)
        m = μ[i]
        inv_s = 1.0 / σ[i]
        for j in Base.OneTo(n_samples)
            X_std[i, j] = (Float64(X[i, j]) - m) * inv_s
        end
    end
    return X_std
end

@testitem "We can get the correct response for a sigmoid" begin
    @test SDeMo.sigmoid(0.0) == 0.5
    @test isapprox(SDeMo.sigmoid(-1.0e5), 0.0; atol = 1.0e-12)
    @test isapprox(SDeMo.sigmoid(1.0e5), 1.0; atol = 1.0e-12)
end

@testitem "We can compute binary cross-entropy loss" begin
    p = [0.9, 0.1]
    y = [true, false]
    @test SDeMo._bce_loss(p, y) ≈ -log(0.9)
end

@testitem "We can fit and apply a feature standardizer" begin
    X = [1.0 3.0 5.0; 10.0 10.0 10.0]
    μ = Float64[]
    σ = Float64[]
    X_std = SDeMo._fit_standardizer!(μ, σ, X)
    @test μ == [3.0, 10.0]
    @test σ[2] == 1.0
    @test X_std ≈ SDeMo._standardize(μ, σ, X)
end

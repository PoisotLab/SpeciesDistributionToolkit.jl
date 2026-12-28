"""
    sigmoid(z::T) where {T <: Real}

Compute the logistic sigmoid of `z` with clamping to avoid floating-point
overflow. Converts integer inputs to floating-point.
"""
function sigmoid(z::T) where {T <: Real}
    F = float(T)
    zf = F(z)
    # Clamp within the safe exponent range for the floating-point type
    limit = F(500)
    if F === Float32
        limit = F(80)
    elseif F === Float16
        limit = F(10)
    end
    return one(F) / (one(F) + exp(-clamp(zf, -limit, limit)))
end

"""
    relu(z::T) where {T <: Real}

Compute the Rectified Linear Unit (ReLU) activation of `z`, returning
`max(zero(T), z)`.
"""
relu(z::T) where {T <: Real} = max(zero(T), z)

"""
    leaky_relu(z::T) where {T <: Real}

Compute the Leaky ReLU activation of `z`. Returns `z` if `z` is greater than
`zero(T)`, and `0.01 * z` otherwise. Preserves floating-point types and
promotes integers to `Float64`.
"""
function leaky_relu(z::T) where {T <: Real}
    F = float(T)
    zf = F(z)
    return zf > zero(F) ? zf : F(0.01) * zf
end

"""
    swish(z::T) where {T <: Real}

Compute the Swish activation of `z`, defined as `z * sigmoid(z)`.
"""
swish(z::T) where {T <: Real} = z * sigmoid(z)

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

@testitem "We can compute sigmoid values and prevent overflow" begin
    @test SDeMo.sigmoid(0.0) ≈ 0.5
    @test SDeMo.sigmoid(1000.0) ≈ 1.0
    @test SDeMo.sigmoid(-1000.0) < eps()
end

@testitem "We can compute relu values" begin
    @test SDeMo.relu(2.5) == 2.5
    @test SDeMo.relu(0.0) == 0.0
    @test SDeMo.relu(-3.0) == 0.0
end

@testitem "We can compute leaky_relu values" begin
    @test SDeMo.leaky_relu(2.5) == 2.5
    @test SDeMo.leaky_relu(0.0) == 0.0
    @test SDeMo.leaky_relu(-2.0) ≈ -0.02
end

@testitem "We can compute swish values" begin
    @test SDeMo.swish(0.0) == 0.0
    @test SDeMo.swish(1.0) ≈ 1.0 / (1.0 + exp(-1.0))
    @test SDeMo.swish(-1.0) ≈ -1.0 / (1.0 + exp(1.0))
end

@testitem "We can compute sigmoid for Float64, Float32, Float16, and Int" begin
    @test SDeMo.sigmoid(0.0) ≈ 0.5
    @test SDeMo.sigmoid(0.0f0) isa Float32
    @test SDeMo.sigmoid(Float16(0.0)) isa Float16
    @test SDeMo.sigmoid(0) isa Float64
    @test SDeMo.sigmoid(1000.0) ≈ 1.0
    @test SDeMo.sigmoid(-1000.0) < eps()
    @test SDeMo.sigmoid(100.0f0) ≈ 1.0f0
    @test SDeMo.sigmoid(Float16(20.0)) ≈ Float16(1.0)
end

@testitem "We can compute relu while preserving Real types" begin
    @test SDeMo.relu(2.5) === 2.5
    @test SDeMo.relu(-3.0) === 0.0
    @test SDeMo.relu(2.5f0) === 2.5f0
    @test SDeMo.relu(-3) === 0
    @test SDeMo.relu(5) === 5
end

@testitem "We can compute leaky_relu for different Real types" begin
    @test SDeMo.leaky_relu(2.5) === 2.5
    @test SDeMo.leaky_relu(-2.0) ≈ -0.02
    @test SDeMo.leaky_relu(-2.0f0) isa Float32
    @test SDeMo.leaky_relu(-2.0f0) ≈ -0.02f0
    @test SDeMo.leaky_relu(-2) isa Float64
    @test SDeMo.leaky_relu(-2) ≈ -0.02
end

@testitem "We can compute swish for different Real types" begin
    @test SDeMo.swish(0.0) === 0.0
    @test SDeMo.swish(1.0) ≈ 1.0 / (1.0 + exp(-1.0))
    @test SDeMo.swish(1.0f0) isa Float32
    @test SDeMo.swish(1) isa Float64
end

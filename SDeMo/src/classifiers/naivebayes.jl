"""
    NaiveBayes

Gaussian Naive Bayes Classifier.

By default, upon training, the prior probability is set to the prevalence of the
training data.
"""
Base.@kwdef mutable struct NaiveBayes <: Classifier
    μ₊::Vector{Float64} = Float64[]
    σ₊::Vector{Float64} = Float64[]
    μ₋::Vector{Float64} = Float64[]
    σ₋::Vector{Float64} = Float64[]
    prior::Float64 = 0.5
end

"""
    hyperparameters(::Type{NaiveBayes})

Return the tuple of tunable hyperparameter names for `NaiveBayes`.
"""
hyperparameters(::Type{NaiveBayes}) = (:prior,)

"""
    Base.zero(::Type{NaiveBayes})

Return the default threshold value for `NaiveBayes`.
"""
Base.zero(::Type{NaiveBayes}) = 0.5

"""
    _gaussian_pdf(x::Real, μ::Float64, σ::Float64)

Compute the probability density of a Gaussian distribution with mean `μ` and
standard deviation `σ` at `x`.
"""
@inline function _gaussian_pdf(x::Real, μ::Float64, σ::Float64)
    z = (x - μ) / σ
    return exp(-0.5 * z * z) / (σ * sqrt(2π))
end

"""
    train!(nbc::NaiveBayes, y::Vector{Bool}, X::Matrix{T}; prior = nothing, kwargs...) where {T <: Number}

Train a `NaiveBayes` classifier in place using boolean labels `y` and feature
matrix `X` (features as rows, observations as columns).
"""
function train!(
        nbc::NaiveBayes,
        y::Vector{Bool},
        X::Matrix{T};
        prior = nothing,
        kwargs...,
    ) where {T <: Number}
    nbc.prior = isnothing(prior) ? mean(y) : Float64(prior)
    n_features = size(X, 1)

    resize!(nbc.μ₊, n_features)
    resize!(nbc.σ₊, n_features)
    resize!(nbc.μ₋, n_features)
    resize!(nbc.σ₋, n_features)

    X₊ = @view X[:, y]
    X₋ = @view X[:, .!y]

    for i in Base.OneTo(n_features)
        r₊ = @view X₊[i, :]
        r₋ = @view X₋[i, :]
        nbc.μ₊[i] = mean(r₊)
        nbc.σ₊[i] = std(r₊)
        nbc.μ₋[i] = mean(r₋)
        nbc.σ₋[i] = std(r₋)
    end
    return nbc
end

"""
    StatsAPI.predict(nbc::NaiveBayes, x::AbstractVector{T}) where {T <: Number}

Return the predicted presence probability for a single observation vector `x`.
"""
function StatsAPI.predict(nbc::NaiveBayes, x::AbstractVector{T}) where {T <: Number}
    p₊ = 1.0
    p₋ = 1.0
    @inbounds for i in eachindex(x, nbc.μ₊, nbc.σ₊, nbc.μ₋, nbc.σ₋)
        xi = x[i]
        p₊ *= _gaussian_pdf(xi, nbc.μ₊[i], nbc.σ₊[i])
        p₋ *= _gaussian_pdf(xi, nbc.μ₋[i], nbc.σ₋[i])
    end
    num = nbc.prior * p₊
    den = num + (1.0 - nbc.prior) * p₋
    return num / den
end

"""
    StatsAPI.predict(nbc::NaiveBayes, X::Matrix{T}) where {T <: Number}

Return the predicted presence probabilities for all columns of feature matrix
`X`.
"""
function StatsAPI.predict(nbc::NaiveBayes, X::Matrix{T}) where {T <: Number}
    n_obs = size(X, 2)
    out = Vector{Float64}(undef, n_obs)
    @inbounds for j in Base.OneTo(n_obs)
        out[j] = predict(nbc, @view X[:, j])
    end
    return out
end

@testitem "A NaiveBayes has hyper-parameters" begin
    @test hyperparameters(NaiveBayes) == (:prior,)
    @test hyperparameters(NaiveBayes(), :prior) == 0.5
    N = NaiveBayes()
    hyperparameters!(N, :prior, 0.8)
    @test hyperparameters(N, :prior) == 0.8
end

@testitem "We can declare a NBC SDM" begin
    X, y, C = SDeMo.__demodata()
    sdm = SDM(RawData, NaiveBayes, X, y)
    @test threshold(sdm) == 0.5
    @test variables(sdm) == 1:size(X, 1)
end

@testitem "We can train a NBC SDM" begin
    X, y, C = SDeMo.__demodata()
    sdm = SDM(RawData, NaiveBayes, X, y)
    train!(sdm)
    @test threshold(sdm) != 0.5
end

@testitem "We can train a NBC SDM with some indices only" begin
    X, y, C = SDeMo.__demodata()
    sdm = SDM(RawData, NaiveBayes, X, y)
    train!(sdm; training = rand(axes(X, 2), 150))
    @test threshold(sdm) != 0.5
end

@testitem "We can train a NBC SDM without thresholding" begin
    X, y, C = SDeMo.__demodata()
    sdm = SDM(RawData, NaiveBayes, X, y)
    train!(sdm; threshold = false)
    @test threshold(sdm) == 0.5
end

@testitem "We can predict with a NBC SDM" begin
    X, y, C = SDeMo.__demodata()
    sdm = SDM(RawData, NaiveBayes, X, y)
    train!(sdm)
    @test eltype(predict(sdm)) <: Bool
    @test eltype(predict(sdm; threshold = false)) <: Float64
    @test length(predict(sdm, X[:, rand(axes(X, 2), 100)])) == 100
end

@testitem "We can get the confusion matrix of a trained NBC SDM" begin
    X, y, C = SDeMo.__demodata()
    sdm = SDM(RawData, NaiveBayes, X, y)
    train!(sdm)
    cm = ConfusionMatrix(sdm)
    @test sum(Matrix(cm)) == length(y)
end

@testitem "We can get the default zero value for NaiveBayes" begin
    @test zero(NaiveBayes) == 0.5
end

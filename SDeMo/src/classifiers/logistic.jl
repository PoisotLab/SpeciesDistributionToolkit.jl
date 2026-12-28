"""
    _design_row_count(nfeat::Int, interactions::Symbol)

Return the total number of rows (parameters) in the design matrix for `nfeat`
features and the given `interactions` mode (`:all`, `:self`, or `:none`).
"""
function _design_row_count(nfeat::Int, interactions::Symbol)
    @assert interactions in (:all, :self, :none) "interactions must be :all, :self, or :none."
    if interactions === :none
        return 1 + nfeat
    elseif interactions === :self
        return 1 + 2 * nfeat
    else
        return 1 + 2 * nfeat + (nfeat * (nfeat - 1)) ÷ 2
    end
end

"""
    _makex(X::AbstractMatrix{T}, interactions::Symbol) where {T<:Number}

Construct the design matrix for `X` with an intercept row, linear features, and
optional interaction terms (`:all`, `:self`, or `:none`).
"""
function _makex(X::AbstractMatrix{T}, interactions::Symbol) where {T<:Number}
    nfeat, nsamples = size(X)
    nrows = _design_row_count(nfeat, interactions)
    F = float(T)
    𝐗 = Matrix{F}(undef, nrows, nsamples)
    @inbounds for j in Base.OneTo(nsamples)
        𝐗[1, j] = one(F)
    end
    @inbounds for j in Base.OneTo(nsamples), i in Base.OneTo(nfeat)
        𝐗[1 + i, j] = F(X[i, j])
    end
    if interactions === :self || interactions === :all
        offset = 1 + nfeat
        @inbounds for j in Base.OneTo(nsamples), i in Base.OneTo(nfeat)
            v = F(X[i, j])
            𝐗[offset + i, j] = v * v
        end
    end
    if interactions === :all
        cursor = 1 + 2 * nfeat
        @inbounds for i in Base.OneTo(nfeat)
            for j in (i + 1):nfeat
                cursor += 1
                for s in Base.OneTo(nsamples)
                    𝐗[cursor, s] = F(X[i, s]) * F(X[j, s])
                end
            end
        end
    end
    return 𝐗
end

"""
    _maketheta(X::AbstractMatrix, interactions::Symbol)

Allocate a zero-initialized parameter vector matching the design matrix built
for `X` and `interactions`.
"""
function _maketheta(X::AbstractMatrix, interactions::Symbol)
    return zeros(Float64, _design_row_count(size(X, 1), interactions))
end

"""
    Logistic

Logistic regression with default learning rate of 0.01, penalization (L2) of
0.1, and 2000 epochs. Note that interaction terms can be turned on and off
through the use of the `interactions` field. Possible values are `:all`
(default), `:self` (only squared terms), and `:none` (no interactions).

Supports validation-based early stopping via `patience` and `min_delta`. Set
`record = true` to populate `history` (`training`, `validation`, and
`parameters`) during `train!`.
"""
Base.@kwdef mutable struct Logistic <: Classifier
    μ::Vector{Float64} = zeros(2)
    σ::Vector{Float64} = zeros(2)
    λ::Float64 = 0.1
    η::Float64 = 0.01
    epochs::Int64 = 2_000
    θ::Vector{Float64} = zeros(Float64, 2)
    interactions::Symbol = :all
    patience::Int = 25
    min_delta::Float64 = 1e-4
    record::Bool = false
    history::NamedTuple{
        (:training, :validation, :parameters),
        Tuple{Vector{Float64},Vector{Float64},Vector{Vector{Float64}}},
    } = (
        training = Float64[],
        validation = Float64[],
        parameters = Vector{Float64}[],
    )
end

"""
    hyperparameters(::Type{Logistic})

Return the tuple of tunable hyperparameter field names for `Logistic`.
"""
hyperparameters(::Type{Logistic}) = (
    :η,
    :λ,
    :interactions,
    :epochs,
    :patience,
    :min_delta,
    :record,
)

"""
    Base.zero(::Type{Logistic})

Return the default classification threshold value for `Logistic`.
"""
Base.zero(::Type{Logistic}) = 0.5

"""
    SDeMo.train!(lreg::Logistic, y::Vector{Bool}, X::Matrix{T}; kwargs...)

Standardize input features to mean 0 and variance 1, fit logistic regression
parameters `lreg.θ` with L2 regularization, and apply optional validation-based
early stopping and history recording (`lreg.record`).
"""
function SDeMo.train!(
    lreg::Logistic,
    y::Vector{Bool},
    X::Matrix{T};
    kwargs...,
) where {T<:Number}
    @assert lreg.patience >= 1 "patience must be at least 1."
    @assert lreg.min_delta >= 0.0 "min_delta must be non-negative."
    @assert length(y) == size(X, 2) "Number of labels must match columns of X."

    empty!(lreg.history.training)
    empty!(lreg.history.validation)
    empty!(lreg.history.parameters)
    if lreg.record
        sizehint!(lreg.history.training, lreg.epochs)
        sizehint!(lreg.history.parameters, lreg.epochs)
    end

    N = _fit_standardizer!(lreg.μ, lreg.σ, X)
    𝐗 = _makex(N, lreg.interactions)
    𝐗t = transpose(𝐗)
    lreg.θ = _maketheta(N, lreg.interactions)

    Xt = get(kwargs, :Xt, nothing)
    yt = get(kwargs, :yt, nothing)
    has_val = !isnothing(Xt) && !isnothing(yt) && !isempty(yt)
    if lreg.record && has_val
        sizehint!(lreg.history.validation, lreg.epochs)
    end

    Xv = has_val ? _makex(_standardize(lreg.μ, lreg.σ, Xt), lreg.interactions) : nothing
    Xvt = has_val ? transpose(Xv) : nothing
    zv = has_val ? Vector{Float64}(undef, length(yt)) : Float64[]

    n_samples = length(y)
    n_params = length(lreg.θ)
    inv_p = 1.0 / n_params
    z = Vector{Float64}(undef, n_samples)
    r = Vector{Float64}(undef, n_samples)
    𝐲 = Float64.(y)
    ∇ = Vector{Float64}(undef, n_params)

    best_loss = Inf
    best_θ = has_val ? copy(lreg.θ) : Float64[]
    epochs_no_improve = 0

    for _ in 1:(lreg.epochs)
        LinearAlgebra.mul!(z, 𝐗t, lreg.θ)
        _sigmoid!(z, z)
        @inbounds for i in Base.OneTo(n_samples)
            r[i] = z[i] - 𝐲[i]
        end
        LinearAlgebra.mul!(∇, 𝐗, r)
        @inbounds for j in Base.OneTo(n_params)
            grad_j = (∇[j] + lreg.λ * lreg.θ[j]) * inv_p
            lreg.θ[j] -= lreg.η * grad_j
        end

        if lreg.record
            push!(lreg.history.training, _bce_loss(z, y))
            push!(lreg.history.parameters, copy(lreg.θ))
        end

        if has_val
            LinearAlgebra.mul!(zv, Xvt, lreg.θ)
            _sigmoid!(zv, zv)
            val_loss = _bce_loss(zv, yt)
            if lreg.record
                push!(lreg.history.validation, val_loss)
            end
            if val_loss < best_loss - lreg.min_delta
                best_loss = val_loss
                copyto!(best_θ, lreg.θ)
                epochs_no_improve = 0
            else
                epochs_no_improve += 1
                if epochs_no_improve >= lreg.patience
                    copyto!(lreg.θ, best_θ)
                    break
                end
            end
        end
    end

    if has_val && best_loss < Inf
        copyto!(lreg.θ, best_θ)
    end

    return lreg
end

"""
    StatsAPI.predict(lreg::Logistic, x::Vector{T}) where {T<:Number}

Return the predicted presence probability for a single feature vector `x`.
"""
function StatsAPI.predict(lreg::Logistic, x::Vector{T}) where {T<:Number}
    return predict(lreg, reshape(x, :, 1))
end

"""
    StatsAPI.predict(lreg::Logistic, X::Matrix{T}) where {T<:Number}

Return predicted presence probabilities for all columns of feature matrix `X`.
"""
function StatsAPI.predict(lreg::Logistic, X::Matrix{T}) where {T<:Number}
    N = _standardize(lreg.μ, lreg.σ, X)
    𝐗 = _makex(N, lreg.interactions)
    z = Vector{Float64}(undef, size(X, 2))
    LinearAlgebra.mul!(z, transpose(𝐗), lreg.θ)
    return _sigmoid!(z, z)
end

@testitem "We have the expected hyper-parameters on a Logistic" begin
    @test hyperparameters(Logistic) == (
        :η,
        :λ,
        :interactions,
        :epochs,
        :patience,
        :min_delta,
        :record,
    )
    @test hyperparameters(Logistic(), :patience) == 25
    @test hyperparameters(Logistic(), :min_delta) == 1e-4
    @test hyperparameters(Logistic(), :record) == false
    L = Logistic()
    hyperparameters!(L, :epochs, 10_000)
    hyperparameters!(L, :record, true)
    hyperparameters!(L, :patience, 10)
    @test hyperparameters(L, :epochs) == 10_000
    @test hyperparameters(L, :record) == true
    @test hyperparameters(L, :patience) == 10
end

@testitem "We can run a Logistic model with validation data" begin
    X, y, C = SDeMo.__demodata()
    sdm = SDM(ZScore, Logistic, X, y)
    variables!(sdm, [1, 2, 12])
    folds = holdout(sdm)
    hyperparameters!(classifier(sdm), :η, 1e-3)
    train!(sdm; training = folds[1])
    @test threshold(sdm) != 0.5
end

@testitem "We can run a Logistic model with no validation data" begin
    X, y, C = SDeMo.__demodata()
    sdm = SDM(ZScore, Logistic, X, y)
    variables!(sdm, [1, 2, 12])
    hyperparameters!(classifier(sdm), :η, 1e-3)
    train!(sdm)
    @test threshold(sdm) != 0.5
end

@testitem "We can optionally record history and parameters during Logistic training" begin
    X, y, C = SDeMo.__demodata()
    sdm_default = SDM(ZScore, Logistic, X, y)
    hyperparameters!(classifier(sdm_default), :epochs, 40)
    train!(sdm_default)
    @test isempty(classifier(sdm_default).history.training)
    @test isempty(classifier(sdm_default).history.validation)
    @test isempty(classifier(sdm_default).history.parameters)

    sdm_tracked = SDM(ZScore, Logistic, X, y)
    variables!(sdm_tracked, [1, 2, 12])
    hyperparameters!(classifier(sdm_tracked), :epochs, 40)
    hyperparameters!(classifier(sdm_tracked), :record, true)
    folds = holdout(sdm_tracked)
    train!(sdm_tracked; training = folds[1])
    hist = classifier(sdm_tracked).history
    @test !isempty(hist.training)
    @test length(hist.training) == length(hist.validation)
    @test length(hist.training) == length(hist.parameters)
    @test length(hist.training) <= 40
    @test length(hist.parameters[1]) == length(classifier(sdm_tracked).θ)
end

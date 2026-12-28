"""
    _calibration_bins(x::AbstractVector{<:Real}, y::AbstractVector{Bool}, bins::Integer; weights::Bool=false)

Computes binned calibration statistics for scores `x` and binary outcomes `y`
in a single O(n) pass without intermediate slice allocations. Returns the bin
mean scores, bin mean outcomes, and normalized bin weights.
"""
function _calibration_bins(
        x::AbstractVector{T},
        y::AbstractVector{Bool},
        bins::Integer;
        weights::Bool = false,
    ) where {T <: Real}

    # This collects basic information on the bins
    nbins = bins - 1
    xmin, xmax = extrema(x)
    # We grab the floating point representation of the x values
    Tf = float(T)

    # This is the pre-allocated bin information
    sums_x = zeros(Tf, nbins)
    sums_y = zeros(Int, nbins)
    counts = zeros(Int, nbins)

    # We check that there is more than a single x value
    if xmin == xmax
        # If this is not the case, we have a single bin - so this is easy
        counts[1] = length(x)
        sums_x[1] = sum(x)
        sums_y[1] = sum(y)
    else
        # If this is not the case, we have many bins
        scale = nbins / (xmax - xmin)
        @inbounds for i in eachindex(x, y)
            xi = x[i]
            idx = clamp(floor(Int, (xi - xmin) * scale) + 1, 1, nbins)
            sums_x[idx] += xi
            sums_y[idx] += y[i]
            counts[idx] += 1
        end
    end

    # Compact non-empty bins in place
    n_filled = 0
    X = Vector{Tf}(undef, nbins)
    Y = Vector{Tf}(undef, nbins)
    W = Vector{Tf}(undef, nbins)

    @inbounds for i in 1:nbins
        c = counts[i]
        if c > 0
            n_filled += 1
            X[n_filled] = sums_x[i] / c
            Y[n_filled] = sums_y[i] / c
            W[n_filled] = weights ? Tf(c) : one(Tf)
        end
    end

    resize!(X, n_filled)
    resize!(Y, n_filled)
    resize!(W, n_filled)

    if n_filled > 0
        w_factor = n_filled / sum(W)
        W .*= w_factor
    end

    return X, Y, W
end

"""
    reliability(yhat::AbstractVector{<:Real}, y::AbstractVector{Bool}; bins::Integer=9)

Returns a binned reliability curve for a series of predicted quantitative scores
`yhat` and truth values `y`.
"""
function reliability(
        yhat::AbstractVector{<:Real},
        y::AbstractVector{Bool};
        bins::Integer = 9,
    )
    x, y_mean, _ = _calibration_bins(yhat, y, bins)
    return x, y_mean
end

"""
    reliability(sdm::AbstractSDM; link::Union{Function,AbstractCalibration}=identity, bins::Integer=9, samples=:, kwargs...)

Returns a binned reliability curve for a trained model, where the raw scores are
transformed with a specified `link` function or `AbstractCalibration` object
(defaulting to `identity`). Keyword arguments other than `bins`, `link`, and
`samples` are passed to `predict`.
"""
function reliability(
        sdm::AbstractSDM;
        link::Union{Function, AbstractCalibration} = identity,
        bins::Integer = 9,
        samples = :,
        kwargs...,
    )
    raw = predict(sdm; threshold = false, kwargs...)
    ŷ = link.(view(raw, samples))
    y = labels(sdm)[samples]
    return reliability(ŷ, y; bins = bins)
end

@testitem "We can do a calibration curve" begin
    X, y, C = SDeMo.__demodata()
    model = SDM(PCATransform, NaiveBayes, X, y)
    train!(model)
    x, y = reliability(model, bins = 12)
    @test length(x) <= 12
    @test length(x) == length(y)
    for i in 2:length(x)
        @test x[i] >= x[i - 1]
    end
end

@testitem "We can compute a reliability curve with a custom link function" begin
    X, y, C = SDeMo.__demodata()
    model = SDM(PCATransform, NaiveBayes, X, y)
    train!(model)
    x, y = reliability(model; link = x -> clamp(x, 0.0, 1.0), bins = 10)
    @test length(x) <= 10
    @test length(x) == length(y)
end

@testitem "We can compute a reliability curve with an AbstractCalibration link" begin
    X, y, C = SDeMo.__demodata()
    model = SDM(PCATransform, NaiveBayes, X, y)
    train!(model)
    cal = calibrate(PlattCalibration, model)
    x, y = reliability(model; link = cal, bins = 10)
    @test length(x) <= 10
    @test length(x) == length(y)
end

@testitem "We have the extrema in the calibration bins" begin
    x = [0.0, 0.1, 0.2, 0.3, 0.4, 0.5, 0.6, 0.7, 0.8, 0.9, 1.0]
    y = [false, false, false, true, false, true, false, true, true, true, true]
    bx, by, bw = SDeMo._calibration_bins(x, y, 4; weights = true)
    @test length(bx) == 3
    @test sum(bw) ≈ length(bx)
    @test bx[1] ≈ (0.0 + 0.1 + 0.2 + 0.3) / 4
    @test bx[2] ≈ (0.4 + 0.5 + 0.6) / 3
    @test bx[3] ≈ (0.7 + 0.8 + 0.9 + 1.0) / 4
    @test by[1] ≈ 1 / 4
    @test by[2] ≈ 1 / 3
    @test by[3] ≈ 4 / 4
    @test bw ≈ [4, 3, 4] .* (3 / 11)
end

@testitem "We can compute calibration bins when all x values are identical" begin
    x = [0.5, 0.5, 0.5, 0.5, 0.5]
    y = [false, true, false, true, true]
    bx, by, bw = SDeMo._calibration_bins(x, y, 4; weights = true)
    @test length(bx) == 1
    @test bx[1] ≈ 0.5
    @test by[1] ≈ 3 / 5
    @test bw[1] ≈ 1.0
end

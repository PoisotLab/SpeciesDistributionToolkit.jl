"""
    IsotonicCalibration{Tx<:Real, Tv<:AbstractFloat} <: AbstractCalibration

Stores the step-function representation of an isotonic regression calibration
with sorted `breakpoints` and corresponding pooled `values`.
"""
struct IsotonicCalibration{Tx <: Real, Tv <: AbstractFloat} <: AbstractCalibration
    breakpoints::Vector{Tx}
    values::Vector{Tv}
end

"""
    (cal::IsotonicCalibration)(x_new::Real)

Evaluates the isotonic calibration step function at `x_new` without allocations.
"""
function (cal::IsotonicCalibration)(x_new::Real)
    bp = cal.breakpoints
    vals = cal.values
    if x_new <= bp[1]
        return vals[1]
    elseif x_new > bp[end]
        return vals[end]
    else
        idx = searchsortedlast(@view(bp[1:(end - 1)]), x_new)
        return vals[idx]
    end
end

"""
    correct(cal::IsotonicCalibration, y::Real)

Applies the isotonic calibration `cal` to the prediction value `y`. Kept for
backwards compatibility with the non-callable interface.
"""
correct(cal::IsotonicCalibration, y::Real) = cal(y)

_keywordsfor(::Type{IsotonicCalibration}) = [:bins]

"""
    calibrate(::Type{IsotonicCalibration}, x::AbstractVector{<:Real}, y::AbstractVector{Bool}; bins=25)

Returns the isotonic calibration result for the predictions `x` and observations
`y`. Isotonic regression is performed using the bin membership as a weight,
which gives less importance to bins with a lower membership.
"""
function calibrate(
        ::Type{IsotonicCalibration},
        x::AbstractVector{<:Real},
        y::AbstractVector{Bool};
        bins::Integer = 25,
    )
    X, Y, W = SDeMo._calibration_bins(x, y, bins; weights = true)
    return _pava(X, Y, W)
end

"""
    _pava(x::AbstractVector{<:Real}, y::AbstractVector{<:Real}, w::AbstractVector{<:Real})

Performs the Pool Adjacent Violators Algorithm (PAVA) in O(n) time using a
stack-based approach. Returns an `IsotonicCalibration` object containing the
step-function breakpoints and pooled values.
"""
function _pava(
        x::AbstractVector{Tx},
        y::AbstractVector{Ty},
        w::AbstractVector{Tw},
    ) where {Tx <: Real, Ty <: Real, Tw <: Real}
    n = length(y)
    Tv = float(promote_type(Ty, Tw))

    perm = sortperm(x)
    x_sorted = x[perm]

    # Pre-allocate stack arrays to the maximum possible size (n)
    breakpoints = Vector{Tx}(undef, n + 1)
    values = Vector{Tv}(undef, n)
    weights = Vector{Tv}(undef, n)

    k = 0 # Stack pointer for the number of active blocks
    @inbounds for i in 1:n
        k += 1
        breakpoints[k] = x_sorted[i]
        values[k] = Tv(y[perm[i]])
        weights[k] = Tv(w[perm[i]])

        # Pool adjacent violators using the stack
        while k > 1 && values[k] < values[k - 1]
            w_prev = weights[k - 1]
            w_curr = weights[k]
            w_sum = w_prev + w_curr
            values[k - 1] = (w_prev * values[k - 1] + w_curr * values[k]) / w_sum
            weights[k - 1] = w_sum
            k -= 1
        end
    end

    if k > 0
        breakpoints[k + 1] = x_sorted[end]
        resize!(breakpoints, k + 1)
        resize!(values, k)
    else
        empty!(breakpoints)
        empty!(values)
    end

    return IsotonicCalibration(breakpoints, values)
end

@testitem "We can do Isotonic calibration" begin
    X, y, C = SDeMo.__demodata()
    model = SDM(PCATransform, NaiveBayes, X, y)
    train!(model)
    C = calibrate(IsotonicCalibration, model; bins = 12)
    @test typeof(C) <: IsotonicCalibration
end

@testitem "We can evaluate IsotonicCalibration using both callable and correct interfaces" begin
    x = [0.1, 0.2, 0.3, 0.4]
    y = [0.1, 0.3, 0.5, 0.8]
    w = [1.0, 1.0, 1.0, 1.0]
    cal = SDeMo._pava(x, y, w)
    @test cal(0.25) == 0.3
    @test correct(cal, 0.25) == 0.3
end

@testitem "We can pool adjacent violators with equal weights" begin
    x = [1.0, 2.0, 3.0, 4.0]
    y = [0.2, 0.6, 0.4, 0.9]
    w = [1.0, 1.0, 1.0, 1.0]
    cal = SDeMo._pava(x, y, w)
    @test cal(1.0) == 0.2
    @test cal(2.0) == 0.5
    @test cal(3.0) == 0.5
    @test cal(4.0) == 0.9
end

@testitem "We can pool adjacent violators with unequal weights" begin
    x = [1.0, 2.0, 3.0]
    y = [0.8, 0.2, 0.9]
    w = [3.0, 1.0, 1.0]
    cal = SDeMo._pava(x, y, w)
    @test cal(1.5) ≈ 0.65
    @test cal(3.0) == 0.9
end

@testitem "We have constant extrapolation outside the breakpoint range" begin
    x = [0.2, 0.5, 0.8]
    y = [0.1, 0.5, 0.9]
    w = [1.0, 1.0, 1.0]
    cal = SDeMo._pava(x, y, w)
    @test cal(0.0) == 0.1
    @test cal(1.0) == 0.9
end

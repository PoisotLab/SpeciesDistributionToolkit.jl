"""
    PlattCalibration{T<:AbstractFloat} <: AbstractCalibration

Stores the logistic scaling parameters `A` and `B` for Platt calibration.
"""
Base.@kwdef struct PlattCalibration{T <: AbstractFloat} <: AbstractCalibration
    A::T = 0.0
    B::T = 0.0
end

"""
    (cal::PlattCalibration)(x_new::Real)

Evaluates the Platt calibration logistic function at `x_new` without allocations.
"""
function (cal::PlattCalibration)(x_new::Real)
    return 1.0 / (1.0 + exp(cal.A * x_new + cal.B))
end

"""
    (cal::PlattCalibration)(x_new::AbstractVector{<:Real})

Evaluates the Platt calibration logistic function element-wise on the vector
`x_new` and returns a vector of calibrated values.
"""
function (cal::PlattCalibration)(x_new::AbstractVector{<:Real})
    return cal.(x_new)
end

"""
    correct(pl::PlattCalibration, y::Real)

Applies the Platt calibration `pl` to the prediction value `y`. Kept for
backwards compatibility with the non-callable interface.
"""
correct(pl::PlattCalibration, y::Real) = pl(y)

_keywordsfor(::Type{PlattCalibration}) = [:maxiter, :tol]

"""
    _platt_objective(x, y, A, B, t₀, t₁)

Computes the Platt scaling negative log-likelihood objective without allocations.
"""
function _platt_objective(
        x::AbstractVector{<:Real},
        y::AbstractVector{Bool},
        A::Real,
        B::Real,
        t₀::Real,
        t₁::Real,
    )
    fval = 0.0
    @inbounds for i in eachindex(x, y)
        ti = y[i] ? t₁ : t₀
        fApB = x[i] * A + B
        if fApB >= 0.0
            fval += ti * fApB + log1p(exp(-fApB))
        else
            fval += (ti - 1.0) * fApB + log1p(exp(fApB))
        end
    end
    return fval
end

"""
    calibrate(::Type{PlattCalibration}, x::AbstractVector{<:Real}, y::AbstractVector{Bool}; maxiter=1_000, tol=1e-5)

Returns a `PlattCalibration` object optimized with Newton's method for the
predictions `x` and observations `y`.
"""
function calibrate(
        ::Type{PlattCalibration},
        x::AbstractVector{<:Real},
        y::AbstractVector{Bool};
        maxiter::Integer = 1_000,
        tol::Real = 1.0e-5,
    )
    n₀ = sum(y)
    n₁ = length(y) - n₀

    # Newton method parameters
    minstep = 1.0e-10
    σ = 1.0e-12

    # Updated targets with a correction for prevalence
    t₁ = (n₁ + 1.0) / (n₁ + 2.0)
    t₀ = 1.0 / (n₀ + 2.0)

    # Initial values for A and B
    A = 0.0
    B = log((n₀ + 1.0) / (n₁ + 1.0))

    # Initial update of f
    fval = _platt_objective(x, y, A, B, t₀, t₁)

    # Iteration
    for _ in Base.OneTo(maxiter)
        # Gradient, Hessian
        h11 = h22 = σ
        h21 = g1 = g2 = 0.0
        @inbounds for i in eachindex(x, y)
            xi = x[i]
            ti = y[i] ? t₁ : t₀
            fApB = xi * A + B
            if fApB >= 0.0
                e = exp(-fApB)
                inv_e = 1.0 / (1.0 + e)
                p = e * inv_e
                q = inv_e
            else
                e = exp(fApB)
                inv_e = 1.0 / (1.0 + e)
                p = inv_e
                q = e * inv_e
            end
            d2 = p * q
            h11 += xi * xi * d2
            h22 += d2
            h21 += xi * d2
            d1 = ti - p
            g1 += xi * d1
            g2 += d1
        end

        # Early stopping if the gradient is very small
        if (abs(g1) < tol) && (abs(g2) < tol)
            break
        end

        # Newton directions
        det = h11 * h22 - h21 * h21
        dA = -(h22 * g1 - h21 * g2) / det
        dB = -(-h21 * g1 + h11 * g2) / det
        gd = g1 * dA + g2 * dB
        stepsize = 1.0
        while stepsize >= minstep
            newA = A + stepsize * dA
            newB = B + stepsize * dB
            newf = _platt_objective(x, y, newA, newB, t₀, t₁)
            if newf < fval + 0.0001 * stepsize * gd
                A = newA
                B = newB
                fval = newf
                break
            else
                stepsize /= 2.0
            end
        end
    end

    return PlattCalibration(A, B)
end

"""
    PlattCalibration(A::Real, B::Real)

Promotes `A` and `B` to a common floating-point type and constructs a
`PlattCalibration` instance. Preserves compatibility with mixed or integer
arguments.
"""
function PlattCalibration(A::Real, B::Real)
    T = float(promote_type(typeof(A), typeof(B)))
    return PlattCalibration{T}(T(A), T(B))
end

@testitem "We can do Platt calibration" begin
    X, y, C = SDeMo.__demodata()
    model = SDM(PCATransform, NaiveBayes, X, y)
    train!(model)
    C = calibrate(PlattCalibration, model)
    @test typeof(C) <: PlattCalibration
end

@testitem "We can evaluate PlattCalibration using both callable and correct interfaces" begin
    cal = PlattCalibration(A = -1.0, B = 0.0)
    @test cal(0.0) ≈ 0.5
    @test correct(cal, 0.0) ≈ 0.5
    @test cal(2.0) ≈ 1.0 / (1.0 + exp(-2.0))
    @test correct(cal, 2.0) ≈ 1.0 / (1.0 + exp(-2.0))
end

@testitem "We can evaluate PlattCalibration on a vector of real numbers" begin
    cal = PlattCalibration(A = -1.0, B = 0.0)
    inputs = [-1.0, 0.0, 1.0]
    expected = [1.0 / (1.0 + exp(1.0)), 0.5, 1.0 / (1.0 + exp(-1.0))]
    @test cal(inputs) ≈ expected
end

@testitem "We can evaluate PlattCalibration on mixed Real vector types" begin
    cal = PlattCalibration(A = -1.0, B = 0.0)
    @test cal([0, 1]) ≈ [0.5, 1.0 / (1.0 + exp(-1.0))]
end

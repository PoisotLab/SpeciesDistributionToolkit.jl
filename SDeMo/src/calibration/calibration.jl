abstract type AbstractCalibration end

"""
    _keywordsfor(::Type{<:AbstractCalibration})

The calibration techniques may use different keywords. This function is used as
part of `_kwsplitter` to split the keywords for the model and the keywords for
the calibration itself.
"""
_keywordsfor(::Type{<:AbstractCalibration}) = Symbol[]

"""
    _kwsplitter(C::Type{<:AbstractCalibration}, args::Base.Pairs)

Returns `cal, mod`, the keywords for the calibration technique and the keywords
for the model.
"""
function _kwsplitter(C::Type{<:AbstractCalibration}, args::Base.Pairs)
    cal_kw = []
    mod_kw = []
    for arg in args
        if arg.first in _keywordsfor(C)
            push!(cal_kw, arg)
        else
            push!(mod_kw, arg)
        end
    end
    return cal_kw, mod_kw
end

"""
    calibrate(sdm::T; kwargs...) where {T <: AbstractSDM}

Identifies a calibration for a given model, using `PlattCalibration` as a default.
"""
function calibrate(sdm::T; kwargs...) where {T <: AbstractSDM}
    return calibrate(PlattCalibration, sdm; kwargs...)
end

"""
    calibrate(cal::Type{C}, sdm::T; kwargs...) where {C <: AbstractCalibration, T <: AbstractSDM}

Generic method to perform a calibration for any type of model and any type of calibration strategy.
"""
function calibrate(cal::Type{C}, sdm::T; kwargs...) where {C <: AbstractCalibration, T <: AbstractSDM}
    calibrator_kw, model_kw = _kwsplitter(cal, kwargs)
    x, y = _calibrationdata(sdm; model_kw...)
    return calibrate(cal, x, y; calibrator_kw...)
end

"""
    _calibrationdata(sdm::T; samples=:, kwargs...) where {T <: AbstractSDM}

Generates the calibration data, by optionally specifying some `samples` used for
ground truthing.
"""
function _calibrationdata(sdm::T; samples = :, kwargs...) where {T <: AbstractSDM}
    scores = predict(sdm; threshold = false, kwargs...)[samples]
    truth = labels(sdm)[samples]
    return (scores, truth)
end

"""
    correct(cal::AbstractCalibration)

Returns a function that gives a probability given a calibration result.
"""
function correct(cal::AbstractCalibration)
    return (y) -> correct(cal, y)
end

"""
    correct(cal::Vector{<:AbstractCalibration})

Returns a function that gives the average of probabilities from a vector of
calibration results. This is used when bootstrapping or cross-validating
probabilities using a pre-trained model.
"""
function correct(cal::Vector{<:AbstractCalibration})
    return (y) -> mean([correct(c, y) for c in cal])
end

@testitem "We can do Platt calibration (all values)" begin
    X, y, C = SDeMo.__demodata()
    model = SDM(PCATransform, NaiveBayes, X, y)
    train!(model)
    C = calibrate(PlattCalibration, model)
    @test typeof(C) <: PlattCalibration
end


@testitem "We can do Isotonic calibration (some values, keywords)" begin
    X, y, C = SDeMo.__demodata()
    model = SDM(PCATransform, NaiveBayes, X, y)
    train!(model)
    @assert IsotonicCalibration <: AbstractCalibration
    C = calibrate(IsotonicCalibration, model, bins = 15, samples = bootstrap(model)[1][1])
    @test typeof(C) <: IsotonicCalibration
end

@testitem "We can do Isotonic calibration (bootstrapped values, keywords)" begin
    X, y, C = SDeMo.__demodata()
    model = SDM(PCATransform, NaiveBayes, X, y)
    train!(model)
    @assert IsotonicCalibration <: AbstractCalibration
    folds = first.(bootstrap(model))
    C = [calibrate(IsotonicCalibration, model; samples = s, bins = 35) for s in folds]
end

@testitem "We can do Platt calibration (bootstrapped values)" begin
    X, y, C = SDeMo.__demodata()
    model = SDM(PCATransform, NaiveBayes, X, y)
    train!(model)
    @assert PlattCalibration <: AbstractCalibration
    folds = first.(bootstrap(model))
    C = [calibrate(PlattCalibration, model; samples = s) for s in folds]
end

@testitem "We can do Platt calibration with samples matching direct subset calibration" begin
    X, y, _ = SDeMo.__demodata()
    model = SDM(PCATransform, NaiveBayes, X, y)
    train!(model)
    @assert PlattCalibration <: AbstractCalibration

    scores = predict(model; threshold = false)
    truth = labels(model)

    C_all = calibrate(PlattCalibration, model)
    C_colon = calibrate(PlattCalibration, model; samples = :)
    @test typeof(C_all) <: PlattCalibration
    @test typeof(C_colon) <: PlattCalibration
    @test correct(C_all).(scores) ≈ correct(C_colon).(scores)

    s = first(bootstrap(model))[1]
    C_sub = calibrate(PlattCalibration, model; samples = s)
    C_direct = calibrate(PlattCalibration, scores[s], truth[s])
    @test typeof(C_sub) <: PlattCalibration
    @test correct(C_sub).(scores) ≈ correct(C_direct).(scores)

    mask = falses(length(truth))
    mask[s] .= true
    C_mask = calibrate(PlattCalibration, model; samples = mask)
    @test correct(C_mask).(scores) ≈ correct(C_sub).(scores)
end

@testitem "We can do Isotonic calibration with samples and keywords" begin
    X, y, _ = SDeMo.__demodata()
    model = SDM(PCATransform, NaiveBayes, X, y)
    train!(model)
    @assert IsotonicCalibration <: AbstractCalibration

    scores = predict(model; threshold = false)
    truth = labels(model)
    s = first(bootstrap(model))[1]

    C_sub = calibrate(IsotonicCalibration, model; bins = 15, samples = s)
    C_direct = calibrate(IsotonicCalibration, scores[s], truth[s]; bins = 15)
    @test typeof(C_sub) <: IsotonicCalibration
    @test correct(C_sub).(scores) ≈ correct(C_direct).(scores)
end

@testitem "We can do Platt calibration across cross-validation folds" begin
    using Statistics

    X, y, _ = SDeMo.__demodata()
    model = SDM(PCATransform, NaiveBayes, X, y)
    train!(model)
    @assert PlattCalibration <: AbstractCalibration

    scores = predict(model; threshold = false)
    folds = first.(bootstrap(model))
    C = [calibrate(PlattCalibration, model; samples = s) for s in folds]

    @test C isa Vector{<:PlattCalibration}
    @test length(C) == length(folds)

    avg_fn = correct(C)
    expected = [mean([correct(c, x) for c in C]) for x in scores]
    @test avg_fn.(scores) ≈ expected
end

@testitem "We can do Isotonic calibration across cross-validation folds with keywords" begin
    using Statistics

    X, y, _ = SDeMo.__demodata()
    model = SDM(PCATransform, NaiveBayes, X, y)
    train!(model)
    @assert IsotonicCalibration <: AbstractCalibration

    scores = predict(model; threshold = false)
    folds = first.(bootstrap(model))
    C = [calibrate(IsotonicCalibration, model; samples = s, bins = 35) for s in folds]

    @test C isa Vector{<:IsotonicCalibration}
    @test length(C) == length(folds)

    avg_fn = correct(C)
    expected = [mean([correct(c, x) for c in C]) for x in scores]
    @test avg_fn.(scores) ≈ expected
end

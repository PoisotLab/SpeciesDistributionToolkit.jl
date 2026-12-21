"""
    SDeMo.SDM(::Type{TF}, ::Type{CF}, predictors::Vector{SDMLayer{T}}, presences::SDMLayer{Bool}, absences::SDMLayer{Bool}) where {TF <: Transformer, CF <: Classifier, T <: Number}

Returns a SDM based on an array of predictors, a boolean layer of presences, and
a boolean layer of absences.
"""
function SDeMo.SDM(
    ::Type{TF},
    ::Type{CF},
    predictors::Vector{SDMLayer{T}},
    presences::SDMLayer{Bool},
    absences::SDMLayer{Bool},
) where {TF <: Transformer, CF <: Classifier, T <: Number}
    pr = nodata(presences, false)
    ab = nodata(absences, false)
    ks = [keys(pr)..., keys(ab)...]
    X = Float32.([predictors[i][k] for i in eachindex(predictors), k in ks])
    y = [ones(Bool, sum(pr))..., zeros(Bool, sum(ab))...]
    coords = vcat(coordinates(pr), coordinates(ab))
    return SDM(TF, CF, X, y, coords)
end

"""
    SDeMo.SDM( ::Type{TF}, ::Type{CF}, predictors::Vector{SDMLayer{T}}, records::OT, ) where { TF <: Transformer, CF <: Classifier, T <: Number, OT <: AbstractOccurrenceCollection, }

Returns a SDM based on an array of predictors, and a collection of occurrences.
"""
function SDeMo.SDM(
    ::Type{TF}, ::Type{CF},
    predictors::Vector{SDMLayer{T}},
    records::OT,
) where {
    TF <: Transformer,
    CF <: Classifier,
    T <: Number,
    OT <: AbstractOccurrenceCollection,
}
    pr = nodata(mask(first(predictors), records, presences), false)
    ab = nodata(mask(last(predictors), records, absences), false)
    return SDM(TF, CF, predictors, pr, ab)
end

function _X_from_layers(layers::Vector{T}) where {T <: SDMLayer}
    # Get the common grid positions
    ks = findall(reduce(.&, [layer.indices for layer in layers]))
    X = Float32.([layers[i][k] for i in eachindex(layers), k in ks])
    return X
end

function SDeMo.predict(
    model::S,
    layers::Vector{T},
    args...;
    kwargs...,
) where {S <: AbstractSDM, T <: SDMLayer}
    X = _X_from_layers(layers)
    prediction = predict(model, X, args...; kwargs...)
    pr = zeros(layers[1], eltype(prediction))
    pr.grid[findall(pr.indices)] .= prediction
    return pr
end

const LayerExplanation = Union{PartialResponse, PartialDependence, ShapleyMC}

"""
    explainmodel(ModelExplanation, model, variable, layers; kwargs...)

Returms a _layer_ with the explanation of the effect of a given `variable`,
provided by either `PartialDependence`, `PartialResponse`, or `ShapleyMC`.

Note that `PartialDependence` may take longer to run, as it will run the
`CeterisParibus` explanations for all the training instances at every point in
the raster.

All other `kwargs...` are passed to `explainmodel`.
"""
function SDeMo.explainmodel(
    ::Type{E},
    model::M,
    variable::Int,
    layers::Vector{<:SDMLayer};
    kwargs...,
) where {E <: LayerExplanation, M <: AbstractSDM}
    _, explanation = explainmodel(E, model, variable, values(layers[variable]); kwargs...)
    output = zeros(layers[variable], eltype(explanation))
    if explanation isa BitVector
        explanation = convert(Vector{Bool}, explanation)
    end
    burnin!(output, explanation)
    return output
end

function SDeMo.explainmodel(
    ::Type{ShapleyMC},
    model::M,
    variable::Int,
    layers::Vector{<:SDMLayer};
    kwargs...,
) where {M <: AbstractSDM}
    _, explanation = explainmodel(ShapleyMC, model, variable, Matrix(layers); kwargs...)
    output = zeros(layers[variable], eltype(explanation))
    burnin!(output, explanation)
    return output
end

"""
    explainmodel(ModelExplanation, model, variable, layers; kwargs...)

Returms a _vector of layers_ with the explanations for the effect of all
variables, provided by either `PartialDependence`, `PartialResponse`, or
`ShapleyMC`.

Note that `PartialDependence` may take longer to run, as it will run the
`CeterisParibus` explanations for all the training instances at every point in
the raster.

All other `kwargs...` are passed to `explainmodel`.
"""
function SDeMo.explainmodel(
    ::Type{E},
    model::M,
    layers::Vector{<:SDMLayer};
    kwargs...,
) where {E <: LayerExplanation, M <: AbstractSDM}
    return [
        explainmodel(E, model, i, layers; kwargs...) for i in eachindex(layers)
    ]
end

function SDeMo.predict(
    cp::Conformal,
    layer::SDMLayer{T};
    outcomes::Vector{Set{Bool}} = [
        Set([true]),
        Set([false]),
        Set([true, false]),
        Set{Bool}(),
    ],
) where {T <: Number}
    output = [similar(layer, Bool) for _ in eachindex(outcomes)]
    store = Dict(zip(outcomes, output))
    cpred = predict(cp, collect(layer))
    for o in outcomes
        burnin!(store[o], convert(Vector{Bool}, isequal(o).(cpred)))
    end
    return (store[o] for o in outcomes)
end

function SDeMo.predict(
    cp::Conformal,
    layer::SDMLayer{T},
    outcome::Set{Bool},
) where {T <: Number}
    return only(predict(cp, layer; outcomes = [outcome]))
end

# @testitem "We can get Shapley values on a different layer than was used for training" begin
#     provider = RasterData(CHELSA2, BioClim)
#     orig_layers = [
#         SDMLayer(provider; layer = x, left = 10.0, right = 12.0, bottom = 35.0, top = 37.0) for x in [1, 12]
#     ]
#     transfer_layers = [
#         SDMLayer(provider; layer = x, left = 11.8, right = 12.0, bottom = 55.8, top = 56.0) for x in [1, 12]
#     ]
#     prs = unique(rand(keys(orig_layers[1]), 800))
#     abc = unique(rand(keys(orig_layers[1]), 800))
#     P = zeros(orig_layers[1], Bool)
#     A = zeros(orig_layers[1], Bool)
#     for p in prs
#         P[p] = true
#     end
#     for a in abc
#         A[a] = true
#     end
#     sdm = SDM(ZScore, NaiveBayes, orig_layers, P, A)
#     train!(sdm)
#     @test explain(sdm, transfer_layers, 1) isa SDMLayer
# end

function SDeMo.partialresponse(
    sdm::ST,
    layers::Vector{T},
    idx::Integer;
    kwargs...,
) where {ST <: AbstractSDM, T <: SDMLayer}
    @warn "The partialresponse function has been deprecated, used explainmodel instead"
    partrep = last(partialresponse(sdm, idx, values(layers[idx]); kwargs...))
    pr = zeros(layers[1], eltype(partrep))
    pr.grid[findall(pr.indices)] .= partrep
    return pr
end

function SDeMo.explain(
    sdm::ST,
    layers::Vector{T},
    idx::Integer;
    kwargs...,
) where {ST <: AbstractSDM, T <: SDMLayer}
    @warn "The explain function has been deprecated, used explainmodel instead"
    X = _X_from_layers(layers)
    expln = explain(sdm, idx; instances = X, kwargs...)
    pr = zeros(layers[1], eltype(expln))
    pr.grid[findall(pr.indices)] .= expln
    return pr
end

function SDeMo.explain(
    sdm::ST,
    layers::Vector{T};
    kwargs...,
) where {ST <: AbstractSDM, T <: SDMLayer}
    @warn "The explain function has been deprecated, used explainmodel instead"
    return [explain(sdm, layers, v; kwargs...) for v in variables(sdm)]
end

"""
    bootstrap(y, X; n = 50)

Generate a series of `n` bootstrap samples for molde bagging. The present and
absent classes are boostrapped separately so that in and out of bag respect (on
average) class balance.
"""
function bootstrap(y, X; n = 50)
    @assert size(y, 1) == size(X, 2)
    pos, neg = __classsplit(y)
    bags = Vector{Tuple{typeof(pos), typeof(pos)}}(undef, n)
    for i in 1:n
        inbag_pos = unique(sample(pos, length(pos); replace = true))
        inbag_neg = unique(sample(neg, length(neg); replace = true))
        inbag = Random.shuffle!(vcat(inbag_pos, inbag_neg))
        outbag = setdiff(axes(y, 1), inbag)
        bags[i] = (inbag, outbag)
    end
    return bags
end

"""
    bootstrap(model::SDM; kwargs...)

Generate a series of boostrapped samples based on a model.
"""
function bootstrap(model::SDM; kwargs...)
    return bootstrap(labels(model), features(model); kwargs...)
end

"""
    Bagging

A bagged (bootstrap aggregated) model is the same template model repeated an
arbitrary number of times, with each replicated model having access to a
bootstrapped sample of the data. These models are represented by three fields:

- `model` is the base model
- `bags` is a vector of tuples with the in and out-of sample instances
- `models` is an array of replicated models
"""
mutable struct Bagging <: AbstractEnsembleSDM
    model::SDM
    bags::Vector{Tuple{Vector{Int64}, Vector{Int64}}}
    models::Vector{SDM}
end

"""
    isgeoreferenced(bagged::Bagging)

Returns `true` if the model that is bagged is georeferenced. Note that the
bagged models contain all the data, so they also contain all of the localisation
information.
"""
isgeoreferenced(bagged::Bagging) = isgeoreferenced(bagged.model)

"""
    istrained(bagged::Bagging)

Returns `true` if all the models in a bagged ensemble are trained.
"""
istrained(bagged::Bagging) = all(istrained.(bagged.models))


@testitem "A default bagged model is not georeferenced and untrained" begin
    X, y, C = SDeMo.__demodata()
    model = Bagging(SDM(RawData, NaiveBayes, X, y), 10)
    @test !istrained(model)
    @test !isgeoreferenced(model)
end

@testitem "A bagged model from a georeferenced model is georeferenced" begin
    X, y, C = SDeMo.__demodata()
    coordinates = [Tuple(randn(2)) for _ in eachindex(y)]
    model = Bagging(SDM(RawData, NaiveBayes, X, y, coordinates), 10)
    @test isgeoreferenced(model)
end

"""
    Bagging(model::SDM, bags::Vector)

Creates a baged model from an SDM by specifying the bags in advance.
"""
function Bagging(model::SDM, bags::Vector)
    bagged = Bagging(model, bags, [copy(model) for _ in eachindex(bags)])
    for i in eachindex(bagged.models)
        bagged.models[i].trained = false
    end
    return bagged
end

@testitem "A bagged model from a trained model is untrained" begin
    X, y, C = SDeMo.__demodata()
    sdm = SDM(RawData, NaiveBayes, X, y, C)
    train!(sdm)
    @test istrained(sdm)
    model = Bagging(sdm, 10)
    @test !istrained(model)
end

"""
    Bagging(model::SDM, n::Integer)

Creates a bag from SDM by giving the number of bags to create in the bagged model.
"""
function Bagging(model::SDM, n::Integer)
    bags = bootstrap(labels(model), features(model); n = n)
    return Bagging(model, bags)
end

"""
    outofbag(ensemble::Bagging; kwargs...)

This method returns the confusion matrix associated to the out of bag error,
wherein the succes in predicting instance *i* is calculated on the basis of all
models that have not been trained on *i*. The consensus of the different models
is a simple majority rule.

The additional keywords arguments are passed to `predict`.
"""
function outofbag(ensemble::Bagging; kwargs...)
    done_instances = Int64[]
    outcomes = Bool[]

    for instance in eachindex(labels(ensemble.model))
        valid_models = findall(x -> !(instance in x[1]), ensemble.bags)
        if !isempty(valid_models)
            push!(done_instances, instance)
            pred = [
                predict(ensemble.models[i], ensemble.model.X[:, instance]; kwargs...)
                    for
                    i in valid_models
            ]
            push!(outcomes, majority(pred))
        end
    end

    return ConfusionMatrix(outcomes, ensemble.model.y[done_instances])
end

"""
    bagfeatures!(ensemble::Bagging)

Bag the features of a bagged ensemble model, where each component model will by
default receive the ceiled square root of the total number of variables
accessible to the model.
"""
bagfeatures!(ensemble::Bagging) =
    bagfeatures!(ensemble, ceil(Int64, sqrt(length(variables(ensemble)))))

"""
    bagfeatures!(ensemble::Bagging, n::Integer)

Bag the features of a bagged ensemble model by ensuring that each model recives
exactly `n` features, drawn without replacement from the set of available
features.
"""
function bagfeatures!(ensemble::Bagging, n::Integer)
    for model in ensemble.models
        sampled_variables = StatsBase.sample(variables(model), n; replace = false)
        variables!(model, sampled_variables)
        model.trained = false
    end
    return ensemble
end

"""
    variables!(ensemble::Bagging, v::Vector{Int})

Sets the variable of the top-level model, and then sets the variables of each
model in the ensemble.
"""
function variables!(ensemble::Bagging, v::Vector{Int})
    variables!(ensemble.model, v)
    for model in models(ensemble)
        variables!(model, v)
    end
    return ensemble
end

@testitem "We can bag the features of an ensemble model (in un-trains the model)" begin
    X, y, C = SDeMo.__demodata()
    model = SDM(MultivariateTransform{PCA}, DecisionTree, X, y)
    ensemble = Bagging(model, 10)
    bagfeatures!(ensemble)
    @test !istrained(ensemble)
    for model in ensemble.models
        @test length(variables(model)) == ceil(Int64, sqrt(size(X, 1)))
        @test !istrained(model)
    end
end

"""
    majority(pred::Vector{Bool})

Returns the most common class in a list of binary predictions.
"""
majority(pred::Vector{Bool}) = sum(pred) > length(pred) // 2
majority(pred::BitVector) = sum(pred) > length(pred) // 2
export majority

"""
    classifier(model::Bagging)

Returns the classifier used by the model that is used as a template for the bagged model
"""
classifier(model::Bagging) = classifier(model.model)

"""
    transformer(model::Bagging)

Returns the transformer used by the model that is used as a template for the bagged model
"""
transformer(model::Bagging) = transformer(model.model)

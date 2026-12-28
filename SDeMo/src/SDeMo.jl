module SDeMo

using TestItems

import JSON
import StatsAPI
using Distributions
using LinearAlgebra
using MultivariateStats
using Random
using Statistics
using StatsBase

import OccurrencesInterface

import Tables
import Maxnet

# Demo data
include(joinpath("utilities", "demodata.jl"))

# Error handling
include("errors.jl")
export UntrainedModelError
# Types
include("models.jl")
export AbstractBoostedSDM, AbstractEnsembleSDM, AbstractSDM
export Classifier, Transformer
export SDM
export isgeoreferenced, istrained
export features, instance, labels, threshold, variables
export threshold!, variables!
export classifier, transformer
export classifier!, transformer!

# Hyper-parameters
include("hyperparameters.jl")
export hyperparameters, hyperparameters!

# Univariate transforms
include(joinpath("transformers", "univariate.jl"))
export RawData, ZScore

include(joinpath("transformers", "multivariate.jl"))
export MultivariateTransform
export KernelPCA, PCA, PPCA, Whitening

include(joinpath("transformers", "chainedtransform.jl"))
export ChainedTransform

# Naive Bayes
include(joinpath("classifiers", "naivebayes.jl"))
export NaiveBayes

# BIOCLIM
include(joinpath("classifiers", "bioclim.jl"))
export BIOCLIM

# Decision tree
include(joinpath("classifiers", "decisiontree.jl"))
export DecisionTree

# Maxent
include(joinpath("classifiers", "maxent.jl"))
export Maxent

# Shared functions for gradient descent
include("classifiers/shared-gradient-descent.jl")

# Logistic
include(joinpath("classifiers", "logistic.jl"))
export Logistic

# Neural network
include(joinpath("classifiers", "neuralnetwork.jl"))
export NeuralNetwork


# Bagging and ensembles
include(joinpath("ensembles", "bagging.jl"))
export Bagging, bagfeatures!, bootstrap, outofbag

include(joinpath("ensembles", "ensemble.jl"))
export Ensemble

include(joinpath("ensembles", "pipeline.jl"))
export models

# Boosting
include(joinpath("boosting", "adaboost.jl"))
export AdaBoost

# Calibration and correction
include(joinpath("calibration", "calibration.jl"))
export AbstractCalibration
export calibrate, correct

include(joinpath("calibration", "platt.jl"))
export PlattCalibration

include(joinpath("calibration", "isotonic.jl"))
export IsotonicCalibration

include(joinpath("calibration", "reliability.jl"))
export reliability

# Main pipeline
include("pipeline.jl")
export predict, reset!, train!

# Cross-validation code
include(joinpath("crossvalidation", "confusionmatrix.jl"))
export ConfusionMatrix

include(joinpath("crossvalidation", "crossvalidation.jl"))
export holdout, kfold, leaveoneout, montecarlo
export crossvalidate

include(joinpath("crossvalidation", "null.jl"))
export coinflip, constantnegative, constantpositive, noskill

include(joinpath("crossvalidation", "validation.jl"))
export fnr, fpr, tnr, tpr
export fdir, fomr, nlr, npv, plr, ppv
export accuracy, balancedaccuracy, f1, fscore
export dor, markedness, mcc, trueskill, κ
export gmean
export crossentropyloss
export ci
export brier

# Variable selection
include(joinpath("variables", "selection.jl"))
export VariableSelectionStrategy
export AllVariables, BackwardSelection, ForwardSelection, StrictVarianceInflationFactor,
    VarianceInflationFactor

# Conformal prediction
include("conformal.jl")
export Conformal, risklevel, risklevel!

# Explanations, etc
include(joinpath("explanations", "counterfactual.jl"))
export counterfactual

include(joinpath("explanations", "modelexplanations.jl"))
export ModelExplanation
export CeterisParibus, PartialDependence, PartialResponse, ShapleyMC
export explainmodel

include(joinpath("explanations", "featureimportance.jl"))
export PermutationImportance
export featureimportance

include(joinpath("explanations", "shapley.jl"))
export explain

include(joinpath("utilities", "show.jl"))
include(joinpath("utilities", "copy.jl"))
include(joinpath("utilities", "io.jl"))
export loadsdm, writesdm

include(joinpath("utilities", "varia.jl"))
export iqr

# Occurrences Interface support
include(joinpath("interfaces", "OccurrencesInterface.jl"))

# Old variable functions, these have ALL been replaced by better alternatives
include(joinpath("deprecated", "selection.jl"))
export backwardselection!, forwardselection!, noselection!
include(joinpath("deprecated", "vif.jl"))
export stepwisevif!, vif
include(joinpath("deprecated", "importance.jl"))
export variableimportance
include(joinpath("deprecated", "partialresponse.jl"))
export partialresponse

end # module SDeMo

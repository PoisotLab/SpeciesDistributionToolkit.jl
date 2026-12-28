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
include("utilities/demodata.jl")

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
include("transformers/univariate.jl")
export RawData, ZScore

include("transformers/multivariate.jl")
export MultivariateTransform
export KernelPCA, PCA, PPCA, Whitening

include("transformers/chainedtransform.jl")
export ChainedTransform

# Naive Bayes
include("classifiers/naivebayes.jl")
export NaiveBayes

# BIOCLIM
include("classifiers/bioclim.jl")
export BIOCLIM

# Decision tree
include("classifiers/decisiontree.jl")
export DecisionTree

# Maxent
include("classifiers/maxent.jl")
export Maxent

# Logistic
include("classifiers/shared-gradient-descent.jl")
export Logistic

# Logistic
include("classifiers/logistic.jl")
export Logistic

# Neural network
include("classifiers/neuralnetwork.jl")
export NeuralNetwork


# Bagging and ensembles
include("ensembles/bagging.jl")
export Bagging, bagfeatures!, bootstrap, outofbag

include("ensembles/ensemble.jl")
export Ensemble

include("ensembles/pipeline.jl")
export models

# Boosting
include("boosting/adaboost.jl")
export AdaBoost

# Calibration and correction
include("calibration/calibration.jl")
export AbstractCalibration
export calibrate, correct

include("calibration/platt.jl")
export PlattCalibration

include("calibration/isotonic.jl")
export IsotonicCalibration

include("calibration/reliability.jl")
export reliability

# Main pipeline
include("pipeline.jl")
export predict, reset!, train!

# Cross-validation code
include("crossvalidation/confusionmatrix.jl")
export ConfusionMatrix

include("crossvalidation/crossvalidation.jl")
export holdout, kfold, leaveoneout, montecarlo
export crossvalidate

include("crossvalidation/null.jl")
export coinflip, constantnegative, constantpositive, noskill

include("crossvalidation/validation.jl")
export fnr, fpr, tnr, tpr
export fdir, fomr, nlr, npv, plr, ppv
export accuracy, balancedaccuracy, f1, fscore
export dor, markedness, mcc, trueskill, κ
export gmean
export crossentropyloss
export ci
export brier

# Variable selection
include("variables/selection.jl")
export VariableSelectionStrategy
export AllVariables, BackwardSelection, ForwardSelection, StrictVarianceInflationFactor,
    VarianceInflationFactor

# Conformal prediction
include("conformal.jl")
export Conformal, risklevel, risklevel!

# Explanations, etc
include("explanations/counterfactual.jl")
export counterfactual

include("explanations/modelexplanations.jl")
export ModelExplanation
export CeterisParibus, PartialDependence, PartialResponse, ShapleyMC
export explainmodel

include("explanations/featureimportance.jl")
export PermutationImportance
export featureimportance

include("explanations/shapley.jl")
export explain

include("utilities/show.jl")
include("utilities/copy.jl")
include("utilities/io.jl")
export loadsdm, writesdm

include("utilities/varia.jl")
export iqr

# Occurrences Interface support
include("interfaces/OccurrencesInterface.jl")

# Old variable functions, these have ALL been replaced by better alternatives
include("deprecated/selection.jl")
export backwardselection!, forwardselection!, noselection!
include("deprecated/vif.jl")
export stepwisevif!, vif
include("deprecated/importance.jl")
export variableimportance
include("deprecated/partialresponse.jl")
export partialresponse

end # module SDeMo

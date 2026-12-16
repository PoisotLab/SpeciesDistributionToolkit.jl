# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## `v1.5.2` - 2026-12-16

- **added** a simplified interface for `interpolate` [#640]
- **added** DBSCAN to the `Clustering` extension

## `v1.5.1` - 2026-12-13

- **added** a method to interpolate based on the output of `projection` [#633]
- **added** docstrings to error types for non-matching bounding boxes
- **fixed** a bug where the tiles had the wrong `x` and `y` values [#635]

## `v1.5.0` - 2026-12-12

- **added** set operations on layers
- **added** an overload to `burnin` and `burnin!` to fill missing cells with a given value [#615]
- **added** an overload to `Base.show` to give more compact information about layers

## `v1.4.2` - 2026-04-01

- **added** functions to support shift and rotate
- **added** a function for quantile transfer

## `v1.4.1`

- **added** an overload for `reconstruct` to the `MultivariateStats` extension [#574]
- **added** overloads for `clamp` and `clamp!`
- **added** an overload for the `÷` operator
- **added** an overload for `Matrix` on a vector of layers
- **added** `reconcile` and `reconcile!` [#528]

## `v1.4.0`

- **added** errors when layers are not compatible (as opposed to failing an
  assertion)
- **added** support for smarter handling of projection data [#555]
- **fixed** a bug with the strides being sometimes used in the wrong order (extremely low severity)

## `v1.3.5`

- **added** the `centervalue` keyword argument to `slidingwindow` to pass the center value as a first argument to the function

## `v1.3.4`

- **improved** the performance of `slidingwindow`/`slidingwindow!`

## `v1.3.3`

- **added** a demonstration dataset with temperature
- **added** the correct handling of scale and offset data [#540]

## `v1.3.2`

- **added** a `Makie` compatibility entry for `0.24`

## `v1.3.1`

- **fixed** plotting support to use `Makie` instead of `MakieCore`

## `v1.3.0`

- **fixed** a deprecation in the syntax of MultivariateStats
- **added** the `reclassify` function to change layer values using rules [#407]
- **added** the `cellarea` function in replacement of `cellsize` [#416]

## `v1.2.2`

- **added** a Makie extension [#422]

## `v1.2.1`

- **improved** performance of looking up values based on coordinates by using binary search via `Base.Sort.searchsortedfirst` [#342]
- **added** (fixed) support for the `MultivariateStats` package through an extension (currently supporting PCA and variants, and whitening)
- **added** (back) `coarsen` [#347]

## `v1.2.0`

- **added** support for the `NeutralLandscapes` package through an extension (not currently supporting updaters) [#368]
- **removed** `Requires` as a dependency
- **changed** the Julia version to LTS (1.10)

## `v1.1.1`

- **added** an overload for clustering quality [#356]
- **added** an overload to transform a clustering result based on the vector of layers used to generate it [#357]

## `v1.1.0`

- **added** an extension for `Clustering` to support `kmeans` and `fuzzy_cmeans`
- **added** `burnin` and `burnin!` methods to write vectors into layers

## `v1.0.7`

- **added** support for the `⊻ ` operator
- **fixed** the `show` method for layers (especially when returning many) 

## `v1.0.6`

- **fixed** the export of the `interpolate!` method

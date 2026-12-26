# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## `v1.10.0` - 2026-12-26

- **updated** the CI workflows and added dependabot
- **added** Boyce continuous index [#549]

## `v1.9.7` - 2026-12-21

- **removed** `simplify` which is now exported by the polygons package [#645]
- **added** a method to `reproject` to use a layer [#641]

## `v1.9.6` - 2026-12-15

- **added** the option to load from STAC within a polygon [#629]
- **added** a method for `reproject` to take the output of `projection` [#637]
- **fixed** the documentation for `gainloss` [#628]
- **removed** `HTTP` and `ZipArchives` from top-level project, as they were not used anymore

## `v1.9.5` - 2026-08-29

- **added** a `Vector` overload to get multiple layers [#612]

## `v1.9.4` - 2026-08-27

- **fixed** the performance for masking

## `v1.9.3`

- **fixed** an issue where threading in polygon masking was causing slow down by invoking GDAL many times [#594]

## `v1.9.2`

- **fixed** a bug for masking layers with polygons with holes

## `v1.9.1` - 2026-04-09

- **added** a `getindex` method for a vector of layers and a vector of occurrences
- **improved** the "Getting started" tutorial [#583]
- **added** an overload for `explainmodel` [#582]
- **added** a method to get a layer from a polygon [#587]
- **added** a vignette for `reclassify`[#585]

## `v1.9.0`

- **added** a `boundingbox` method for SDMs
- **added** `Statistics` as a dependency
- **added** `variogram` for quick inspection of spatial auto-correlation [#566]
- **added** `tessellate` to generate a tiling
- **added** `mosaic` and `byzone` support for feature collection key aggregation
- **added** `spatialfold` to generate spatial validation folds based on a tiling [#548]

## `v1.8.2`

- **added** Makie extensions for bivariate and VSUP figures [#124]
- **added** `clamp` and `clamp!` for layers

## `v1.8.1`

- **added** a `MakieExtension` for graticules
- **changed** some internal projection operations to use the new `projection` function in SimpleSDMLayers [#557]
- **removed** an internal function that was essentially `boundingbox`

## `v1.8.0`

- **changed** a lot of the presentation of the documentation
- **added** a `crosshatch` function to generate hatching
- **added** support for conformal prediction from `SDeMo`
- **added** support for reprojection [#516]

## `v1.7.2`

- **fixed** the issue with missing coordinates in occurrences bbox [#409]

## `v1.7.1`

- **fixed** SDT level dispatch `boundingbox` for `MultiPolygon`s

## `v1.7.0`

- **added** Zenodo integration to get a DOI for each release

## `v1.6.3`

- **fixed** a bug where `SDMLayer`s could not be masked by a `FeatureCollection` [#477]

## `v1.6.2`

- **fixed** a bug where `AbstactOccurrenceCollection` could not be masked by a `FeatureCollection` [#476]

## `v1.6.1`

- **changed** `Phylopic` requirement to 1 [#430]

## `v1.6.0`

- **added** the `SimpleSDMPolygons` package [#417]

## `v1.5.1`

- **removed** the support for `SimpleSDMLayers` plotting (now handled in the package) [#422]
- **removed** the support for `OccurrencesInterface` plotting (now handled in the package) [#422]

## `v1.5.0`

- **replaced** the pseudo absences data by the `PseudoAbsences` package [#411]

## `v1.4.3`

- **improved** the performance of polygon masking with threading
- **added** a `mask` method for layers and polygons (in addition to `mask!` and similar to `trim`)
- **fixed** the `simplify`/`simplify!` functions to ensure that the first and last points are the same

## `v1.4.2`

- **added** an `openstreetmap` method (not exported) to get various GeoJSON limits from plan-text queries
- **added** a `simplify` and `simplify!` method to remove some complexity from OSM polygons
- **fixed** the vignettes so they don't use GADM

## `v1.4.1`

- **fixed** a bug where GeoJSON GADM files were not readable by `ZipFiles`
- **added** a dependency on `ZipArchives`
- **removed** a dependency on `ZipFile`

## `v1.4.0`

- **added** (preliminary) support for STAC via an extension

## `v1.3.2`

- **added** a method for `boundingbox` on a vector of abstract occurrences
- **added** methods for `latitude` and `longitude` on a vector of abstract occurrences

## `v1.3.1`

- **added** support for nightly in github actions
- **improved** the performance of pseudo-absence distance to event by making it threaded

## `v1.3.0`

- **changed** Julia requirement to LTS
- **changed** the github actions to work on LTS and latest release
- **added** support for `SpatialBoundaries` wombling through an extension
- **added** `SpatialBoundaries` version 0.2 *(WEAKDEP)*
- **added** tutorials for spatial boundaries and virtual species
- **improved** the CI time by preventing a run of the full test suite when testing SDT

## `v1.2.4`

- **improved** the performance of measuring distances from observed presence data

## `v1.2.3`

- **changed** the compat entry of `MakieCore` from `0.8` to `0.8, 0.9`

## `v1.2.2`

- **fixed** dispatch of masking a vector of layers using polygons to work on any
`Vector{<:SDMLayer}`

## `v1.2.1`

- **improved** the performance of masking a vector of layers using polygons

## `v1.2.0`

- **added** `SimpleSDMDatasets` version 1

## `v1.1.1`

- **fixed** issues with the download of some GADM files

## `v1.1.0`

- **added** `boundingbox` method to get the left, right, bottom, top coordinates of an object in WGS84

## `v1.0.0`

- **added** `OccurrencesInterface` version 1
- **added** `Fauxcurrences` version 1
- **added** `GBIF` version 1
- **added** `SDeMo` version 1

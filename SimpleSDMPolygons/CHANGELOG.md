# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## `v1.5.1` - 2026-12-27

- **removed** `HTTP` as a dependency [#673]
- **added** `URIs` as a dependency
- **increased** the compat entry for `CSV` to include `1` [#674]

## `v1.5.0` - 2026-12-24

- **added** `GeoBoundaries` as a dataset provider [#653]

## `v1.4.1` - 2026-12-21

- **added** the `tolerance` argument to `buffer` [#645]
- **added** the `wkt` function to write to WKT [#645]
- **added** the (now exported) `simplify` function
- **improved** tests and docstrings for `simplify` and `buffer`

## `v1.4.0` - 2026-12-19

- **added** support for `Line` and `MultiLine`
- **added** a `buffer` function to turn a `Line` or a `MultiLine` into a polygon
- **updated** the `Makie` extension to work with `Line` and `MultiLine`
- **updated** the docstrings for several key methods

## `v1.3.5` - 2026-09-08

- **updated** `JSON` dependency to `v1`

## `v1.3.4` - 2026-08-27

- **added** a `geojson` function to read a GeoJSON file [#503]

## `v1.3.3` - 2026-04-08

- **changed** the internal `OpenStreetMap` code to allow `type` and `layer` parameters
- **changed** the internal `OpenStreetMap` code to rely on the nominatim API geojson export [#589]

## `v1.3.2`

- **changed** the polygon generation from a boundingbox in order to generate more points when clipping [#567]

## `v1.3.1`

- **fixed** potential bugs when the intersection of polygons returned line strings or multi-lines
- **fixed** a bug that would prevent a collection containing an empty polygon from being plotted [#554]

## `v1.3.0`

- **added** `ESRI` as a data provider

## `v1.2.2`

- **fixed** bug where polygons initialized by coordinates don't have a CRS [#499]

## `v1.2.1`

- **added** support to clip features by a boundingbox
- **added** a `Polygon` constructor for tuples of coordinates

## `v1.2.0`

- **added** operations to add, subtract, invert, and intersect polygons

## `v1.1.4`

- **fixed** a bug where the `EPA` polygons where read with the wrong axis [#485]
- **fixed** a bug where the first feature in a plot did not take the keyword argument [#486]

## `v1.1.3`

- **added** unit tests to `Resolve` and `EPA`
- **fixed** the difference between `Bioregions` and `Ecoregions` [#482]
- **fixed** an issue with the `EPA` provider not getting the right level [#481]
- **fixed** the name of the `Resolve` provider [#480]

## `v1.1.2`

- **fixed** plotting support to use `Makie` instead of `MakieCore`

## `v1.1.1`

- **added** tests to a few polygon providers [#452]

## `v1.1.0`

- **added** `OneEarth` dataset of ecoregions [#442]
- **added** indexing of `FeatureCollections` by the "name" property, and arbitrary pairs of property keys/values [#449]
- **added** the `getproperty` method for `Feature`s
- **added** the `getname` method for `Feature`s (an alias for `getproperty(feat, "Name")`)
- **added** the `uniqueproperties` for `FeatureCollections` method

## `v1.0.5`

- **fixed** the GeoInterface for polygons

## `v1.0.4`

- **added** Makie support for `lines!`/`poly!` without axis argument

## `v1.0.3`

- **fixed** a typo in the `GADM` URL

## `v1.0.2`

- **added** support for `lines`/`lines!` in Makie
- **added** a `boundingbox` method

## `v1.0.1`

- **added** a `getpolygon` method which is more explicit than `downloader`
- **fixed** the overloading of methods from `SimpleSDMDatasets`

## `v1.0.0`

- Initial version of the package

# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## `v1.3.0` - 2026-12-27

- **changed** the compatibility of `julia` to `1.10`
- **added** `OccurrenceCollection` as a more generic type to handle vector of occurrences [#675]

## `v1.2.2`

- **changed** the compatibility of `JSON` to include `1`

## `v1.2.1`

- **fixed** plotting support to use `Makie` instead of `MakieCore`

## `v1.2.0`

- **added** built-in support for iteration on `Occurrences` [#460]
- **added** `0.10` as a supported `MakieCore` version [#458]

## `v1.1.1`

- **fixed** a bug in the data where some data are not in range [#432]
- **changed** the documentation to specificy that `elements` must return a `Vector` [#426]

## `v1.1.0`

- **added** an extension for Makie plots
- **added** a number of generated functions for vectors of abstract occurrences
- **added** the BFRO Class A data in `__demodata()`
- **added** indexing of `AbstractOccurrenceCollection`
- **added** the ability to load occurrences from JSON files
- **added** the ability to export occurrences to JSON files

## `v1.0.0`

- Initial release

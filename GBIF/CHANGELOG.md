# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## `v1.2.3` - 2026-12-27

- **changed** the compat entry for `julia` to `1.10`
- **changed** the compat entry for `HTTP` to `1, 2`
- **changed** the compat entry for `CSV` to `0.10, 1`

## `v1.2.2` - 2026-12-12

- **updated** most docstrings
- **removed** incomplete implementation of download creation

## `v1.2.1` - 2026-11-20

- **updated** reading from GBIF archives to use `DETECTED` as `PRESENT` 
- **added** a `force` keyword to `download` to re-download the dataset [#606]

## `v1.2.0`

- **silenced** the info messages for wrongly formatted dates in `_materialize`
- **added** a `format` keyword to `localarchive` and `download` to return in different types
- **added** support to read from a local GBIF archive (h/t @jeetsukumaran) [#504]
- **changed** the compat entry of `JSON` from `0.21` to `0.21, 1` [#508]

## `v1.1.1`

- **fixed** an issue where the delimiter was not properly infered by CSV [#501]
- **added** a `path` keyword to `GBIF.download` to store downloaded files in a specific path

## `v1.1.0`

- **added** support for the download API [#308]
- **added** dependencies on CSV and ZipArchives

## `v1.0.2`

- **fixed** an issue with the implementation of `elements` [#422]

## `v1.0.1`

- **removed** specific occurrences used in tests that are no longer relevant/archived

## `v1.0.0`

- **added** support for `OccurrencesInterface` at version 1

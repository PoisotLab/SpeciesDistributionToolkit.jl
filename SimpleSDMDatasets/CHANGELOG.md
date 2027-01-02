# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## `v1.1.0`

- **updated** julia compat to `1.10`
- **added** file locking to handle multiple processes dealing with the same file at once
- **added** `skipci` to `CHELSA1` tests (soft-deprecation)
- **added** tests for the `BiodiversityDataMapping` provider

## `v1.0.6`

- **deactivated** tests for `EarthEnv`
- **updated** URL for CHELSA v2.1

## `v1.0.5`

- **fixed** an issue in the key for Moss and Lichen landcover percentage from Copernicus

## `v1.0.4`

- **changed** the URL to CHELSA v2.1 BioClim variables URLs [#536]

## `v1.0.3`

- **fixed** a bug where the donwloadtype was not properly defined for future data [#389]

## `v1.0.2`

- **fixed** a bug where the wrong file path was returned from a zip [#379]

## `v1.0.1`

- **added** `@testitem` tests (with tags to skip some on CI) [#295]
- **fixed** issues with zip files by using `ZipArchives` instead of `ZipFile`

## `v1.0.0`

- **added** support for the [Copernicus Global Land Service](https://zenodo.org/records/3939050) landcover data [#324]

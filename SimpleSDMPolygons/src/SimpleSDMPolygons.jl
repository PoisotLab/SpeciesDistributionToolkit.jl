module SimpleSDMPolygons

const _data_storage_folders = first([
  Base.DEPOT_PATH...,
  homedir(),
])

const _POLYGON_PATH = get(ENV, "SDMLAYERS_PATH", joinpath(_data_storage_folders, "SimpleSDMPolygons"))
isdir(_POLYGON_PATH) || mkpath(_POLYGON_PATH)

using Downloads
using ZipArchives
using Proj
using GeoJSON
import URIs
using CSV, DataFrames
import JSON

using TestItems

const GJ = GeoJSON
import Shapefile as SF
import GeoInterface as GI
import ArchGDAL as AG

import SimpleSDMDatasets

const _GADM_MAX_LEVELS = Dict([r[Symbol("alpha-3")] => r.max_level for r in eachrow(CSV.read(joinpath(@__DIR__, "..", "assets", "GADM.csv"), DataFrame))])

const _ONEEARTH_CODES = Dict([r.Code => Dict("Region" => String(r.Region), "Subregion" => r.Subregion, "Name" => r.Name) for r in eachrow(CSV.read(joinpath(@__DIR__, "..", "assets", "OneEarth.csv"), DataFrame))])

include(joinpath("types", "datasets.jl"))
export PolygonDataset
export Bioregions, Countries, Ecoregions, Lakes, Land, Oceans, ParksAndProtected, Places

include(joinpath("types", "providers.jl"))
export PolygonProvider
export EPA, ESRI, GADM, GeoBoundaries, NaturalEarth, OneEarth, OpenStreetMap, Resolve

include(joinpath("types", "filetypes.jl"))

include(joinpath("types", "specifiers.jl"))
export PolygonData

include(joinpath("types", "geometry.jl"))
export Line, MultiLine, MultiPolygon, Polygon
export Feature, FeatureCollection
export getname, uniqueproperties

# These are overloaded from SimpleSDMDatasets
include(joinpath("overloads", "interface.jl"))
include(joinpath("overloads", "downloader.jl"))
include(joinpath("overloads", "keychecker.jl"))

# List of providers
include(joinpath("providers", "epa.jl"))
include(joinpath("providers", "esri.jl"))
include(joinpath("providers", "gadm.jl"))
include(joinpath("providers", "geoboundaries.jl"))
include(joinpath("providers", "naturalearth.jl"))
include(joinpath("providers", "oneearth.jl"))
include(joinpath("providers", "openstreetmap.jl"))
include(joinpath("providers", "resolve.jl"))

# Operations
include(joinpath("operations", "add.jl"))
include(joinpath("operations", "subtract.jl"))
include(joinpath("operations", "invert.jl"))
include(joinpath("operations", "clip.jl"))
include(joinpath("operations", "intersect.jl"))
export add, clip, intersect, invert, subtract

include(joinpath("operations", "simplify.jl"))
include(joinpath("operations", "buffer.jl"))
export buffer, simplify

"""
    getpolygon(pd::T, args...; kwargs...) where {T<:PolygonData}

This function returns any supported geometry from a given `PolygonData` provider. Arguments and keyword arguments vary for all polygon data providers, and are passed to the `downloader` function.
"""
getpolygon(pd::T, args...; kwargs...) where {T<:PolygonData} = SimpleSDMDatasets.downloader(pd, args...; kwargs...)
export getpolygon

include("wkt.jl")
export wkt

"""
    geojson(f::String)

Read a `json` file containing `geojson` data. This is the main mechanism to import your own polygon data into `SpeciesDistributionToolkit`.
"""
function geojson(f::String)
    if isfile(f)
        return SimpleSDMPolygons._polygonize(GJ.read(f))
    end
    throw(ArgumentError("The file $f does not exist or is not readable."))
end
export geojson

end # module PolygonInterface

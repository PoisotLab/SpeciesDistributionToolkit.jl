module STACExtension

using SpeciesDistributionToolkit
using STAC
import Downloads

"""
    _stac_asset_download(asset::STAC.Asset, store::Bool=true)

Returns the filepath for a downloaded STAC asset.
"""
function _stac_asset_download(asset::STAC.Asset, store::Bool=true)
     asset_url = asset.data.href
    # Step 2 - download the file if required
    filepath = tempname()
    if store
        savedir = joinpath(SimpleSDMDatasets._LAYER_PATH, "STAC", string(hash(asset_url)))
        if !ispath(savedir)
            mkpath(savedir)
        end
        fname = split(asset_url, "/")[end]
        filepath = joinpath(savedir, fname)
        if !isfile(filepath)
            Downloads.download(asset_url, filepath)
        end
    else
        Downloads.download(asset_url, filepath)
    end
    return filepath
end

"""
    SimpleSDMLayers.SDMLayer(asset::STAC.Asset; store::Bool=true, kwargs...)

Returns a full layer from a STAC asset, and optionally stores it. The `kwargs`
are passed to `SDMLayer`.
"""
function SimpleSDMLayers.SDMLayer(asset::STAC.Asset; store::Bool=true, kwargs...)
    filepath = _stac_asset_download(asset, store)
    L = SDMLayer(filepath; kwargs...)
    return L
end

"""
    SimpleSDMLayers.SDMLayer(asset::STAC.Asset, geom::G; store::Bool=true, kwargs...) where {G <: SimpleSDMPolygons.AbstractGeometry}

Returns a full layer from a STAC asset, and optionally stores it. The `kwargs`
are passed to `SDMLayer`. The layer is only read within the boundingbox of the
geometry, but it is _not_ masked.
"""
function SimpleSDMLayers.SDMLayer(asset::STAC.Asset, geom::G; store::Bool=true, kwargs...) where {G <: SimpleSDMPolygons.AbstractGeometry}
    filepath = _stac_asset_download(asset, store)
    L = SDMLayer(filepath; boundingbox(geom)..., kwargs...)
    return L
end

end
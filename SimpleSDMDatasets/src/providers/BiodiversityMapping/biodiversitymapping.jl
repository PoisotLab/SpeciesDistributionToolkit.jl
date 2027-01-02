const bdmap = [MammalRichness, AmphibianRichness, BirdRichness]
const BiodivMap = Union{bdmap...}

provides(::Type{BiodiversityMapping}, ::Type{T}) where {T <: BiodivMap} = true

url(::Type{BiodiversityMapping}) = "https://biodiversitymapping.org/"

blurb(::Type{BiodiversityMapping}) = md"""
Summary of the richness of different taxonomic groups at a 10x10 km resolution.

::: details Citation

Jenkins, C.N., Pimm, S.L., and Joppa, L.N. (2013). Global patterns of
terrestrial vertebrate diversity and conservation. Proc. Natl. Acad. Sci. U. S.
A. 110, E2602-10.

:::
"""

downloadtype(::RasterData{BiodiversityMapping, T}) where {T <: BiodivMap} = _zip

destination(::RasterData{BiodiversityMapping, T}; kwargs...) where {T <: BiodivMap} =
    joinpath(SimpleSDMDatasets._LAYER_PATH, string(BiodiversityMapping))

layers(::RasterData{BiodiversityMapping, MammalRichness}) = (
    "Mammals",
    "Carnivora",
    "Cetartiodactyla",
    "Chiroptera",
    "Eulipotyphla",
    "Marsupialia",
    "Primates",
    "Rodentia",
)

layers(::RasterData{BiodiversityMapping, AmphibianRichness}) = ("Amphibians", "Anura", "Caudata", "Gymnophiona")
layers(::RasterData{BiodiversityMapping, BirdRichness}) = ("Birds", "Passeriformes", "Psittaciformes", "Trochilidae")

function layerdescriptions(::RasterData{BiodiversityMapping, T}) where {T <: BiodivMap}
    layername = layers(RasterData(BiodiversityMapping, T))
    return Dict(l => l for l in layername)
end

function source(data::RasterData{BiodiversityMapping, T}; kwargs...) where {T <: BiodivMap}
    url = "https://biodiversitymapping.org/wp-content/uploads/2020/02/BiodiversityMapping_TIFFs_2019_03d14_revised.zip"
    filename = "BiodiversityMapping_TIFFs_2019_03d14_revised.zip"
    outdir = destination(data)
    return (; url, filename, outdir)
end

function layername(::RasterData{BiodiversityMapping, BirdRichness}; layer::String = "Birds")
    layer = layer == "Birds" ? "breeding_no_seabirds" : layer
    root = "BiodiversityMapping_TIFFs_2019_03d14/Birds"
    fname = "Richness_10km_Birds_v7_EckertIV_$(layer).tif"
    return joinpath(root, fname)
end

function layername(::RasterData{BiodiversityMapping, MammalRichness}; layer::String = "Mammals")
    layer = layer == "Mammals" ? "" : "_$(layer)"
    root = "BiodiversityMapping_TIFFs_2019_03d14/Mammals"
    fname = "Richness_10km_MAMMALS_mar2018_EckertIV$(layer).tif"
    return joinpath(root, fname)
end

function layername(::RasterData{BiodiversityMapping, AmphibianRichness}; layer::String = "Amphibians")
    layer = layer == "Amphibians" ? "" : "_$(layer)"
    root = "BiodiversityMapping_TIFFs_2019_03d14/Amphibians"
    fname = "Richness_10km_AMPHIBIANS_dec2017_EckertIV$(layer).tif"
    return joinpath(root, fname)
end

@testitem "We can get BiodiversityMapping data" begin
    out = SimpleSDMDatasets.downloader(RasterData(BiodiversityMapping, AmphibianRichness))
    @test isfile(first(out))
    @test out[2] ==
        SimpleSDMDatasets.filetype(RasterData(BiodiversityMapping, AmphibianRichness))
    @test contains(out[1], ".tif")
end

@testitem "A BiodiversityMapping provides the expected layers" begin
    @test SimpleSDMDatasets.provides(BiodiversityMapping, MammalRichness)
    @test SimpleSDMDatasets.provides(BiodiversityMapping, AmphibianRichness)
    @test SimpleSDMDatasets.provides(BiodiversityMapping, BirdRichness)
end

@testitem "A BiodiversityMapping has a valid url" begin
    @test SimpleSDMDatasets.url(BiodiversityMapping) == "https://biodiversitymapping.org/"
end

@testitem "A BiodiversityMapping has a Markdown blurb" begin
    desc = SimpleSDMDatasets.blurb(BiodiversityMapping)
    @test desc isa SimpleSDMDatasets.Markdown.MD
    @test contains(string(desc), "Jenkins, C.N.")
end

@testitem "A BiodiversityMapping dataset has a zip downloadtype" begin
    for T in (MammalRichness, AmphibianRichness, BirdRichness)
        @test SimpleSDMDatasets.downloadtype(RasterData(BiodiversityMapping, T)) == SimpleSDMDatasets._zip
    end
end

@testitem "We can get the destination path for BiodiversityMapping" begin
    expected = joinpath(SimpleSDMDatasets._LAYER_PATH, string(BiodiversityMapping))
    for T in (MammalRichness, AmphibianRichness, BirdRichness)
        @test SimpleSDMDatasets.destination(RasterData(BiodiversityMapping, T)) == expected
    end
end

@testitem "We can list the layers for each BiodiversityMapping dataset" begin
    @test "Mammals" in SimpleSDMDatasets.layers(RasterData(BiodiversityMapping, MammalRichness))
    @test "Amphibians" in SimpleSDMDatasets.layers(RasterData(BiodiversityMapping, AmphibianRichness))
    @test "Birds" in SimpleSDMDatasets.layers(RasterData(BiodiversityMapping, BirdRichness))
end

@testitem "We can get layer descriptions for BiodiversityMapping" begin
    for T in (MammalRichness, AmphibianRichness, BirdRichness)
        data = RasterData(BiodiversityMapping, T)
        desc = SimpleSDMDatasets.layerdescriptions(data)
        @test desc isa Dict
        @test Set(keys(desc)) == Set(SimpleSDMDatasets.layers(data))
        @test all(k == v for (k, v) in desc)
    end
end

@testitem "We can get the source metadata for BiodiversityMapping" begin
    data = RasterData(BiodiversityMapping, MammalRichness)
    src = SimpleSDMDatasets.source(data)
    @info src
    @test src.url ==
        "https://biodiversitymapping.org/wp-content/uploads/2020/02/BiodiversityMapping_TIFFs_2019_03d14_revised.zip"
    @test src.filename == "BiodiversityMapping_TIFFs_2019_03d14_revised.zip"
    @test src.outdir == SimpleSDMDatasets.destination(data)
end

@testitem "We can resolve the layername for BirdRichness" begin
    data = RasterData(BiodiversityMapping, BirdRichness)
    @test SimpleSDMDatasets.layername(data) == joinpath(
        "BiodiversityMapping_TIFFs_2019_03d14/Birds",
        "Richness_10km_Birds_v7_EckertIV_breeding_no_seabirds.tif",
    )
    @test SimpleSDMDatasets.layername(data; layer = "Passeriformes") == joinpath(
        "BiodiversityMapping_TIFFs_2019_03d14/Birds",
        "Richness_10km_Birds_v7_EckertIV_Passeriformes.tif",
    )
end

@testitem "We can resolve the layername for MammalRichness" begin
    data = RasterData(BiodiversityMapping, MammalRichness)
    @test SimpleSDMDatasets.layername(data) == joinpath(
        "BiodiversityMapping_TIFFs_2019_03d14/Mammals",
        "Richness_10km_MAMMALS_mar2018_EckertIV.tif",
    )
    @test SimpleSDMDatasets.layername(data; layer = "Carnivora") == joinpath(
        "BiodiversityMapping_TIFFs_2019_03d14/Mammals",
        "Richness_10km_MAMMALS_mar2018_EckertIV_Carnivora.tif",
    )
end

@testitem "We can resolve the layername for AmphibianRichness" begin
    data = RasterData(BiodiversityMapping, AmphibianRichness)
    @test SimpleSDMDatasets.layername(data) == joinpath(
        "BiodiversityMapping_TIFFs_2019_03d14/Amphibians",
        "Richness_10km_AMPHIBIANS_dec2017_EckertIV.tif",
    )
    @test SimpleSDMDatasets.layername(data; layer = "Anura") == joinpath(
        "BiodiversityMapping_TIFFs_2019_03d14/Amphibians",
        "Richness_10km_AMPHIBIANS_dec2017_EckertIV_Anura.tif",
    )
end

@testitem "We can get BiodiversityMapping MammalRichness data" begin
    data = RasterData(BiodiversityMapping, MammalRichness)
    for layer in layers(data)
        out = downloader(data; layer)
        @test isfile(first(out))
        @test out[2] == SimpleSDMDatasets.filetype(data)
        @test contains(out[1], ".tif")
    end
end

@testitem "We can get BiodiversityMapping AmphibianRichness data" begin
    data = RasterData(BiodiversityMapping, AmphibianRichness)
    for layer in layers(data)
        out = downloader(data; layer)
        @test isfile(first(out))
        @test out[2] == SimpleSDMDatasets.filetype(data)
        @test contains(out[1], ".tif")
    end
end

@testitem "We can get BiodiversityMapping BirdRichness data" begin
    data = RasterData(BiodiversityMapping, BirdRichness)
    for layer in layers(data)
        out = downloader(data; layer)
        @test isfile(first(out))
        @test out[2] == SimpleSDMDatasets.filetype(data)
        @test contains(out[1], ".tif")
    end
end

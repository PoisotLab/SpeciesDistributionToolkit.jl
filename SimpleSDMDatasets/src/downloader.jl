"""
    _atomic_write(f, target_path)

Execute `f(tmp_path)` to write data into a temporary file located in the same
directory as `target_path`, then atomically rename it to `target_path`.

If `f` throws an error, the temporary file is removed before the error is
rethrown.
"""
function _atomic_write(f::Function, target_path::AbstractString)
    # Create the temporary file in the target directory so mv is an atomic rename
    parent_dir = dirname(target_path)
    isdir(parent_dir) || mkpath(parent_dir)

    tmp_path, tmp_io = mktemp(parent_dir; cleanup = false)
    close(tmp_io)

    try
        f(tmp_path)
        mv(tmp_path, target_path; force = true)
    catch
        rm(tmp_path; force = true)
        rethrow()
    end

    return target_path
end

"""
    _get_file_from_zip(layer_file, zip_file, dir)

Extract `layer_file` from `zip_file` inside `dir` using a per-file process lock
and an atomic write, and return `layer_file`.

If the target file already exists in `dir`, extraction is skipped and
`layer_file` is returned immediately.
"""
function _get_file_from_zip(
    layer_file::AbstractString,
    zip_file::AbstractString,
    dir::AbstractString,
)
    # Fast path: avoid acquiring a lock if the file already exists
    target_path = joinpath(dir, layer_file)
    isfile(target_path) && return layer_file

    # Acquire a process-level lock specific to the target file
    lock_path = target_path * ".lock"

    # Create the parent directory if the lock file is in a nested folder
    if !ispath(dirname(lock_path))
        mkpath(dirname(lock_path))
    end

    Pidfile.mkpidlock(lock_path) do
        # Re-check after acquiring the lock in case another process extracted it
        isfile(target_path) && return layer_file

        # Read the archive bytes into memory (read closes the file immediately)
        zip_path = joinpath(dir, zip_file)
        zip_archive = ZipArchives.ZipReader(read(zip_path))

        # Extract only the requested entry if it exists in the archive
        if layer_file in ZipArchives.zip_names(zip_archive)
            _atomic_write(target_path) do tmp_path
                # Stream the entry directly to disk to avoid allocating it in memory
                ZipArchives.zip_openentry(zip_archive, layer_file) do entry_io
                    open(tmp_path, "w") do out
                        write(out, entry_io)
                    end
                end
            end
        end
    end

    return layer_file
end


"""
    _generic_downloader(url, fnm, dir, layer_file, zip, ft, bn, cr)

Download `fnm` from `url` into `dir` using a per-file process lock and an atomic
write. If `zip` is `true`, extract `layer_file` from the downloaded archive.

Return a tuple `(filepath, ft, bn, cr)`.
"""
function _generic_downloader(url, fnm, dir, layer_file, zip, ft, bn, cr)
    # Remove the package name from the path strings if present
    url = _drop_package_name_from_path(url)
    fnm = _drop_package_name_from_path(fnm)
    dir = _drop_package_name_from_path(dir)

    # Check for path existence
    isdir(dir) || mkpath(dir)

    # Download with a double-checked lock and atomic rename
    target_path = joinpath(dir, fnm)
    if !isfile(target_path)
        lock_path = target_path * ".lock"
        Pidfile.mkpidlock(lock_path) do
            if !isfile(target_path)
                _atomic_write(target_path) do tmp_path
                    Downloads.download(url, tmp_path)
                end
            end
        end
    end

    # Check for the fileinfo
    if zip
        _get_file_from_zip(layer_file, fnm, dir)
        fnm = layer_file
    end

    # Return everything as a tuple
    return (
        joinpath(dir, fnm),
        ft,
        bn,
        cr,
    )
end

function _drop_package_name_from_path(path)
    # Module name with a dot
    _target = "$(@__MODULE__)."
    path = replace(path, _target => "")
    path = replace(path, lowercase(_target) => "")
    path = replace(path, uppercase(_target) => "")
    return path
end

"""
    SimpleSDMDatasets.downloader

...
"""
function downloader(
    data::RasterData{P, D};
    kwargs...,
) where {P <: RasterProvider, D <: RasterDataset}
    keychecker(data; kwargs...)
    url, fnm, dir = SimpleSDMDatasets.source(data; kwargs...)
    layer_file = SimpleSDMDatasets.layername(data; kwargs...)
    zip = isequal(_zip)(SimpleSDMDatasets.downloadtype(data))
    ft = SimpleSDMDatasets.filetype(data)
    bn = SimpleSDMDatasets.bandnumber(data; kwargs...)
    cr = SimpleSDMDatasets.crs(data)
    return _generic_downloader(url, fnm, dir, layer_file, zip, ft, bn, cr)
end

function downloader(
    data::RasterData{P, D},
    future::Projection{S, M};
    kwargs...,
) where {P <: RasterProvider, D <: RasterDataset, S <: FutureScenario, M <: FutureModel}
    keychecker(data, future; kwargs...)
    url, fnm, dir = SimpleSDMDatasets.source(data, future; kwargs...)
    layer_file = SimpleSDMDatasets.layername(data, future; kwargs...)
    zip = isequal(_zip)(SimpleSDMDatasets.downloadtype(data, future))
    ft = SimpleSDMDatasets.filetype(data, future)
    bn = SimpleSDMDatasets.bandnumber(data, future; kwargs...)
    cr = SimpleSDMDatasets.crs(data, future)
    return _generic_downloader(url, fnm, dir, layer_file, zip, ft, bn, cr)
end

@testitem "We can get a WC2 BC layer from the future" tags = [:skipci] begin
    provider = RasterData(WorldClim2, BioClim)
    future = Projection(SSP126, MIROC6)
    a, b, c = SimpleSDMDatasets.downloader(provider; layer = 1)
    @test contains(a, "tif")
    @test b == SimpleSDMDatasets._tiff
    a, b, c = SimpleSDMDatasets.downloader(provider, future; layer = 1)
    @test contains(a, "tif")
    @test b == SimpleSDMDatasets._tiff
end

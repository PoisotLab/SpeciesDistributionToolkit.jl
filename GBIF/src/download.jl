"""
    _io_from_archive(path::AbstractString)

Open a compressed GBIF occurrence archive and return an `IOBuffer` for the
occurrence table. Supports both the GBIF "Simple" archive format and the "Darwin
Core" (DwC) archive download layout.

The `path` argument points to a (`.zip`) file. This function returns an
`IOBuffer`, an in-memory byte stream of the selected occurrence table.
"""
function _io_from_archive(path::AbstractString)::IOBuffer
    if ~isfile(path)
        throw(ArgumentError("The file $path does not exist"))
    end
    zip_archive = ZipArchives.ZipReader(read(path))
    filenames = ZipArchives.zip_names(zip_archive)
    entry_name = "occurrence.txt" in filenames ? "occurrence.txt" : filenames[1]
    entry = ZipArchives.zip_readentry(zip_archive, entry_name)
    return IOBuffer(entry)
end

"""
    _csv_from_archive(path::AbstractString)

Parse a GBIF occurrence archive at `path` into a `CSV.File`. Internally, this
calls `_io_from_archive` to get the occurrences table from a "Simple" or "DwC"
archive.

This output can be passed to `DataFrame` if the package is loaded by the user.
"""
function _csv_from_archive(path::AbstractString)
    content = _io_from_archive(path)
    return CSV.File(content; delim=('\t'))
end

"""
    localarchive(path::AbstractString, T::Type=OccurrencesInterface.Occurrences)

Convert a GBIF occurrence archive into an object. This function is equivalent to
`GBIF.download` but works from a _local_ copy of any archive. The second
argument is a type, which defaults to `Occurrences`. Currently, `CSV.File` is
also supported, to read into a `DataFrame`.
"""
function localarchive(path::AbstractString, T::Type=OccurrencesInterface.Occurrences)
    csv = _csv_from_archive(path)
    records = GBIF._materialize(T, csv)
    return records
end

"""
    download(key, ::Type; path=nothing, force::Bool=false)

Download the GBIF occurrence download archive for the given `key` (or DOI),
extract and return the parsed records as `Occurrences`. The `key`
(`AbstractString`) is a GBIF download key such as `"0012345-240613123456789"`,
or a DOI such as `"10.15468/dl.abcd12"`. If a DOI is provided, it is first
resolved to the corresponding GBIF download key.

The `path` keyword (defaults to `nothing`) can be used to specify where the
files will be downloaded. The default is the working directory. If the `path`
does not exist, it will be created using `mkpath`. The intended use-case is to
put the downloaded files in a git-ignored folder.

The second positional argument is a type, which defaults to `Occurrences`.
Currently, `CSV.File` is also supported, to read into a `DataFrame`. Internally,
this function uses `localarchive` to read the data.

The `force` argument (default to `false`) can be used to re-download the
dataset, rather than reading it from the disk directly.
"""
function download(key::AbstractString, T::Type=OccurrencesInterface.Occurrences; path=nothing, force::Bool=false)
    # If this is a DOI, we start by getting the correct key
    if contains(key, "/dl.")
        key = GBIF.doi(key)["key"]
    end
    # If the files go in a specific path, we will handle this here, by creating
    # the path if it does not exist, and by making sure this path is added to
    # the archive.
    archive = isnothing(path) ? "$(key).zip" : joinpath(path, "$(key).zip")
    if !ispath(dirname(archive))
        mkpath(dirname(archive))
    end
    # Now we look at whether the file already exists. If it does not exist or if
    # we have forced the download, we will re-download the dataset
    if (!isfile(archive))|(!force)
        request_url = GBIF.gbifurl * "occurrence/download/request/$(key)"
        dl_req = HTTP.get(request_url)
        if dl_req.status == 200
            open(archive, "w") do f
                return write(f, dl_req.body)
            end
        end
    end
    return GBIF.localarchive(archive, T)
end

"""
    _materialize(::Type{CSV.File}, records::CSV.File)

This is used internally to turn a series of records into something that can be
represented as a CSV.
"""
_materialize(::Type{CSV.File}, records::CSV.File) = records

"""
    _materialize(::Type{OccurrencesInterface.Occurrences}, records::CSV.File)

This is used internally to turn a series of records into something that can be
represented as a collection of occurrences.
"""
function _materialize(::Type{OccurrencesInterface.Occurrences}, records::CSV.File)
    return OccurrencesInterface.Occurrences(
        GBIF._materialize.(OccurrencesInterface.Occurrence, records)
    )
end

const _CSVRowMaterializer = isdefined(CSV, :FileRow) ? CSV.FileRow : CSV.Row

"""
    _materialize(::Type{OccurrencesInterface.Occurrence}, row::CSV.Row)

This is used internally to turn ROWS of a csv files into occurrences.
"""
function _materialize(::Type{OccurrencesInterface.Occurrence}, row::_CSVRowMaterializer)
    date = missing
    if !ismissing(row.eventDate)
        try
            date = Dates.DateTime(replace(row.eventDate, "Z" => ""))
        catch
            nothing
        end
    end
    place = if ismissing(row.decimalLatitude) || ismissing(row.decimalLongitude)
        missing
    else
        (row.decimalLongitude, row.decimalLatitude)
    end
    whatis = if !ismissing(row.scientificName)
        row.scientificName
    elseif !ismissing(row.verbatimScientificName)
        row.verbatimScientificName
    else
        "Unknown taxon"
    end
    return OccurrencesInterface.Occurrence(;
        presence=row.occurrenceStatus in ("PRESENT", "DETECTED"),
        what=whatis,
        when=date,
        where=place,
    )
end

"""
    doi(doi::String)

Returns the information of a download request by its DOI. This is useful to see
the original query, but also to get the dataset ID.
"""
function doi(doi::String)
    request_url = GBIF.gbifurl * "occurrence/download/$doi"
    request_resp = HTTP.get(request_url)#; headers = GBIF.apiauth())
    if request_resp.status == 200
        return JSON.parse(String(request_resp.body))
    end
end

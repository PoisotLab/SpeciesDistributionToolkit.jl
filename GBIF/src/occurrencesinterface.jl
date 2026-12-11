"""
    OccurrencesInterface.entity(record::GBIFRecord)

This returns the entity (the taxon name) associated to a GBIF record. This is
part of the support for the `OccurrencesInterface` interface.
"""
function OccurrencesInterface.entity(record::GBIFRecord)
    return record.taxon.name
end

"""
    OccurrencesInterface.place(record::GBIFRecord)

This returns a tuple (lon, lat) associated to a GBIF record. If either are
missing, we return missing. This is part of the support for the
`OccurrencesInterface` interface.
"""
function OccurrencesInterface.place(record::GBIFRecord)
    if ismissing(record.longitude) | ismissing(record.latitude)
        return missing
    end
    return (record.longitude, record.latitude)
end

"""
    OccurrencesInterface.date(record::GBIFRecord)

This returns the date associated to a GBIF record, unless it is missing. This is
part of the support for the `OccurrencesInterface` interface.
"""
function OccurrencesInterface.date(record::GBIFRecord)
    if ismissing(record.date)
        return missing
    end
    return record.date
end

"""
    OccurrencesInterface.presence(record::GBIFRecord)

This returns a Boolean representing whether the GBIF record is associated to a
presence. This is part of the support for the `OccurrencesInterface` interface.
"""
function OccurrencesInterface.presence(record::GBIFRecord)
    return record.presence
end

"""
    OccurrencesInterface.elements(records::GBIFRecords)

Returns all records in a collection as a series of occurrences. This is part of
the support for the `OccurrencesInterface` interface.
"""
function OccurrencesInterface.elements(records::GBIFRecords)
    return collect(GBIFRecord, records)
end

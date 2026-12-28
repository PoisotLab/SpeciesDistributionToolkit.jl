"""
    AbstractOccurrence

Other types describing a single observation should be sub-types of this.
Occurrences are always defined as a single observation of a single species.
"""
abstract type AbstractOccurrence end

"""
    AbstractOccurrenceCollection

Other types describing multiple observations can be sub-types of this.
Occurrences collections are a way to collect multiple observations of
arbitrarily many species.
"""
abstract type AbstractOccurrenceCollection end

"""
    OccurrenceCollection

An occurrence collection is either any abstract occurrence collection, or _as a
fallback_, any vector whose internal elements are abstract occurrences. Because
the interface methods will dispatch on this where appropriate, it is generally
enough to ensure that your custom type is an abstract occurrence. Conversely,
adding a dispatch on `OccurrenceCollection` will ensure that vectors of your own
types are compatible with the package (as long as they implement the core
methods).
"""
const OccurrenceCollection = Union{AbstractOccurrenceCollection, AbstractVector{<:AbstractOccurrence}}

"""
    Occurrence

This is a sub-type of `AbstractOccurrence`, with the following types:

- `what` - species name, defaults to `""`
- `presence` - a boolean to mark the presence of the species, defaults to `true`
- `where` - a tuple giving the location as longitude,latitude in WGS84, or `missing`, defaults to `missing`
- `when` - a `DateTime` giving the date of observation, or `missing`, defaults to `missing`

When the interface is properly implemented for any type that is a sub-type of
`AbstractOccurrence`, there is an `Occurrence` object can be created directly
with *e.g.* `Occurrence(observation)`. There is, similarly, an automatically
implemented `convert` method.
"""
Base.@kwdef mutable struct Occurrence <: AbstractOccurrence
    what::String = ""
    presence::Bool = true
    where::Union{Missing,Tuple{<:AbstractFloat,<:AbstractFloat}} = missing
    when::Union{Missing,DateTime} = missing
end

@testitem "We can construct an occurrence" begin
    using Dates
    occ = Occurrence("species_sp", true, (rand(), rand()), Dates.now())
    @test occ.what == "species_sp"
end

"""
    Occurrences

This is a sub-type of `AbstractOccurrenceCollection`. No default value.
"""
mutable struct Occurrences <: AbstractOccurrenceCollection
    records::Vector{Occurrence}
end
Occurrences(occ::Occurrence...) = Occurrences([occ...])

@testitem "We can construct a series of occurrences" begin
    using Dates
    occ = Occurrence("speciessp", true, (rand(), rand()), Dates.now())
    occs = Occurrences([deepcopy(occ) for _ in 1:10])
    @test occs isa Occurrences
end

"""
    Occurrence(t::T) where {T<:AbstractOccurrence}

Given a type that is a subtype of `AbstractOccurrence`, constructs an
`Occurrence` object *using the methods in the interface*. This should not be
overloaded in other packages.
"""
function Occurrence(t::T) where {T<:AbstractOccurrence}
    return Occurrence(
        entity(t),
        presence(t),
        place(t),
        date(t)
    )
end

Base.convert(::Type{Occurrence}, o::T) where {T<:AbstractOccurrence} = Occurrence(o)

@testitem "We have correctly implemented OccurrenceCollection" begin
    # Define a dummy occurrence type for the tests
    struct MockOccurrence <: AbstractOccurrence
        species::String
    end

    # Example function that uses the type union
    count_items(oc::OccurrenceCollection) = length(oc)

    # Create test data without a custom collection type
    single_item = MockOccurrence("Quercus alba")
    item_vector = [single_item, MockOccurrence("Acer saccharum")]
    item_subarray = view(item_vector, 1:1)
    invalid_vector = ["string", "vector"]

    # Type validaty (positive)
    @test item_vector isa OccurrenceCollection
    @test item_subarray isa OccurrenceCollection

    # Type validity (negative)
    @test !(single_item isa OccurrenceCollection)
    @test !(invalid_vector isa OccurrenceCollection)

    # Dispatch
    @test count_items(item_vector) == 2
    @test count_items(item_subarray) == 1

    # Method error
    @test_throws MethodError count_items(single_item)
    @test_throws MethodError count_items(invalid_vector)
end

using SpeciesDistributionToolkit
import StatsBase

"""
    _boyce_internal(E::AbstractVector{<:Real}, P::AbstractVector{<:Real}; w::Float64 = 0.1, n::Int = 100)

Calculates the Continuous Boyce Index (CBI). This is the internal loop where
all of the heavy lifting occurs. Vectors are pre-sorted and the calculations
does not allocate additional memory, making it efficient even for larger
vectors.

The two positional arguments are both vectors of `Real`, `E` is the predicted
habitat suitability (more generally, the SDM score), and `P` is the predicted
habitat suitability for _presence_ locations. The continuous Boyce index is
conceptually similar to calibration, but uses onl ypresence data.

The keywords regulate the behavior of the window. The number of bins is `n=100`,
and the width of the window _relative to the range of the predicted scores_ is `w=0.1`.

This function returns a `NamedTuple` with the `cbi`, the center of the windows for
evaluation (`suitability`, note that this is _not_ the average of the scores within
the window), and the `ratio` of predicted to expected within each window.
"""
function _boyce_internal(E::AbstractVector{<:Real}, P::AbstractVector{<:Real}; w::Float64 = 0.1, n::Int = 100)
    isempty(P) && error("No valid presence values provided.")
    isempty(E) && error("No valid expected/background values provided.")

    # Sort the vectors upfront so we can simplify the loops later
    sorted_e = sort!(collect(Float64, E))
    sorted_p = sort!(collect(Float64, P))

    # Express the width as a proportion of the range of the values
    min_val, max_val = sorted_e[1], sorted_e[end]
    w = w * (max_val - min_val)

    # This is the BEGINING of each range
    lowers = range(min_val, stop = max_val - w, length = n)

    # We pre-compute 1/n for the expected and observed values
    inv_n_expected = 1.0 / length(sorted_e)
    inv_n_presences = 1.0 / length(sorted_p)

    # Pre-allocate output vectors
    pe_ratios = Vector{Float64}(undef, n)
    valid_hs = Vector{Float64}(undef, n)
    n_valid = 0

    @inbounds for (i, l) in enumerate(lowers)
        # Upper bound
        u = l + w

        # The upper bound is included strictly only on the final bin
        is_last = (i == n)

        # We get the index of the beginning and end of range, and so we also get
        # the range membership
        e_lo = Base.searchsortedfirst(sorted_e, l)
        e_hi = is_last ? Base.searchsortedlast(sorted_e, u) : Base.searchsortedfirst(sorted_e, u) - 1
        e_count = e_hi - e_lo + 1

        # We ONLY report something if the range of expected values is not 0 --
        # otherwise there is no reference value to compare to
        if e_count > 0
            p_lo = Base.searchsortedfirst(sorted_p, l)
            p_hi = is_last ? Base.searchsortedlast(sorted_p, u) : Base.searchsortedfirst(sorted_p, u) - 1
            p_count = p_hi - p_lo + 1

            # We have found one valid split, so we add the results directly to
            # the next empty place in the output vector
            n_valid += 1
            pe_ratios[n_valid] = (p_count * inv_n_presences) / (e_count * inv_n_expected)
            valid_hs[n_valid] = l + 0.5 * w
        end
    end

    # When all of the bins are done, we ned to resize the vector, as it may not
    # be entirely filled depending on the distribution of expected values
    resize!(pe_ratios, n_valid)
    resize!(valid_hs, n_valid)

    # The CBI itself is the spearman correlation
    cbi = StatsBase.corspearman(valid_hs, pe_ratios)

    # We also return some additional values, including the suitabities and
    # ratios
    return (cbi = cbi, suitability = valid_hs, ratio = pe_ratios)
end

"""
    cbi(suitability::SDMLayer{R}, records::T; kwargs...) where {R <: Real, T <: AbstractOccurrenceCollection}

Calculates the Continuous Boyce Index (CBI) using an `SDMLayer` of predicted
suitability values, which must be a `Real`, and an `AbstractOccurrenceCollection`.

The keywords regulate the behavior of the window. The number of bins is `n=100`,
and the width of the window _relative to the range of the predicted scores_ is `w=0.1`.

This function returns a `NamedTuple` with the `cbi`, the center of the windows for
evaluation (`suitability`, note that this is _not_ the average of the scores within
the window), and the `ratio` of predicted to expected within each window.
"""
function cbi(suitability::SDMLayer{R}, records::T; kwargs...) where {R <: Real, T <: AbstractOccurrenceCollection}
    E = values(suitability)
    P = suitability[presences(records)]
    return SpeciesDistributionToolkit._boyce_internal(E, P; kwargs...)
end

"""
    cbi(suitability::SDMLayer{<:Real}, records::SDMLayer{Bool}; kwargs...)

Calculates the continuous Boyce index (CBI) using an `SDMLayer` of predicted
suitability values and a layer of occurrences (`SDMLayer{Bool}`) where `true`
indicates presence.

The keywords regulate the behavior of the window. The number of bins is `n=100`,
and the width of the window _relative to the range of the predicted scores_ is `w=0.1`.

This function returns a `NamedTuple` with the `cbi`, the center of the windows for
evaluation (`suitability`, note that this is _not_ the average of the scores within
the window), and the `ratio` of predicted to expected within each window.
"""
function cbi(suitability::SDMLayer{<:Real}, records::SDMLayer{Bool}; kwargs...)
    E = values(suitability)
    P = values(mask(suitability, nodata(records, false)))
    return SpeciesDistributionToolkit._boyce_internal(E, P; kwargs...)
end

@testitem "We can get the continuous Boyce index from a SDMLayer{Bool}" begin
    # Build a small 10x10 prediction layer with suitability increasing along rows
    grid = repeat(range(0.0, 1.0, length = 10), 1, 10)
    pred = SDMLayer(grid; x = (0.0, 1.0), y = (0.0, 1.0))

    # Presences in high-suitability cells (rows 8-10)
    bool_grid = fill(false, 10, 10)
    bool_grid[8:10, :] .= true
    pres_layer = SDMLayer(bool_grid; x = (0.0, 1.0), y = (0.0, 1.0))

    res_bool = cbi(pred, pres_layer; w = 0.2, n = 20)

    # Compare directly against the vector method
    expected_vec = vec(grid)
    presence_vec = vec(grid[bool_grid])
    res_vec = SpeciesDistributionToolkit._boyce_internal(expected_vec, presence_vec; w = 0.2, n = 20)

    @test res_bool.cbi ≈ res_vec.cbi
    @test res_bool.suitability ≈ res_vec.suitability
    @test res_bool.ratio ≈ res_vec.ratio
    @test res_bool.cbi > 0.8
end

@testitem "We can get the continuous Boyce index from an AbstractOccurrenceCollection" begin
    grid = repeat(range(0.0, 1.0, length = 10), 1, 10)
    pred = SDMLayer(grid; x = (0.0, 1.0), y = (0.0, 1.0))

    # Create Occurrences at high-suitability coordinates but also introduces absences
    occs = Occurrences([
        Occurrence(; what="species", presence=true, where=(0.2, 0.05)),
        Occurrence(; what="species", presence=true, where=(0.5, 0.15)),
        Occurrence(; what="species", presence=false, where=(0.1, 0.1)),
        Occurrence(; what="species", presence=true, where=(0.8, 0.25)),
        Occurrence(; what="species", presence=true, where=(0.3, 0.05)),
    ])

    res_occ = cbi(pred, occs; w = 0.2, n = 20)

    @test res_occ isa NamedTuple
    @test haskey(res_occ, :cbi)
    @test haskey(res_occ, :suitability)
    @test haskey(res_occ, :ratio)
    @test isfinite(res_occ.cbi)
end

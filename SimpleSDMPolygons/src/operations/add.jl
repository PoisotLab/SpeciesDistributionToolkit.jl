Base.:+(g1::AbstractGeometry, g2::AbstractGeometry) = add(g1, g2)

"""
    add(fc1::FeatureCollection)

Recursively add all the features in a feature collection together
"""
function add(fc1::FeatureCollection)
    agg_feat = fc1.features[begin]
    for feat in fc1.features
        agg_feat = add(agg_feat, feat)
    end
    return agg_feat
end

"""
    add(fc1::FeatureCollection, fc2::FeatureCollection)

Adds the features from two feature collections together. This first recursively adds the features from each feature collection.
"""
function add(fc1::FeatureCollection, fc2::FeatureCollection)
    agg_feat = add(fc1)
    return add(agg_feat, fc2)
end

"""
    add(f1::Feature, fc1::FeatureCollection)

Adds a feature to a feature collection -- this adds the feature to the addition of all features from the feature collection.
"""
add(f1::Feature, fc1::FeatureCollection) = add(fc1, f1)

"""
    add(fc1::FeatureCollection, f2::Feature)

Adds a feature to a feature collection -- this adds the feature to the addition of all features from the feature collection.
"""
function add(fc1::FeatureCollection, f2::Feature)
    agg_feat = f2
    for feat in fc1
        agg_feat = add(agg_feat, feat)
    end
    return agg_feat
end

add(p1::POLY_AND_MP,f1::FeatureCollection) = add(f1, p1)
function add(f1::FeatureCollection, p1::POLY_AND_MP)
    agg_feat = p1
    for feat in f1.features
        agg_feat = add(agg_feat, feat)
    end
    return agg_feat
end

add(p1::POLY_AND_MP, f1::Feature) = add(f1, p1)
function add(f1::Feature, p1::POLY_AND_MP)
    add(f1.geometry, p1)
end

function add(f1::Feature, f2::Feature)
    add(f1.geometry, f2.geometry)
end

function add(p1::POLY_AND_MP, p2::POLY_AND_MP)
    p = AG.union(p1.geometry, p2.geometry)
    return p isa AG.IGeometry{AG.wkbPolygon} ? Polygon(p) : MultiPolygon(p)
end

"""
    DenseLayer

This is a layer of the neural net - the two expected components are the weights
`W` and the biases `b`. When the layer is the last in line, its `is_output`
field is `true`. This is important as we are always using a sigmoid activation
on the output, so this is used internally in a few places.

YOU SHOULD NEVER HAVE TO THINK ABOUT IT DURING PACKAGE USE.
"""
mutable struct DenseLayer
    W::Matrix{Float64}
    b::Vector{Float64}
    is_output::Bool
end

"""
    OptimizerState

This is where we store the current best weights and biases, in order to revert
back to a good place in case of early stopping.

YOU SHOULD NEVER HAVE TO THINK ABOUT IT DURING PACKAGE USE.
"""
struct OptimizerState
    mW::Vector{Matrix{Float64}}
    mb::Vector{Vector{Float64}}
    vW::Vector{Matrix{Float64}}
    vb::Vector{Vector{Float64}}
end

"""
    TrainingWorkspace

Pre-allocated working memory for the training of a neural network. This is ONLY
used for training, and this is, more or less, the midden. The trash heap. The
refuse pile of pre-allocated memory. It makes things go brrr and makes me cry.

YOU SHOULD NEVER HAVE TO THINK ABOUT IT DURING PACKAGE USE.

Buckle up.

`As::Vector{Matrix{Float64}}` is the post-activation matrices for each layer,
i.e. what comes _out_ of each layer. The first entry is the mini-batch currently
under evaluation.

`Zs::Vector{Matrix{Float64}}` is the pre-activation linear outputs for each
layer i.e. what goes _into_ the next step. Again, this is for the mini-batch
currently under evaluation.

`masks::Vector{Matrix{Float64}}` is the dropout scaling masks for each hidden
layer, so that each dropped unit has a 0, and each non-dropped unit has 1 / (1 -
dropout). This is updated at every forward pass for a minibatch under
evaluation.


`dZs::Vector{Matrix{Float64}}` is the pre-activation error gradients, and
`dAs::Vector{Matrix{Float64}}` is the post-activation error gradients.

`dWs::Vector{Matrix{Float64}}` is the accumulated mini-batch weight gradients
(one for each layer, specifically one for the `W` field of each layer), and
`dbs::Vector{Vector{Float64}}` is the same thing for biases (`b`).

`Y_batch::Matrix{Float64}` is the labels for the active mini-batch.

`perm::Vector{Int}` is the order of the permutation vector of training sample
indices, this gets shuffled at every epoch (super duper important for SGD).

`eval_buf_a::Matrix{Float64}` and `eval_buf_b::Matrix{Float64}` are
pre-allocated buffer to avoid allocations during the loss propagation.
"""
struct TrainingWorkspace
    As::Vector{Matrix{Float64}}
    Zs::Vector{Matrix{Float64}}
    masks::Vector{Matrix{Float64}}
    dZs::Vector{Matrix{Float64}}
    dAs::Vector{Matrix{Float64}}
    dWs::Vector{Matrix{Float64}}
    dbs::Vector{Vector{Float64}}
    Y_batch::Matrix{Float64}
    perm::Vector{Int}
    eval_buf_a::Matrix{Float64}
    eval_buf_b::Matrix{Float64}
end

# Activation functions for the neural network -- these include clamping when required
sigmoid(z) = 1.0 / (1.0 + exp(-clamp(z, -500.0, 500.0)))
relu(z) = max(0.0, z)
leaky_relu(z) = z > 0.0 ? z : 0.01 * z
swish(z) = z * sigmoid(z)

"""
    _activation_deriv(f::Function, z::Float64)

Compute the derivative of activation function `f` evaluated at pre-activation
`z`. Uses exact analytical derivatives for `relu`, `leaky_relu`, `sigmoid`,
`tanh`, and `swish`, but falls back to central finite differences for functions
that are not part of this list.
"""
function _activation_deriv(f::Function, z::Float64)
    if f === relu
        return z > 0.0 ? 1.0 : 0.0
    elseif f === leaky_relu
        return z > 0.0 ? 1.0 : 0.01
    elseif f === sigmoid
        s = sigmoid(z)
        return s * (1.0 - s)
    elseif f === tanh
        return 1.0 - tanh(z)^2
    elseif f === swish
        s = sigmoid(z)
        return s + z * s * (1.0 - s)
    else
        eps = 1e-7
        return (f(z + eps) - f(z - eps)) / (2.0 * eps)
    end
end

"""
    NeuralNetwork

Feedforward Neural Network Classifier for binary species distribution modeling.
Automatically standardizes input features to zero mean and unit variance during
training and prediction, and supports validation-based early stopping, decoupled
L2 weight decay, and global L2 gradient norm clipping.

Supported `:optimizer` values are `:adam` (default), `:momentum`, and `:sgd`.
Set `:record = true` to populate `history` (`train` and `validation` BCE curves)
during `train!`.
"""
Base.@kwdef mutable struct NeuralNetwork <: Classifier
    hidden_layers::Vector{Int} = [16, 8]
    activation::Function = relu
    dropout::Float64 = 0.0
    weight_decay::Float64 = 0.0
    clip_norm::Float64 = 0.0
    optimizer::Symbol = :adam
    epochs::Int = 500
    η::Float64 = 0.005
    β₁::Float64 = 0.9
    β₂::Float64 = 0.999
    batch_size::Int = 32
    validation_split::Float64 = 0.15
    patience::Int = 25
    min_delta::Float64 = 1e-4
    record::Bool = false
    μ::Vector{Float64} = Float64[]
    σ::Vector{Float64} = Float64[]
    history::NamedTuple{(:training, :validation),Tuple{Vector{Float64},Vector{Float64}}} = (
        training=Float64[],
        validation=Float64[],
    )
    layers::Vector{DenseLayer} = DenseLayer[]
end

hyperparameters(::Type{NeuralNetwork}) = (
    :hidden_layers,
    :activation,
    :dropout,
    :weight_decay,
    :clip_norm,
    :optimizer,
    :epochs,
    :η,
    :β₁,
    :β₂,
    :batch_size,
    :validation_split,
    :patience,
    :min_delta,
    :record,
)

Base.zero(::Type{NeuralNetwork}) = 0.5

"""
    _validate_nn_config(nn::NeuralNetwork, y::Vector{Bool}, X::AbstractMatrix)

Validate hyperparameter values and verify that sample counts match between `X` and `y`.
"""
function _validate_nn_config(nn::NeuralNetwork, y::Vector{Bool}, X::AbstractMatrix)
    @assert all(>(0), nn.hidden_layers) "All hidden layer sizes must be positive integers."
    @assert 0.0 <= nn.dropout < 1.0 "dropout must be in [0.0, 1.0)."
    @assert nn.weight_decay >= 0.0 "weight_decay must be non-negative."
    @assert nn.clip_norm >= 0.0 "clip_norm must be non-negative."
    @assert nn.optimizer in (:adam, :momentum, :sgd) "optimizer must be :adam, :momentum, or :sgd."
    @assert 0.0 <= nn.validation_split < 0.5 "validation_split must be in [0.0, 0.5)."
    @assert nn.patience >= 1 "patience must be at least 1."
    @assert nn.min_delta >= 0.0 "min_delta must be non-negative."
    @assert length(y) == size(X, 2) "Number of labels must match columns of X."
    return nothing
end

"""
    _fit_standardizer!(nn::NeuralNetwork, X::AbstractMatrix, train_idx::AbstractVector{Int})

This is a SAFE estimate of the mean and standard deviation of each feature, in
order to have them with mean 0 and unit variance on the TRAINING data. This
allows using NeuralNetwork with any data transform, and essentially works on a
dimensionless dataset.
"""
function _fit_standardizer!(
    nn::NeuralNetwork,
    X::AbstractMatrix,
    train_idx::AbstractVector{Int},
)
    input_dim, n_samples = size(X)
    resize!(nn.μ, input_dim)
    resize!(nn.σ, input_dim)

    X_std = Matrix{Float64}(undef, input_dim, n_samples)
    @inbounds for i in 1:input_dim
        x_tr = @view X[i, train_idx]
        μ = Float64(mean(x_tr))
        σ = Float64(std(x_tr))
        σ_safe = (isnan(σ) || σ <= 1e-12) ? 1.0 : σ

        nn.μ[i] = μ
        nn.σ[i] = σ_safe

        inv_σ = 1.0 / σ_safe
        for j in 1:n_samples
            X_std[i, j] = (Float64(X[i, j]) - μ) * inv_σ
        end
    end
    return X_std
end

"""
    _split_train_val(y::Vector{Bool}, validation_split::Float64, rng::AbstractRNG)

Partition sample indices `1:length(y)` into stratified training and validation index
vectors when `validation_split > 0.0` and enough samples exist.
"""
function _split_train_val(y::Vector{Bool}, validation_split::Float64, rng::AbstractRNG)
    n_samples = length(y)
    if validation_split <= 0.0 || n_samples < 10
        return collect(1:n_samples), Int[]
    end

    pos_idx = findall(y)
    neg_idx = findall(!, y)
    shuffle!(rng, pos_idx)
    shuffle!(rng, neg_idx)

    n_val_pos = floor(Int, length(pos_idx) * validation_split)
    n_val_neg = floor(Int, length(neg_idx) * validation_split)

    if n_val_pos + n_val_neg == 0
        return collect(1:n_samples), Int[]
    end

    val_idx = vcat(pos_idx[1:n_val_pos], neg_idx[1:n_val_neg])
    train_idx = vcat(pos_idx[(n_val_pos+1):end], neg_idx[(n_val_neg+1):end])
    return train_idx, val_idx
end

"""
    _init_layers!(nn::NeuralNetwork, input_dim::Int, rng::AbstractRNG) -> NeuralNetwork

Initialize `nn.layers` from `input_dim` through `nn.hidden_layers` to a single
binary output neuron using He scaling for ReLU-family activations and Xavier scaling
for bounded/output activations.
"""
function _init_layers!(nn::NeuralNetwork, input_dim::Int, rng::AbstractRNG)
    empty!(nn.layers)
    dims = [input_dim; nn.hidden_layers; 1]

    for i in 1:(length(dims)-1)
        in_dim = dims[i]
        out_dim = dims[i+1]
        is_out = (i == length(dims) - 1)

        use_he = !is_out && (nn.activation === relu || nn.activation === leaky_relu || nn.activation === swish)
        scale = use_he ? sqrt(2.0 / in_dim) : sqrt(1.0 / in_dim)

        W = randn(rng, out_dim, in_dim) .* scale
        b = zeros(Float64, out_dim)

        push!(nn.layers, DenseLayer(W, b, is_out))
    end
    return nn
end

"""
    _snapshot_layers(layers::Vector{DenseLayer})

Create a deep copy of `layers` to preserve the best weights encountered during
early-stopping validation monitoring.
"""
function _snapshot_layers(layers::Vector{DenseLayer})
    return [DenseLayer(copy(l.W), copy(l.b), l.is_output) for l in layers]
end

"""
    _restore_layers!(dst::Vector{DenseLayer}, src::Vector{DenseLayer})

Copy weights and biases from `src` back into `dst` in-place.
"""
function _restore_layers!(dst::Vector{DenseLayer}, src::Vector{DenseLayer})
    for l in eachindex(dst)
        copyto!(dst[l].W, src[l].W)
        copyto!(dst[l].b, src[l].b)
    end
    return dst
end

"""
    _init_optimizer_state(nn::NeuralNetwork)

Allocate zero-initialized first (`mW`, `mb`) and second (`vW`, `vb`) moment buffers
matching the shapes of all layers in `nn`.
"""
function _init_optimizer_state(nn::NeuralNetwork)
    return OptimizerState(
        [zeros(size(l.W)) for l in nn.layers],
        [zeros(size(l.b)) for l in nn.layers],
        [zeros(size(l.W)) for l in nn.layers],
        [zeros(size(l.b)) for l in nn.layers],
    )
end

"""
    _init_workspace(nn::NeuralNetwork, input_dim::Int, n_train::Int, n_val::Int, batch_size::Int)

Pre-allocate all forward/backward activation buffers, gradient accumulators,
evaluation ping-pong buffers, and batch views for zero-allocation training iterations.
"""
function _init_workspace(
    nn::NeuralNetwork,
    input_dim::Int,
    n_train::Int,
    n_val::Int,
    batch_size::Int,
)
    L = length(nn.layers)
    As = Vector{Matrix{Float64}}(undef, L + 1)
    As[1] = zeros(Float64, input_dim, batch_size)
    for l in 1:L
        As[l+1] = zeros(Float64, size(nn.layers[l].W, 1), batch_size)
    end

    Zs = [zeros(Float64, size(l.W, 1), batch_size) for l in nn.layers]
    masks = [zeros(Float64, size(nn.layers[l].W, 1), batch_size) for l in 1:max(0, L-1)]
    dZs = [zeros(Float64, size(l.W, 1), batch_size) for l in nn.layers]
    dAs = [zeros(Float64, size(nn.layers[l].W, 2), batch_size) for l in 2:L]
    dWs = [zeros(Float64, size(l.W)) for l in nn.layers]
    dbs = [zeros(Float64, size(l.b)) for l in nn.layers]
    Y_batch = zeros(Float64, 1, batch_size)
    perm = collect(1:n_train)

    max_width = maximum(vcat([input_dim], [size(l.W, 1) for l in nn.layers]))
    eval_cols = nn.record ? max(n_train, n_val) : max(1, n_val)
    eval_buf_a = zeros(Float64, max_width, eval_cols)
    eval_buf_b = zeros(Float64, max_width, eval_cols)

    return TrainingWorkspace(As, Zs, masks, dZs, dAs, dWs, dbs, Y_batch, perm, eval_buf_a, eval_buf_b)
end

"""
    _load_batch!(ws::TrainingWorkspace, X_tr::Matrix{Float64}, Y_tr::Matrix{Float64}, idx::AbstractVector{Int})

Copy columns indexed by idx from X_tr and Y_tr into the pre-allocated batch
buffers ws.As[1] and ws.Y_batch without allocating slices. This is not super
pretty, and spoiler alert, it is about to get much, much worse.
"""
function _load_batch!(
    ws::TrainingWorkspace,
    X_tr::Matrix{Float64},
    Y_tr::Matrix{Float64},
    idx::AbstractVector{Int},
)
    m = length(idx)
    X_dst = @view ws.As[1][:, 1:m]
    Y_dst = @view ws.Y_batch[:, 1:m]
    @inbounds for (j, col) in enumerate(idx)
        for i in axes(X_tr, 1)
            X_dst[i, j] = X_tr[i, col]
        end
        Y_dst[1, j] = Y_tr[1, col]
    end
    return m
end

"""
    _forward_pass!(ws::TrainingWorkspace, nn::NeuralNetwork, m::Int, rng::AbstractRNG)

Execute an in-place forward pass over the first m columns of ws.As[1], updating
ws.Zs, ws.As, and inverted dropout ws.masks without heap allocations. The
masking info on the layer is retained across the epochs and re-used every time.
This is done through a view to avoid extra allocations.
"""
function _forward_pass!(
    ws::TrainingWorkspace,
    nn::NeuralNetwork,
    m::Int,
    rng::AbstractRNG,
)
    keep_prob = 1.0 - nn.dropout
    inv_keep = 1.0 / keep_prob
    use_dropout = nn.dropout > 0.0
    for l in eachindex(nn.layers)
        layer = nn.layers[l]
        A_prev = @view ws.As[l][:, 1:m]
        Z_curr = @view ws.Zs[l][:, 1:m]
        A_curr = @view ws.As[l+1][:, 1:m]
        mul!(Z_curr, layer.W, A_prev)
        Z_curr .+= layer.b
        if layer.is_output
            A_curr .= sigmoid.(Z_curr)
        elseif use_dropout
            mask = @view ws.masks[l][:, 1:m]
            @inbounds for idx in eachindex(Z_curr)
                keep = rand(rng) < keep_prob ? inv_keep : 0.0
                mask[idx] = keep
                A_curr[idx] = nn.activation(Z_curr[idx]) * keep
            end
        else
            A_curr .= nn.activation.(Z_curr)
        end
    end
    return nothing
end

"""
    _bce_loss(ws::TrainingWorkspace, nn::NeuralNetwork, X_eval::Matrix{Float64}, Y_eval::Matrix{Float64})

Compute mean deterministic Binary Cross-Entropy (BCE) loss on standardized
inputs X_eval and labels Y_eval using pre-allocated ping-pong buffers in ws with
zero heap allocations. I hate this part, kinda, but this is required to make it
fast / sparse.
"""
function _bce_loss(
    ws::TrainingWorkspace,
    nn::NeuralNetwork,
    X_eval::Matrix{Float64},
    Y_eval::Matrix{Float64},
)
    in_dim, n_eval = size(X_eval)
    A_curr = @view ws.eval_buf_a[1:in_dim, 1:n_eval]
    copyto!(A_curr, X_eval)
    use_a = true
    for layer in nn.layers
        out_dim = size(layer.W, 1)
        Z_next = use_a ? (@view ws.eval_buf_b[1:out_dim, 1:n_eval]) : (@view ws.eval_buf_a[1:out_dim, 1:n_eval])
        mul!(Z_next, layer.W, A_curr)
        Z_next .+= layer.b
        if layer.is_output
            Z_next .= sigmoid.(Z_next)
        else
            Z_next .= nn.activation.(Z_next)
        end
        A_curr = Z_next
        use_a = !use_a
    end
    loss = 0.0
    @inbounds for j in 1:n_eval
        p = clamp(A_curr[1, j], 1e-12, 1.0 - 1e-12)
        y_j = Y_eval[1, j]
        loss -= y_j * log(p) + (1.0 - y_j) * log(1.0 - p)
    end
    return loss / n_eval
end

"""
    _clip_gradients!(ws::TrainingWorkspace, clip_norm::Float64)

Rescale all accumulated weight and bias gradients (ws.dWs, ws.dbs) in-place
whenever their global L2 norm exceeds clip_norm. This is actually important here
as we are likely to work on datasets where there is a substantial amount of
noise as a consequence of both environmental stochasticity, low data volume,
pseudo-absences, and low certainty about feature-outcome relationship.
"""
function _clip_gradients!(ws::TrainingWorkspace, clip_norm::Float64)
    clip_norm <= 0.0 && return nothing
    sq_norm = 0.0
    @inbounds for l in eachindex(ws.dWs)
        for v in ws.dWs[l]
            sq_norm += v * v
        end
        for v in ws.dbs[l]
            sq_norm += v * v
        end
    end
    total_norm = sqrt(sq_norm)
    if total_norm > clip_norm
        scale = clip_norm / total_norm
        for l in eachindex(ws.dWs)
            ws.dWs[l] .= scale
            ws.dbs[l] .= scale
        end
    end
    return nothing
end

"""
    _update_layer!(layer::DenseLayer, state::OptimizerState, l::Int, dW::Matrix{Float64}, db::Vector{Float64}, nn::NeuralNetwork, step::Int)

Apply decoupled L2 weight decay (when `nn.weight_decay > 0.0`) and one in-place
parameter update step to layer `l` using `:adam`, `:momentum`, or `:sgd`. The
default optimizer is `:adam`.
"""
function _update_layer!(
    layer::DenseLayer,
    state::OptimizerState,
    l::Int,
    dW::Matrix{Float64},
    db::Vector{Float64},
    nn::NeuralNetwork,
    step::Int,
)
    if nn.weight_decay > 0.0
        layer.W .*= (1.0 - nn.η * nn.weight_decay)
    end
    if nn.optimizer === :adam
        eps = 1e-8
        state.mW[l] .= nn.β₁ .* state.mW[l] .+ (1.0 - nn.β₁) .* dW
        state.mb[l] .= nn.β₁ .* state.mb[l] .+ (1.0 - nn.β₁) .* db
        state.vW[l] .= nn.β₂ .* state.vW[l] .+ (1.0 - nn.β₂) .* (dW .^ 2)
        state.vb[l] .= nn.β₂ .* state.vb[l] .+ (1.0 - nn.β₂) .* (db .^ 2)
        bc1 = 1.0 - nn.β₁^step
        bc2 = 1.0 - nn.β₂^step
        layer.W .-= nn.η .* (state.mW[l] ./ bc1) ./ (sqrt.(state.vW[l] ./ bc2) .+ eps)
        layer.b .-= nn.η .* (state.mb[l] ./ bc1) ./ (sqrt.(state.vb[l] ./ bc2) .+ eps)
    elseif nn.optimizer === :momentum
        state.mW[l] .= nn.β₁ .* state.mW[l] .+ dW
        state.mb[l] .= nn.β₁ .* state.mb[l] .+ db
        layer.W .-= nn.η .* state.mW[l]
        layer.b .-= nn.η .* state.mb[l]
    else # :sgd
        layer.W .-= nn.η .* dW
        layer.b .-= nn.η .* db
    end
    return nothing
end
"""
    _backward_and_update!(ws::TrainingWorkspace, nn::NeuralNetwork, state::OptimizerState, m::Int, step::Int)

Backpropagate binary cross-entropy gradients in-place over the active batch size
`m`, apply global gradient norm clipping if enabled, and update layer parameters
via `_update_layer!`.
"""
function _backward_and_update!(
    ws::TrainingWorkspace,
    nn::NeuralNetwork,
    state::OptimizerState,
    m::Int,
    step::Int,
)
    L = length(nn.layers)
    inv_m = 1.0 / m
    use_dropout = nn.dropout > 0.0
    dZ_out = @view ws.dZs[L][:, 1:m]
    A_out = @view ws.As[L+1][:, 1:m]
    Y_curr = @view ws.Y_batch[:, 1:m]
    dZ_out .= A_out .- Y_curr
    for l in L:-1:1
        layer = nn.layers[l]
        dZ_curr = @view ws.dZs[l][:, 1:m]
        A_prev = @view ws.As[l][:, 1:m]
        dW = ws.dWs[l]
        db = ws.dbs[l]
        mul!(dW, dZ_curr, transpose(A_prev), inv_m, 0.0)
        sum!(db, dZ_curr)
        db .*= inv_m
        if l > 1
            dA_prev = @view ws.dAs[l-1][:, 1:m]
            dZ_prev = @view ws.dZs[l-1][:, 1:m]
            Z_prev = @view ws.Zs[l-1][:, 1:m]
            mul!(dA_prev, transpose(layer.W), dZ_curr)
            if use_dropout
                mask_prev = @view ws.masks[l-1][:, 1:m]
                dZ_prev .= dA_prev .* mask_prev .* _activation_deriv.(nn.activation, Z_prev)
            else
                dZ_prev .= dA_prev .* _activation_deriv.(nn.activation, Z_prev)
            end
        end
    end
    _clip_gradients!(ws, nn.clip_norm)
    for l in 1:L
        _update_layer!(nn.layers[l], state, l, ws.dWs[l], ws.dbs[l], nn, step)
    end
    return nothing
end
"""
    train!(nn::NeuralNetwork, y::Vector{Bool}, X::Matrix{T}; rng=Random.default_rng(), kwargs...)

Standardize input features to mean 0 and variance 1, initialize the first layer of `nn.layers` as `size(X, 1)`
features, and train on binary labels `y` with optional validation-based early stopping
and loss history recording (optional, uses `nn.record`).
"""
function SDeMo.train!(
    nn::NeuralNetwork,
    y::Vector{Bool},
    X::Matrix{T};
    rng::AbstractRNG=Random.default_rng(),
    kwargs...
) where {T<:Number}
    _validate_nn_config(nn, y, X)
    empty!(nn.history.training)
    empty!(nn.history.validation)
    if nn.record
        sizehint!(nn.history.training, nn.epochs)
    end
    input_dim = size(X, 1)
    train_idx, val_idx = _split_train_val(y, nn.validation_split, rng)
    n_train = length(train_idx)
    n_val = length(val_idx)
    X_std = _fit_standardizer!(nn, X, train_idx)
    X_tr = X_std[:, train_idx]
    Y_tr = reshape(Float64.(y[train_idx]), 1, n_train)
    has_val = n_val > 0
    if nn.record && has_val
        sizehint!(nn.history.validation, nn.epochs)
    end
    X_val = has_val ? X_std[:, val_idx] : Matrix{Float64}(undef, input_dim, 0)
    Y_val = has_val ? reshape(Float64.(y[val_idx]), 1, n_val) : Matrix{Float64}(undef, 1, 0)
    _init_layers!(nn, input_dim, rng)
    state = _init_optimizer_state(nn)
    bs = min(nn.batch_size, n_train)
    ws = _init_workspace(nn, input_dim, n_train, n_val, bs)
    best_loss = Inf
    best_layers = has_val ? _snapshot_layers(nn.layers) : DenseLayer[]
    epochs_no_improve = 0
    step = 0
    for _ in 1:nn.epochs
        randperm!(rng, ws.perm)
        for start_idx in 1:bs:n_train
            step += 1
            end_idx = min(start_idx + bs - 1, n_train)
            idx = @view ws.perm[start_idx:end_idx]
            m = _load_batch!(ws, X_tr, Y_tr, idx)
            _forward_pass!(ws, nn, m, rng)
            _backward_and_update!(ws, nn, state, m, step)
        end
        if nn.record
            push!(nn.history.training, _bce_loss(ws, nn, X_tr, Y_tr))
        end
        if has_val
            val_loss = _bce_loss(ws, nn, X_val, Y_val)
            if nn.record
                push!(nn.history.validation, val_loss)
            end
            if val_loss < best_loss - nn.min_delta
                best_loss = val_loss
                _restore_layers!(best_layers, nn.layers)
                epochs_no_improve = 0
            else
                epochs_no_improve += 1
                if epochs_no_improve >= nn.patience
                    _restore_layers!(nn.layers, best_layers)
                    break
                end
            end
        end
    end
    if has_val && best_loss < Inf
        _restore_layers!(nn.layers, best_layers)
    end
    return nn
end

"""
    StatsAPI.predict(nn::NeuralNetwork, x::Vector{T})

Standardize feature vector x using stored training statistics and return the
predicted presence probability. This is the single-instance method.
"""
function StatsAPI.predict(nn::NeuralNetwork, x::Vector{T}) where {T<:Number}
    @assert !isempty(nn.layers) "Network has not been trained yet. Call train! first."
    @assert length(x) == length(nn.μ) "Input feature count does not match trained network."
    a = (Float64.(x) .- nn.μ) ./ nn.σ
    for layer in nn.layers
        z = layer.W * a .+ layer.b
        a = layer.is_output ? sigmoid.(z) : nn.activation.(z)
    end
    return only(a)
end

"""
    StatsAPI.predict(nn::NeuralNetwork, X::Matrix{T})

Standardize feature matrix X using stored training statistics and return
predicted presence probabilities for all columns. This is the batch method.
"""
function StatsAPI.predict(nn::NeuralNetwork, X::Matrix{T}) where {T<:Number}
    @assert !isempty(nn.layers) "Network has not been trained yet. Call train! first."
    @assert size(X, 1) == length(nn.μ) "Input feature count does not match trained network."
    A = (Float64.(X) .- nn.μ) ./ nn.σ
    Z_buf = Matrix{Float64}(undef, 0, 0)
    for layer in nn.layers
        out_dim = size(layer.W, 1)
        n_samples = size(A, 2)
        if size(Z_buf) != (out_dim, n_samples)
            Z_buf = Matrix{Float64}(undef, out_dim, n_samples)
        end
        mul!(Z_buf, layer.W, A)
        Z_buf .+= layer.b
        if layer.is_output
            Z_buf .= sigmoid.(Z_buf)
        else
            Z_buf .= nn.activation.(Z_buf)
        end
        A = Z_buf
    end
    return vec(A)
end

@testitem "A NeuralNetwork has hyper-parameters" begin
    @test hyperparameters(NeuralNetwork) == (
        :hidden_layers,
        :activation,
        :dropout,
        :weight_decay,
        :clip_norm,
        :optimizer,
        :epochs,
        :η,
        :β₁,
        :β₂,
        :batch_size,
        :validation_split,
        :patience,
        :min_delta,
        :record,
    )
    @test hyperparameters(NeuralNetwork(), :hidden_layers) == [16, 8]
    @test hyperparameters(NeuralNetwork(), :weight_decay) == 0.0
    @test hyperparameters(NeuralNetwork(), :clip_norm) == 0.0
    @test hyperparameters(NeuralNetwork(), :optimizer) == :adam
    @test hyperparameters(NeuralNetwork(), :validation_split) == 0.15
    @test hyperparameters(NeuralNetwork(), :patience) == 25
    @test hyperparameters(NeuralNetwork(), :record) == false
    nn = NeuralNetwork()
    hyperparameters!(nn, :hidden_layers, [32, 16])
    hyperparameters!(nn, :dropout, 0.2)
    hyperparameters!(nn, :weight_decay, 1e-3)
    hyperparameters!(nn, :clip_norm, 1.0)
    hyperparameters!(nn, :optimizer, :momentum)
    hyperparameters!(nn, :patience, 10)
    hyperparameters!(nn, :record, true)
    @test hyperparameters(nn, :hidden_layers) == [32, 16]
    @test hyperparameters(nn, :dropout) == 0.2
    @test hyperparameters(nn, :weight_decay) == 1e-3
    @test hyperparameters(nn, :clip_norm) == 1.0
    @test hyperparameters(nn, :optimizer) == :momentum
    @test hyperparameters(nn, :patience) == 10
    @test hyperparameters(nn, :record) == true
end

@testitem "We can train a NeuralNetwork SDM with weight decay and gradient clipping" begin
    X, y, C = SDeMo.__demodata()
    sdm = SDM(RawData, NeuralNetwork, X, y)
    hyperparameters!(classifier(sdm), :weight_decay, 1e-2)
    hyperparameters!(classifier(sdm), :clip_norm, 0.5)
    hyperparameters!(classifier(sdm), :epochs, 100)
    train!(sdm)
    @test threshold(sdm) != 0.5
    @test all(isfinite, predict(sdm; threshold=false))
end

@testitem "We can optionally record history during NeuralNetwork training" begin
    X, y, C = SDeMo.__demodata()
    sdm_default = SDM(RawData, NeuralNetwork, X, y)
    hyperparameters!(classifier(sdm_default), :epochs, 40)
    train!(sdm_default)
    @test isempty(classifier(sdm_default).history.training)
    @test isempty(classifier(sdm_default).history.validation)
    sdm_tracked = SDM(RawData, NeuralNetwork, X, y)
    hyperparameters!(classifier(sdm_tracked), :epochs, 40)
    hyperparameters!(classifier(sdm_tracked), :validation_split, 0.2)
    hyperparameters!(classifier(sdm_tracked), :record, true)
    train!(sdm_tracked)
    hist = classifier(sdm_tracked).history
    @test !isempty(hist.training)
    @test length(hist.training) == length(hist.validation)
    @test length(hist.training) <= 40
    @test hist.training[end] < hist.training[1]
end

@testitem "We can declare a NeuralNetwork SDM" begin
    X, y, C = SDeMo.__demodata()
    sdm = SDM(RawData, NeuralNetwork, X, y)
    @test threshold(sdm) == 0.5
    @test variables(sdm) == 1:size(X, 1)
end

@testitem "We can train a NeuralNetwork SDM with built-in standardization" begin
    X, y, C = SDeMo.__demodata()
    X_unscaled = copy(X)
    X_unscaled[1, :] .*= 10_000.0
    X_unscaled[2, :] .+= 50_000.0
    sdm = SDM(RawData, NeuralNetwork, X_unscaled, y)
    hyperparameters!(classifier(sdm), :epochs, 150)
    train!(sdm)
    @test threshold(sdm) != 0.5
    @test length(classifier(sdm).layers) == 3
    @test length(classifier(sdm).μ) == size(X, 1)
    @test all(>(0), classifier(sdm).σ)
end

@testitem "We can train a NeuralNetwork SDM with different optimizers" begin
    X, y, C = SDeMo.__demodata()
    for opt in (:adam, :momentum, :sgd)
        sdm = SDM(RawData, NeuralNetwork, X, y)
        hyperparameters!(classifier(sdm), :optimizer, opt)
        hyperparameters!(classifier(sdm), :epochs, 50)
        train!(sdm)
        @test eltype(predict(sdm; threshold=false)) <: Float64
    end
end

@testitem "We can train a NeuralNetwork SDM with early stopping and dropout" begin
    X, y, C = SDeMo.__demodata()
    sdm = SDM(RawData, NeuralNetwork, X, y)
    hyperparameters!(classifier(sdm), :dropout, 0.15)
    hyperparameters!(classifier(sdm), :validation_split, 0.2)
    hyperparameters!(classifier(sdm), :patience, 5)
    hyperparameters!(classifier(sdm), :epochs, 500)
    train!(sdm)
    @test threshold(sdm) != 0.5
end

@testitem "We can train a NeuralNetwork SDM with some indices only" begin
    X, y, C = SDeMo.__demodata()
    sdm = SDM(RawData, NeuralNetwork, X, y)
    hyperparameters!(classifier(sdm), :epochs, 100)
    train!(sdm; training=rand(axes(X, 2), 150))
    @test threshold(sdm) != 0.5
end

@testitem "We can train a NeuralNetwork SDM without thresholding" begin
    X, y, C = SDeMo.__demodata()
    sdm = SDM(RawData, NeuralNetwork, X, y)
    hyperparameters!(classifier(sdm), :epochs, 100)
    train!(sdm; threshold=false)
    @test threshold(sdm) == 0.5
end

@testitem "We can predict with a NeuralNetwork SDM" begin
    X, y, C = SDeMo.__demodata()
    sdm = SDM(RawData, NeuralNetwork, X, y)
    hyperparameters!(classifier(sdm), :epochs, 100)
    train!(sdm)
    @test eltype(predict(sdm)) <: Bool
    @test eltype(predict(sdm; threshold=false)) <: Float64
    @test length(predict(sdm, X[:, rand(axes(X, 2), 100)])) == 100
end

@testitem "We can get the confusion matrix of a trained NeuralNetwork SDM" begin
    X, y, C = SDeMo.__demodata()
    sdm = SDM(RawData, NeuralNetwork, X, y)
    hyperparameters!(classifier(sdm), :epochs, 100)
    train!(sdm)
    cm = ConfusionMatrix(sdm)
    @test sum(Matrix(cm)) == length(y)
end

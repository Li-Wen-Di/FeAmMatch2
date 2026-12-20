# Scalar off-shell extensions confined to the FeAmMatch2 worker process.
# Portions adapted from FeAmGen; see the third-party notices in README.md.
Base.pkgversion(FeAmGen) == v"1.1.5" || error("FeAmMatch2 requires FeAmGen 1.1.5")

@eval FeAmGen begin
    const FM2_SCALAR_ZERO_EXTERNAL = Dict{Basic,Basic}()
    function generate_kin_relation(graph_list::Vector{Graph})::Dict{Basic,Basic}
        # Keep SP and tree Den objects symbolic. Momentum conservation is
        # separately implemented by generate_amplitude/factor_out_loop_den.
        return Dict{Basic,Basic}()
    end

    # A neutral self-loop occupies two ordered rays of the same vertex. The
    # upstream incoming-edge membership test gives both rays the same sign;
    # distinguish the occurrences, as get_link_lorentz already does. Scalar
    # potential vertices were insensitive to this; derivative EFT vertices are
    # not. Keep this correction local to the matching adapter process.
    function get_link_momentum(g::Graph, vert_id::Int64, link_index::Int64)::Basic
        @assert link_index > 0
        in_edges = get_in_edge_list(g, vert_id)
        out_edges = get_out_edge_list(g, vert_id)
        edge = edge_from_link_index(g, vert_id, link_index)
        direction = edge in in_edges ? -1 : 1
        if edge in in_edges && edge in out_edges && is_neutral(edge.property[:particle])
            indices = g.node_list[vert_id].property[:propagator_index_list]
            first_ray = findfirst(==(indices[link_index]), indices)
            direction = first_ray == link_index ? -1 : 1
        end
        return direction * edge.property[:momentum]
    end

    # Adapted from FeAmGen's MIT-licensed factor_out_loop_den. Cancel the
    # original propagator product first, then perform exact zero-kinematic
    # substitutions BEFORE expanding scalar derivative numerators. The
    # unmodified ordering expands a product of four large off-shell vertices
    # even when the requested Taylor coefficient has all external momenta zero.
    function factor_out_loop_den(g::Graph, lorentz_list::Vector{Basic},
                                 mom_conserv::Pair{Basic,Basic})::Tuple{Vector{Basic},Vector{Basic},Vector{Int64}}
        @funs Den
        den_prod = one(Basic)
        width_den_prod = one(Basic)
        for edge in filter(x -> x.property[:style] == "Loop", g.edge_list)
            mom = edge.property[:momentum]
            particle = edge.property[:particle]
            den_prod *= Den(normalize_loop_mom_single(subs(mom, mom_conserv)), particle.mass, 0)
            width_den_prod *= Den(mom, particle.mass, particle.width)
        end
        new_lorentz_list = map(lorentz_list) do expression
            numerator = expression / width_den_prod
            if !isempty(FM2_SCALAR_ZERO_EXTERNAL)
                numerator = subs(numerator, FM2_SCALAR_ZERO_EXTERNAL)
                scalar_zeros = Dict{Basic,Basic}()
                pending = Basic[numerator]
                seen = Set{Basic}()
                while !isempty(pending)
                    node = pop!(pending)
                    node in seen && continue
                    push!(seen, node)
                    args = get_args(node)
                    if is_FunctionSymbol(node)
                        name = get_name(node)
                        if (name == "FV" && !isempty(args) && first(args) == 0) ||
                           (name == "SP" && any(iszero, args))
                            scalar_zeros[node] = zero(Basic)
                            continue
                        end
                    end
                    append!(pending, args)
                end
                numerator = subs(numerator, scalar_zeros)
            end
            expand(numerator)
        end
        if !isempty(FM2_SCALAR_ZERO_EXTERNAL)
            den_prod = subs(den_prod, FM2_SCALAR_ZERO_EXTERNAL)
        end
        is_den(x) = is_FunctionSymbol(x) && get_name(x) == "Den"
        factors = den_prod == 1 ? Basic[] :
                  (is_den(den_prod) || is_class(:Pow, den_prod) ? Basic[den_prod] : get_args(den_prod))
        loop_den_list = Basic[]
        loop_den_xpt_list = Int64[]
        for factor in factors
            if is_den(factor)
                push!(loop_den_list, factor); push!(loop_den_xpt_list, 1)
            elseif is_class(:Pow, factor) && is_den(first(get_args(factor)))
                push!(loop_den_list, first(get_args(factor)))
                push!(loop_den_xpt_list, convert(Int64, get_args(factor)[2]))
            else
                error("Unexpected scalar loop denominator factor: $factor")
            end
        end
        return new_lorentz_list, loop_den_list, loop_den_xpt_list
    end
end

@eval FeAmGen begin
    function run_FORM(script::String; file_name::String="debug", multi_thread_flag::Bool=false)::String
        serial = ENV["FORM"]
        threaded = get(ENV, "TFORM", "")
        command = multi_thread_flag && !isempty(threaded) ?
            `$threaded -w$(Threads.nthreads()) -q -` : `$serial -q -`
        output = IOBuffer()
        try
            run(pipeline(command; stdin=IOBuffer(script), stdout=output))
        catch
            write(file_name * ".frm", script)
            rethrow()
        end
        result = String(take!(output))
        if multi_thread_flag && !isempty(threaded)
            # TFORM writes this scheduling notice to stdout even in quiet mode.
            # Keep the mathematical output and all other diagnostics intact.
            notice = r"(?m)^STDIN Line [0-9]+ --> Warning: This module is forced to run in sequential (?:mode|mo\r?\nde) due to \$-variable: \$[A-Za-z][A-Za-z0-9_]*[ \t]*\r?\n"
            result = replace(result, notice => "")
        end
        return result
    end
end

# Dispatch to the original package methods at the world before adding the two
# wrappers. FORM dispatch was installed first so both paths use the same tool.
@eval FeAmGen const FM2_FORM_WORLD = Base.get_world_counter()
@eval FeAmGen begin
    const FM2_LORENTZ_CACHE = Ref{Union{Nothing,Dict{Tuple,Vector{Basic}}}}(nothing)

    function simplify_color_factors(graph::Graph, index::Int64, factors::Vector{Basic})::Vector{Basic}
        if all(x -> iszero(x) || x == 1 || x == -1, factors) &&
                all(edge -> edge.property[:particle].color === :singlet, graph.edge_list)
            return factors
        end
        return Base.invoke_in_world(FM2_FORM_WORLD, simplify_color_factors, graph, index, factors)
    end

    function contract_Dirac_indices_noexpand(graph::Graph, index::Int64,
                                             terms::Vector{Basic}; dir::String=pwd())::Vector{Basic}
        original() = Base.invoke_in_world(FM2_FORM_WORLD, contract_Dirac_indices_noexpand,
                                          graph, index, terms; dir=dir)
        cache = FM2_LORENTZ_CACHE[]
        isnothing(cache) && return original()
        return copy(get!(original, cache, Tuple(terms)))
    end
end

function generate_amplitude_with_cache(model, card, directory)
    cache = FeAmGen.FM2_LORENTZ_CACHE
    cache[] = Dict{Tuple,Vector{FeAmGen.Basic}}()
    try
        return FeAmGen.generate_amplitude(model, card; dir=directory)
    finally
        cache[] = nothing
    end
end

# Dedicated scalar matching adapter. Overrides are confined to this Julia process.
# Upstream FeAmGen installation is never changed.
using FeAmGen
using YAML
using SHA
include("jsonutil.jl")
include("feamgen_offshell_adapter.jl")

elapsed_seconds(started) = (time_ns() - started) / 1e9

# FeAmGen.readin_model uses only the UFO, model_name and unitary_gauge.
# Keep just the last read-only model per process. Never reuse card-specific data.
mutable struct WorkerModelCache
    key::Union{Nothing,Tuple{String,String,Bool,Vector{Tuple{String,Vector{UInt8}}}}}
    model::Union{Nothing,FeAmGen.Model}
end
WorkerModelCache() = WorkerModelCache(nothing, nothing)

function worker_model(input, paths, cache::WorkerModelCache)
    name = input["model_name"]::String
    index = findfirst(isfile, joinpath.(paths, name, "object_library.py"))
    index === nothing && error("Missing local UFO for $name")
    root = realpath(joinpath(paths[index], name))
    sources = [(f, sha256(read(joinpath(root,f)))) for f in readdir(root) if endswith(f,".py")]
    key = (root, name, input["unitary_gauge"]::Bool, sources)
    if cache.key == key
        return cache.model::FeAmGen.Model, true
    end
    sys = FeAmGen.pyimport("sys")
    modules = FeAmGen.PyDict(getproperty(sys, "modules"))
    for k in String[k for k in keys(modules)]
        if k == name || startswith(k, name * ".")
            delete!(modules, k)
        end
    end
    FeAmGen.pyimport("importlib").invalidate_caches()
    model = FeAmGen.readin_model(input; model_paths=paths)
    cache.model = model
    cache.key = key
    return model, false
end

function generate_offshell(path::String, model_paths::Vector{String},
                           cache=WorkerModelCache(), stats=Dict{String,Any}())
    empty!(FeAmGen.FM2_SCALAR_ZERO_EXTERNAL)
    input = YAML.load_file(path)
    if get(get(input, "fm2_graph_policy", Dict()), "zero_external_momenta", false)
        n_external = length(input["incoming"]) + length(input["outgoing"])
        # FeAmGen uses lowercase k for massless external auxiliary particles.
        # Both conventions represent external momenta and are zero in this mode.
        for i in 1:n_external, prefix in ("K", "k")
            FeAmGen.FM2_SCALAR_ZERO_EXTERNAL[FeAmGen.Basic("$prefix$i")] = FeAmGen.Basic(0)
        end
    end
    dir = dirname(path)
    stats["TaskID"] = input["fm2_helper_task_id"]
    started = time_ns()
    model, reused = worker_model(input, model_paths, cache)
    stats["ModelSeconds"] = elapsed_seconds(started)
    stats["ModelReused"] = reused
    started = time_ns()
    FeAmGen.generate_QGRAF_model(model; dir=dir)
    if get(input, "fm2_include_local_contacts", false)
        # QGRAF generation handles low-degree vertices through the external
        # source and spurion paths in the matching driver.
        contacts = [
            Dict("fields"=>[p.name for p in interaction.link_list],
                 "deferred"=>length(interaction.link_list) == 1 ?
                     "zero-momentum-source" : "quadratic-spurion")
            for interaction in model.interaction_list if 1 <= length(interaction.link_list) <= 2
        ]
        write(joinpath(dir,"local-contacts.json"), fm2json(contacts))
        println("FM2_LOCAL_CONTACTS: ",length(contacts))
    end
    FeAmGen.logging_model(model; dir=dir)
    FeAmGen.generate_Feynman_diagram(model, input; dir=dir)
    stats["QGRAFSeconds"] = elapsed_seconds(started)
    started = time_ns()
    # Preserve the raw enumeration without keeping a second copy while
    # FeAmGen's input name is reused for the selected representatives.
    mv(joinpath(dir,"qgraf_out.dat"),joinpath(dir,"graphs.yaml");force=true)
    # Selection rules are produced by Mathematica and executed by one audited worker
    # for both compressed and uncompressed tasks. No local fallback policy exists.
    python = ENV["FEAMMATCH2_PYTHON"]
    helper = ENV["FEAMMATCH2_GRAPH_HELPER"]
    source = joinpath(dir,"graphs.yaml")
    request = Dict("schema"=>"feammatch2.helper-request.v1", "task_id"=>input["fm2_helper_task_id"],
     "action"=>"select-graphs", "policy"=>input["fm2_graph_policy"], "source"=>source,
     "output_directory"=>dir, "response_file"=>joinpath(dir,"graph-selection.response.json"),
     "inputs"=>[Dict("path"=>source,"sha256"=>bytes2hex(open(sha256, source)))])
    request_path = joinpath(dir,"graph-selection.request.json")
    write(request_path, fm2json(request))
    run(`$python $helper --request $request_path`)
    receipt = YAML.load_file(request["response_file"])
    receipt["schema"] == "feammatch2.helper-response.v1" || error("Wrong helper response schema")
    receipt["task_id"] == request["task_id"] || error("Wrong helper task identity")
    receipt["status"] == "ok" || error("Graph helper failed")
    selected = YAML.load_file(joinpath(dir,"graphs-selected.json"))
    graphs = Dict{Any,Any}("FeynmanDiagrams" => selected)
    YAML.write_file(joinpath(dir,"qgraf_out.dat"), graphs)
    println("FM2_AMPLITUDE_REPRESENTATIVES: $(length(selected))")
    stats["SelectionSeconds"] = elapsed_seconds(started)
    stats["AmplitudeSeconds"] = 0.0
    if isempty(selected)
        println("FM2_OFFSHELL_GENERATION_COMPLETE_EMPTY")
        return false
    end
    started = time_ns()
    generate_amplitude_with_cache(model, input, dir)
    stats["AmplitudeSeconds"] = elapsed_seconds(started)
    println("FM2_OFFSHELL_GENERATION_COMPLETE")
    return true
end

if abspath(PROGRAM_FILE) == @__FILE__
    length(ARGS) >= 2 || error("usage: generate_offshell.jl process.json model_search_path")
    generate_offshell(abspath(ARGS[1]), abspath.(ARGS[2:end]))
end

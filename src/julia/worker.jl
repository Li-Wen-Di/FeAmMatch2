include("generate_offshell.jl")
include("export.jl")

function prepare_model_import(model_root, last_model)
    files = sort(filter(f -> endswith(f, ".py"), readdir(joinpath(model_root, "TheoryUFO"); join=true)))
    identity = (model_root, [sha256(read(file)) for file in files])
    if identity != last_model
        sys = FeAmGen.pyimport("sys")
        modules = FeAmGen.PyDict(getproperty(sys, "modules"))
        for key in String[k for k in keys(modules)]
            if key == "TheoryUFO" || startswith(key, "TheoryUFO.")
                delete!(modules, key)
            end
        end
        FeAmGen.pyimport("importlib").invalidate_caches()
    end
    return identity
end

function run_worker_task(card, model_root, last_model)
    dir = dirname(card)
    identity = prepare_model_import(model_root, last_model)
    sys = FeAmGen.pyimport("sys")
    python_path = copy(sys.path)
    try
        cd(dir) do
            withenv("QGRAF"=>joinpath(dir,"qgraf")) do
                nonempty = redirect_stdio(stdout=joinpath(dir,"generation.stdout.log"),
                                           stderr=joinpath(dir,"generation.stderr.log")) do
                    generate_offshell(card,[model_root])
                end
                if nonempty
                    dirs = filter(f -> endswith(f,"_amplitudes") && isdir(f), readdir(dir; join=true))
                    redirect_stdio(stdout=joinpath(dir,"amplitude-export.stdout.log"),
                                   stderr=joinpath(dir,"amplitude-export.stderr.log")) do
                        export_amplitudes(only(dirs),joinpath(dir,"amplitudes.json"))
                    end
                else
                    write(joinpath(dir,"amplitudes.json"),fm2json(Dict("schema"=>"feammatch2.feamgen.v1","amplitudes"=>[])))
                end
            end
        end
    finally
        sys.path = python_path
    end
    return identity
end

function main(args)
    if !isempty(args)
        length(args) == 3 && first(args) == "--once" ||
            error("usage: worker.jl [--once process.json model_directory]")
        run_worker_task(abspath(args[2]), abspath(args[3]), nothing)
        return 0
    end

    last_model = nothing
    println("FM2_WORKER_READY")
    flush(stdout)
    for request in eachline(stdin)
        request == "quit" && break
        parts = String.(split(request, '\t'))
        card, model_root = parts[1:2]
        status = try
            last_model = run_worker_task(card, model_root, last_model)
            "FM2_WORKER_DONE"
        catch err
            "FM2_WORKER_FAILED " * sprint(showerror, err)
        end
        if length(parts) == 3
            path = parts[3]
            mktemp(dirname(path)) do temporary, io
                write(io, status)
                close(io)
                mv(temporary, path; force=true)
            end
        else
            println(status)
            flush(stdout)
        end
        status == "FM2_WORKER_DONE" || return 1
    end
    return 0
end

exit(main(ARGS))

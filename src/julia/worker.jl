include("generate_offshell.jl")
include("export.jl")
include("generation_queue.jl")

function run_worker_task(card, model_root, last_model)
    dir = dirname(card)
    stats = Dict{String,Any}("PID"=>getpid())
    sys = FeAmGen.pyimport("sys")
    python_path = copy(sys.path)
    try
        cd(dir) do
            withenv("QGRAF"=>joinpath(dir,"qgraf")) do
                nonempty = redirect_stdio(stdout=joinpath(dir,"generation.stdout.log"),
                                           stderr=joinpath(dir,"generation.stderr.log")) do
                    generate_offshell(card,[model_root],last_model,stats)
                end
                started = time_ns()
                if nonempty
                    dirs = filter(f -> endswith(f,"_amplitudes") && isdir(f), readdir(dir; join=true))
                    redirect_stdio(stdout=joinpath(dir,"amplitude-export.stdout.log"),
                                   stderr=joinpath(dir,"amplitude-export.stderr.log")) do
                        export_amplitudes(only(dirs),joinpath(dir,"amplitudes.json"))
                    end
                else
                    write(joinpath(dir,"amplitudes.json"),fm2json(Dict("schema"=>"feammatch2.feamgen.v1","amplitudes"=>[])))
                end
                stats["ExportSeconds"] = elapsed_seconds(started)
                write(joinpath(dir,"generation-timing.json"),fm2json(stats))
            end
        end
    finally
        sys.path = python_path
    end
    return last_model
end

function main(args)
    # Worker-local generated UFOs are short-lived and can be replaced in place.
    sys = FeAmGen.pyimport("sys")
    sys.dont_write_bytecode = true
    if !isempty(args)
        length(args) == 3 && first(args) == "--once" ||
            error("usage: worker.jl [--once process.json model_directory]")
        run_worker_task(abspath(args[2]), abspath(args[3]), WorkerModelCache())
        return 0
    end

    last_model = WorkerModelCache()
    precompile(run_worker_task, (String, String, WorkerModelCache))
    println("FM2_WORKER_READY")
    flush(stdout)
    for request in eachline(stdin)
        request == "quit" && break
        parts = String.(split(request, '\t'))
        length(parts) == 3 && first(parts) == "FM2_QUEUE" && !isempty(parts[2]) && !isempty(parts[3]) ||
            error("Invalid worker request: expected FM2_QUEUE, queue directory and slot, or quit")
        last_model = drain_generation_queue(run_worker_task, parts[2], parts[3], last_model)
    end
    return 0
end

exit(main(ARGS))

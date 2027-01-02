# The manifest is immutable. Creating a directory is the atomic claim; claims
# live until all workers have left, so a slow worker cannot repeat a finished job.
function publish_generation_status(path, data)
    mktemp(dirname(path)) do tmp, io
        write(io, fm2json(data))
        close(io)
        mv(tmp, path)
    end
end

function drain_generation_queue(run_task, dir, slot, last_model)
    cancelled = joinpath(dir, "cancel")
    for line in eachline(joinpath(dir, "tasks.tsv"))
        isfile(cancelled) && break
        index, card, models = String.(split(line, '\t'))
        claim = joinpath(dir, "claim-" * index)
        try
            mkdir(claim)
        catch err
            err isa Base.IOError && err.code == Base.UV_EEXIST || rethrow()
            continue
        end
        isfile(cancelled) && break
        started = time()
        try
            last_model = run_task(card, models, last_model)
        catch err
            touch(cancelled)
            publish_generation_status(joinpath(dir, "error-" * slot),
                Dict("index"=>index, "message"=>sprint(showerror, err)))
            return last_model
        end
        publish_generation_status(joinpath(dir, "result-" * index),
            Dict("slot"=>slot, "start"=>started, "end"=>time()))
    end
    touch(joinpath(dir, "done-" * slot))
    return last_model
end

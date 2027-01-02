# Lightweight worker for the scheduler test. Use the production queue without
# loading a model. The consumer controls when the first jobs can finish.
include(joinpath(@__DIR__, "../../julia/jsonutil.jl"))
include(joinpath(@__DIR__, "../../julia/generation_queue.jl"))

function probe(card, root, state)
    card == "fail" && error("deliberate generation failure")
    card == "exit" && exit(3)
    mkdir(joinpath(root, card)) # Repeated claims fail.
    for _ in 1:1000
        isfile(joinpath(root, "release")) && break
        sleep(0.01)
    end
    isfile(joinpath(root, "release")) || error("consumer timed out")
    touch(joinpath(root, card, "finished"))
    return state
end

println("FM2_WORKER_READY")
flush(stdout)
for line in eachline(stdin)
    line == "quit" && break
    tag, dir, slot = String.(split(line, '\t'))
    tag == "FM2_QUEUE" || error("wrong protocol")
    drain_generation_queue(probe, dir, slot, nothing)
end

using Test
include(joinpath(@__DIR__, "../julia/generate_offshell.jl"))

@testset "worker-local UFO reuse" begin
    mktempdir() do root
        sys = FeAmGen.pyimport("sys")
        sys.dont_write_bytecode = true
        original = copy(sys.path)
        card = Dict{Any,Any}("model_name"=>"TestUFO", "unitary_gauge"=>false)
        cache = WorkerModelCache()
        function load(path)
            try
                worker_model(card, [path], cache)
            finally
                sys.path = original
            end
        end
        dir = mkdir(joinpath(root, "TestUFO"))
        touch(joinpath(dir, "__init__.py"))
        source = joinpath(dir, "object_library.py")
        fixture(value) = """
            from types import SimpleNamespace
            all_parameters = [SimpleNamespace(name='x', value=$value)]
            all_particles, all_vertices, all_couplings = [], [], []
            """
        write(source, fixture(1))
        model, hit = load(root)
        @test !hit
        card["incoming"] = ["other"]
        @test load(root) === (model, true)
        card["unitary_gauge"] = true
        changed, hit = load(root)
        @test !hit && changed.unitary_gauge
        write(source, fixture(2))
        changed, hit = load(root)
        @test !hit && changed.parameter_dict[FeAmGen.Basic("x")] == FeAmGen.Basic(2)
        touch(joinpath(dir, "extra.py"))
        @test !last(load(root))
        mv(joinpath(dir, "extra.py"), joinpath(dir, "new.py"))
        @test !last(load(root))
        other = mkdir(joinpath(root, "other"))
        cp(dir, joinpath(other, "TestUFO"))
        @test !last(load(other))
        @test !last(load(root))
        @test last(load(root))
        @test_throws ErrorException load(dir)
    end
end

@testset "queue-only persistent worker" begin
    mktempdir() do dir
        worker = joinpath(@__DIR__, "../julia/worker.jl")
        project = dirname(Base.active_project())
        cmd = `$(Base.julia_cmd()) --startup-file=no --project=$project -O1 $worker`
        touch(joinpath(dir, "tasks.tsv"))
        # Process a valid empty queue before sending a retired three-field request.
        status = joinpath(dir, "old-status")
        input = IOBuffer("FM2_QUEUE\t$dir\t1\nold-card\t$dir\t$status\n")
        output, errors = IOBuffer(), IOBuffer()
        proc = run(pipeline(ignorestatus(cmd), stdin=input, stdout=output, stderr=errors))
        @test occursin("FM2_WORKER_READY", String(take!(output)))
        @test isfile(joinpath(dir, "done-1"))
        @test !success(proc)
        @test occursin("Invalid worker request", String(take!(errors)))
        @test !ispath(status)
    end
end

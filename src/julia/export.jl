# Use the SAME Julia project/depot that generated the amplitudes.
using JLD2, SHA

isdefined(@__MODULE__, :fm2json) || include("jsonutil.jl")

function export_amplitudes(indir::String, outfile::String)
    files = filter(f -> occursin(r"^amp\d+\.jld2$",basename(f)), readdir(indir;join=true))
    sort!(files, by=f->parse(Int,match(r"amp(\d+)",basename(f))[1]))
    isempty(files) && error("No amp<number>.jld2 files in $indir")
    records = Any[]
    for f in files
        d = JLD2.load(f)
        d["source_file"] = basename(f)
        d["source_sha256"] = bytes2hex(sha256(read(f)))
        push!(records,d)
    end
    open(outfile,"w") do io
        print(io,fm2json(Dict("schema"=>"feammatch2.feamgen.v1","amplitudes"=>records)))
    end
    println("Exported $(length(records)) amplitudes to $outfile")
end

if abspath(PROGRAM_FILE) == @__FILE__
    length(ARGS) == 2 || error("usage: export.jl amplitude_directory output.json")
    export_amplitudes(abspath.(ARGS)...)
end

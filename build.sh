#!/usr/bin/env bash
set -euo pipefail
root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
python="${FEAMMATCH2_PYTHON:-python3}"
FM2_RESOLVED_TOOLCHAIN="$(bash "$root/check-env.sh" --json)"
export FM2_RESOLVED_TOOLCHAIN
cli="$root/src/python/toolchain_cli.py"
"$python" "$cli" prepare
"$python" "$cli" julia -e '
using Pkg
registry = Base.UUID("fb91e516-02d6-4456-8893-ab966867df81")
if !any(r -> r.uuid == registry, Pkg.Registry.reachable_registries())
    Pkg.Registry.add(Pkg.RegistrySpec(
        url="https://code.ihep.ac.cn/IHEP-Multiloop/JuliaRegistry.git"))
end
Pkg.instantiate()
pycall = Base.locate_package(Base.PkgId(Base.UUID("438e738f-606a-5dbb-bf0a-cddfbfd45ab0"), "PyCall"))
if !isnothing(pycall) && !isfile(joinpath(dirname(dirname(pycall)), "deps", "deps.jl"))
    Pkg.build("PyCall")
end
using FeAmGen, JLD2, YAML
'
"$python" "$cli" verify

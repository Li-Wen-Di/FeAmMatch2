#!/usr/bin/env bash
set -euo pipefail
here="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
export FM2_ROOT="$(cd -- "$here/../.." && pwd -P)"
output="${1:-$(mktemp -d "${TMPDIR:-/tmp}/fm2-check-XXXXXXXX")}"
mkdir -p -- "$output"
output="$(cd -- "$output" && pwd -P)"
export FM2_CHECK_TOOLCHAIN="$output/resolved-toolchain.json"
bash "$FM2_ROOT/check-env.sh" --json > "$FM2_CHECK_TOOLCHAIN"
tool_path() {
    "${FEAMMATCH2_PYTHON:-python3}" -c 'import json, sys; print(json.load(open(sys.argv[1]))[sys.argv[2]])' "$FM2_CHECK_TOOLCHAIN" "$1"
}
kernel=("$(tool_path WolframExecutable)" -pacletreadonly -script)
python="$(tool_path PythonExecutable)"
"$(tool_path JuliaExecutable)" --startup-file=no --project="$FM2_ROOT/packages" -O1 "$here/worker_model.jl"
"$python" "$here/helper_contracts.py" -o "$output/helper-contracts.json"
"${kernel[@]}" "$FM2_ROOT/tests/cache-and-poles.wls"
"${kernel[@]}" "$FM2_ROOT/tests/physics-consistency.wls"
for check in soft-interactions soft-mass-rge map-binding green-precision; do
    "${kernel[@]}" "$FM2_ROOT/tests/$check.wls"
done
for check in inputs planner new_channels basis_conversion performance generation_queue single_flow distinct_masses local_optimizations; do
    export FM2_OUTPUT="$output/$check"
    "${kernel[@]}" "$here/$check.wl"
done

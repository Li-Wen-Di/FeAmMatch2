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
kernel="$(tool_path WolframExecutable)"
python="$(tool_path PythonExecutable)"
"$python" "$here/helper_contracts.py" -o "$output/helper-contracts.json"
for check in inputs planner new_channels basis_conversion performance single_flow distinct_masses local_optimizations; do
    export FM2_OUTPUT="$output/$check"
    "$kernel" -script "$here/$check.wl"
done

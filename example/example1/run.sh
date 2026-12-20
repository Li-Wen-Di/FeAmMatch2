#!/usr/bin/env bash
set -euo pipefail
example="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
root="$(cd -- "$example/../.." && pwd -P)"
exec "${FEAMMATCH2_PYTHON:-python3}" "$root/src/python/toolchain_cli.py" run "$example" "$@"

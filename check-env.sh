#!/usr/bin/env bash
set -euo pipefail
root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
exec "${FEAMMATCH_PYTHON:-python3}" "$root/src/python/toolchain_cli.py" check "$@"

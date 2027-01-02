"""Resolve local tools for the build and example entry points."""

import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tarfile
import tempfile


ROOT = Path(__file__).resolve().parents[2]
PROJECT = ROOT / "packages"
RECEIPT = ROOT / ".toolchain-check.local.json"
RUN_KEYS = {"JuliaWorkers", "FORMWorkers", "ReuseIntermediates"}
ENVIRONMENT = {
    "WolframExecutable": "FEAMMATCH2_WOLFRAM",
    "JuliaExecutable": "FEAMMATCH2_JULIA",
    "PythonExecutable": "FEAMMATCH2_PYTHON",
    "FORMExecutable": "FEAMMATCH2_FORM",
    "TFORMExecutable": "FEAMMATCH2_TFORM",
    "QGRAFExecutable": "FEAMMATCH2_QGRAF",
    "FeynRulesDirectory": "FEYNRULES_DIRECTORY",
    "ABC4EFTDirectory": "FEAMMATCH2_ABC4EFT",
}
COMMANDS = {
    "WolframExecutable": ("WolframKernel", "MathKernel", "math",
        "/Applications/Wolfram.app/Contents/MacOS/WolframKernel",
        "/Applications/Mathematica.app/Contents/MacOS/WolframKernel"),
    "JuliaExecutable": ("julia",),
    "PythonExecutable": ("python3",),
    "FORMExecutable": ("form",),
    "QGRAFExecutable": ("qgraf",),
}
ENTRY_FILES = {"FeynRulesDirectory": "FeynRules.m", "ABC4EFTDirectory": "Kernel/init.m"}


def read_config():
    path = Path(os.environ.get("FM2_TOOLCHAIN", ROOT / "config.toml")).expanduser().absolute()
    if path.suffix == ".json":
        data = json.loads(path.read_text())
    else:
        try:
            import tomllib
        except ImportError:
            try:
                import tomli as tomllib
            except ImportError as exc:
                raise ValueError("Reading config.toml requires Python 3.11+ or tomli.") from exc
        with path.open("rb") as stream:
            parsed = tomllib.load(stream)
        if set(parsed) - {"tools", "run"}:
            raise ValueError("config.toml accepts the [tools] and [run] tables.")
        tools = parsed.get("tools", {})
        if not isinstance(tools, dict) or set(tools) - set(ENVIRONMENT):
            raise ValueError("Unexpected key in the [tools] table.")
        run = parsed.get("run", {})
        if not isinstance(run, dict) or set(run) - RUN_KEYS:
            raise ValueError("The [run] table accepts JuliaWorkers, FORMWorkers and ReuseIntermediates.")
        data = tools | run
    if not isinstance(data, dict):
        raise ValueError(f"Expected a configuration object in {path}")
    return path, data


def executable(value):
    value = os.path.expanduser(value)
    return shutil.which(value)


def inspect_environment(require_abc=True):
    file, settings = read_config()
    resolved = {k: v for k, v in settings.items() if k in RUN_KEYS}
    if "ReuseIntermediates" in resolved and type(resolved["ReuseIntermediates"]) is not bool:
        raise ValueError("ReuseIntermediates must be a boolean.")
    rows = []
    valid = True
    for key, variable in ENVIRONMENT.items():
        value = settings.get(key, "")
        if not isinstance(value, str):
            raise ValueError(f"{key} must be a path string.")
        source = str(file)
        if not value:
            value = os.environ.get(variable, "")
            source = variable
        if not value and key in COMMANDS:
            value = next((p for p in map(executable, COMMANDS[key]) if p), "")
            source = "tool discovery"
        optional = key == "TFORMExecutable" or (key == "ABC4EFTDirectory" and not require_abc)
        if value:
            path = (Path(value).expanduser().absolute() if key in ENTRY_FILES else executable(value))
            ok = bool(path) and (key not in ENTRY_FILES or (path / ENTRY_FILES[key]).is_file())
            if ok:
                resolved[key] = str(Path(path).absolute())
                rows.append(f"{key}: {resolved[key]} ({source})")
                continue
        if optional and not value:
            rows.append(f"{key}: optional, not set")
            continue
        valid = False
        rows.append(f"{key}: missing or invalid. Set {key} in {file} or export {variable}.")
    for key, minimum in (("JuliaWorkers", 0), ("FORMWorkers", 1)):
        if key in resolved and (type(resolved[key]) is not int or resolved[key] < minimum):
            raise ValueError(f"{key} must be an integer greater than or equal to {minimum}.")
    return resolved, rows, valid


def sha(path):
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        for block in iter(lambda: stream.read(1 << 20), b""):
            digest.update(block)
    return digest.hexdigest()


def verify_file(path, expected):
    if not path.is_file() or sha(path) != expected:
        raise ValueError(f"Missing file or SHA-256 mismatch: {path}")


def prepare_assets():
    specs = json.loads((PROJECT / "assets-manifest.json").read_text())
    verify_file(PROJECT / "sunsetIBP.h", specs["sunset"]["sha256"])
    directory = PROJECT / "opiter"
    spec = specs["opiter"]
    packed = directory / "opiter-tables.tar.gz"
    verify_file(packed, spec["archive_sha256"])
    unpacked = {name.removeprefix("opiter/"): digest for name, digest in spec["files"].items()
        if name.startswith(("opiter/projectors/", "opiter/grammatrix/"))}
    for name, digest in spec["files"].items():
        if name.removeprefix("opiter/") not in unpacked:
            verify_file(directory / name, digest)
    with tempfile.TemporaryDirectory(prefix=".build-", dir=PROJECT) as temp, tarfile.open(packed) as archive:
        members = [m for m in archive.getmembers() if not m.isdir()]
        if sorted(m.name for m in members) != sorted(unpacked) or any(not m.isfile() for m in members):
            raise ValueError("Unexpected OPITeR archive contents.")
        for member in members:
            path = Path(temp) / member.name
            path.parent.mkdir(parents=True, exist_ok=True)
            with archive.extractfile(member) as source, path.open("wb") as dest:
                shutil.copyfileobj(source, dest)
            verify_file(path, unpacked[member.name])
        for name in unpacked:
            target = directory / "opiter" / name
            target.parent.mkdir(parents=True, exist_ok=True)
            (Path(temp) / name).replace(target)
    print(f"Verified sunsetIBP.h and {len(unpacked)} OPITeR tables.")


def configured_tools():
    return json.loads(os.environ["FM2_RESOLVED_TOOLCHAIN"])


def kernel_script(config, script):
    # Batch kernels only need installed paclets. Avoid background paclet
    # updates racing with kernel shutdown on macOS ARM (Wolfram 14.3).
    return [config["WolframExecutable"], "-pacletreadonly", "-script", str(script)]


def run_example(example):
    request = json.loads((example / "input" / "request.json").read_text())
    config, rows, valid = inspect_environment(request.get("PhysicalBasis", "Automatic") == "Automatic")
    if not valid:
        print("\n".join(rows), file=sys.stderr)
        return 2
    out = Path(os.environ.get("FM2_OUTPUT", example / "output")).expanduser().absolute()
    os.environ.update(FM2_EXAMPLE_DIR=str(example), FM2_OUTPUT=str(out),
                      FM2_RESOLVED_TOOLCHAIN=json.dumps(config), FM2_TOOLCHAIN_RECEIPT=str(RECEIPT))
    cmd = kernel_script(config, ROOT / "src" / "wolfram" / "run-example.wls")
    os.execv(cmd[0], cmd)


def main(args):
    action, *rest = args
    if action == "check":
        config, rows, passed = inspect_environment()
        machine = "--json" in rest
        print("\n".join(rows), file=sys.stderr if machine else sys.stdout)
        if machine and passed:
            print(json.dumps(config))
        return 0 if passed else 2
    if action == "run" and len(rest) == 1:
        return run_example(Path(rest[0]))
    if action == "probe-qgraf" and len(rest) == 1:
        with tempfile.TemporaryDirectory(prefix="fm2-qgraf-") as directory:
            result = subprocess.run([rest[0], "qgraf.dat"], cwd=directory, stdin=subprocess.DEVNULL,
                                    capture_output=True, text=True, timeout=15)
        print(result.stdout + result.stderr)
        return 0
    config = configured_tools()
    if action == "prepare":
        prepare_assets()
    elif action == "julia":
        env = os.environ | {"PYTHON": config["PythonExecutable"]}
        subprocess.run([config["JuliaExecutable"], "--startup-file=no", f"--project={PROJECT}", *rest],
                       env=env, check=True)
    elif action == "verify":
        env = os.environ | {"FM2_TOOLCHAIN_RECEIPT": str(RECEIPT)}
        subprocess.run(kernel_script(config, ROOT / "src" / "wolfram" / "check-toolchain.wls"),
                       env=env, check=True)
    else:
        raise ValueError(f"Unknown command: {action}")
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main(sys.argv[1:]))
    except (ValueError, OSError, subprocess.CalledProcessError) as error:
        print(error, file=sys.stderr)
        raise SystemExit(2) from error

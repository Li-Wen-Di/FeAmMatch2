"""Run independent FORM jobs in their already prepared working directories."""

from concurrent.futures import ThreadPoolExecutor
import json
from pathlib import Path
import subprocess
import sys
import time


def run_job(job):
    executable, directory = job
    directory = Path(directory)
    started = time.monotonic()
    with (directory / "stdout.log").open("wb") as stdout, (directory / "stderr.log").open("wb") as stderr:
        try:
            code = subprocess.run(
                [executable, "job.frm"], cwd=directory, stdout=stdout, stderr=stderr
            ).returncode
        except OSError as exc:
            stderr.write(str(exc).encode("utf-8", errors="replace"))
            code = 127
    return {"ExitCode": code, "ProcessSeconds": time.monotonic() - started}


def main():
    request = json.load(sys.stdin)
    with ThreadPoolExecutor(max_workers=request["workers"]) as pool:
        results = list(pool.map(run_job, request["jobs"]))
    json.dump(results, sys.stdout)


if __name__ == "__main__":
    main()

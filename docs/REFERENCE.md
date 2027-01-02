# FeAmMatch2 reference

## Tools and configuration

Run the commands in the [quick start](../README.md) from the repository root.
The shell scripts launch `FEAMMATCH2_PYTHON` if set and nonempty, otherwise
`python3` from `PATH`. This interpreter must be able to read the configuration
before `PythonExecutable` takes effect. For TOML, use Python 3.11+ or install
`tomli` in the Python 3.9/3.10 environment that starts the scripts.

Set `FM2_TOOLCHAIN` to select another TOML or legacy JSON file. For each tool,
a nonempty entry in the selected file takes precedence over the corresponding
environment variable. The resolver then tries executable discovery where
available. Set `FEAMMATCH2_PYTHON` and `PythonExecutable` to the same path
if you want a single interpreter for startup and runtime.

| Key | Environment variable | Expected value |
|---|---|---|
| `WolframExecutable` | `FEAMMATCH2_WOLFRAM` | Wolfram Kernel executable |
| `JuliaExecutable` | `FEAMMATCH2_JULIA` | Julia executable |
| `PythonExecutable` | `FEAMMATCH2_PYTHON` | Python executable |
| `FORMExecutable` | `FEAMMATCH2_FORM` | FORM executable |
| `TFORMExecutable` | `FEAMMATCH2_TFORM` | Optional TFORM executable for FeAmGen algebra |
| `QGRAFExecutable` | `FEAMMATCH2_QGRAF` | QGRAF executable |
| `FeynRulesDirectory` | `FEYNRULES_DIRECTORY` | Directory containing `FeynRules.m` |
| `ABC4EFTDirectory` | `FEAMMATCH2_ABC4EFT` | Directory containing `Kernel/init.m` |

If TFORM is unspecified, FeAmGen uses serial FORM.

- `bash check-env.sh` validates configuration values, resolves executable paths
  and checks the FeynRules and ABC4EFT entry files. An unrelated executable can
  pass this check. Use `bash check-env.sh --json` to inspect the resolved
  paths on standard output. Diagnostics go to standard error in this mode.
- `bash build.sh` runs the environment check, prepares the bundled assets and
  Julia environment, then runs the full toolchain check, including runtime probes.
- Both commands require ABC4EFT, as do the automatic physical bases in both
  examples. For a custom Wolfram task with an explicit physical basis, matching
  skips automatic basis generation. If you use this interface without ABC4EFT,
  omit `ABC4EFTDirectory` and set `"RequireABC4EFT" -> False` in the
  [toolchain check](#custom-models).

The reference versions are Julia 1.10.12, FORM 5.0.2, QGRAF 4.0.5,
[FeynRules 2.3.49](https://github.com/FeynRules/FeynRules/tree/b3357d64ac3dfa3de97d7536dcff5ba92d04f086)
and [ABC4EFT 1.1.0](https://github.com/XiaoMing-lei/ABC4EFT/tree/848a1bec81c3459eee67055eb143108bce1f776c).
See the [FORM releases](https://github.com/form-dev/form/releases/tag/v5.0.2) and
[QGRAF author's site](https://www.cefema-gt.tecnico.ulisboa.pt/~paulo/qgraf.html).
The Julia project fixes FeAmGen 1.1.5 and the selected direct dependencies. Julia resolves
the other packages and records the local resolution in `packages/Manifest.toml`.
The build also checks and extracts the supplied OPITeR tables.

## Custom models

The [example inputs](../example/example1/input/) show the complete FeynRules format.
The UV and EFT Green actions are separate files. Define `M$ClassesDescription`,
`M$Parameters` and `Ltot` in each file. Scalar components use `FullName -> "light"`
or `FullName -> "heavy"`. The Green file declares its independent Wilson symbols
in `FM2$WilsonCoefficients`. The coefficient normalization and sign are set by `Ltot`.
Only matched light scalar fields may share symbol names between the UV and EFT
actions; all UV and EFT parameter names (including the EFT reference light mass
such as `mG`), heavy field names, and reserved export symbols (`h`, `mu`) must
be disjoint.

In a Wolfram kernel, from the package root:

```wolfram
Get["src/wolfram/FeAmMatch2.wl"];
task = CreateMatchingTask["/absolute/path/UV.fr", "/absolute/path/EFTGreen.fr",
  <|"Loops" -> 2, "MaxDimension" -> 6|>];
plan = PlanMatching[task];
check = CheckToolchain[<||>, "RequireABC4EFT" -> True];
If[!FailureQ[check],
  result = RunMatching[task, "/absolute/path/output", <|"ToolchainCheck" -> check|>]
];
```

The Wolfram interface accepts tool paths as an association or through environment
variables. Request keys include `Loops` (0, 1 or 2), `MaxDimension` (4, 5 or 6),
`PhysicalBasis`, `Scheme`, `Tadpole`, `Vacuum`, `ParameterWeights`,
`LightFieldMap`, `PhysicalFieldMap` and `LoopSymbol`. The field maps identify
corresponding fields when basis files use different names. Supply a target EFT
action through `PhysicalBasis` to control the physical operator definitions.

## Physics conventions and stages

The action uses Minkowski kinetic and potential signs, `d = 4 - 2 epsilon`, and
the MSbar measure. The loop symbol `h` counts powers of `1/(16 Pi^2)`.
The UV free action is canonical, diagonal and stationary at the origin. The
renormalizable potential is nonderivative. The two-loop workflow supports one
heavy threshold; its local pole probes use nonzero reference light masses.
Off-shell UV matching retains one-light-particle-irreducible graphs; the UV
and EFT local one-loop counterterm calculations use one-particle-irreducible graphs.

The planner checks the complete classical heavy-field solution against the
Green action modulo IBP. It also enumerates light-field multisets through
the requested dimension, independently of the Green operator responses.
For a missing channel, a possible connected UV vertex combination with
internal heavy lines at a requested loop order stops planning with
`MissingGreenChannel`. This conservative screen can flag combinations
that vanish after graph selection or summation. It does not prove loop
completeness. The full momentum residual is checked on generated channels.

Within a run, the tree, one-loop and two-loop stages share the main task's
matching plan, including the UV vertices and the Green-basis response matrix.
The auxiliary tree calculation uses a separate plan for its enlarged operator
set. The one-loop UV counterterm vertices are prepared once for both the
tree-level counterterm diagrams and the one-loop insertion diagrams. Each
stage applies its own [expansion orders](#expansion-orders).

Tree projection subtracts the fixed part of the Green action before solving
for its independent coefficients. For example, kinetic coefficients Z and
1 + delta Z have tree solutions 1 and 0 respectively. Loop corrections
and counterterms are projected on the coefficient variations alone.
FeynRules exports the UFOs, QGRAF enumerates graphs, and the FeAmGen adapter
assembles amplitudes. FORM performs the hard expansion and vacuum normalization.
OPITeR and the sunset recurrences reduce integrals in exact dimension.
For vacuum tensors of rank up to four, matching uses OPITeR projectors
with distinct dummy external vectors. Only loop momenta carrying open
indices enter the projection, ordered by their multiplicities. This lets
terms with relabeled loops reuse the same FORM job while preserving each
external contraction and scalar coefficient.
Odd ranks vanish under simultaneous reversal of the loop momenta. Higher
ranks use direct OPITeR reduction. Parsed graph expressions are reused only
within one integration task, with the external substitutions in the key.
Before IBP, sunset integrals with nonnegative indices are grouped by
permuting entire index–mass pairs. When a line is absent, a massless
remaining tadpole makes the boundary integral scaleless.
The master-integral stage reuses the coefficient decomposition and pole
bound from the Laurent precision plan before matching.
At two loops the matching combines the two-loop UV all-hard amplitude, the
UV one-loop counterterm insertion and the EFT one-loop counterterm direction.
The one-loop terms through order epsilon contribute through products with poles.
The overall EFT two-loop counterterms are inferred along the matching trajectory.

The two-loop audit runs on the assembled Laurent channels before extracting
the finite part. It rejects poles higher than second order, checks the full
momentum polynomials against the Green basis, and rejects logarithms or
Clausen functions in the projected poles. It reconstructs the local vertices
from that projection and checks the channel residuals after subtraction.
Before subtraction, `Matching.TwoLoopChecks` in `run-report.json` records
two additional consistency tests. Either discrepancy stops publication.

- `DoublePoleEquation` compares each local double residue with
  $D A_1[A_1]/2$, using the one-loop EFT counterterm residue $A_1$ and its
  linear response independently of the assembled two-loop amplitude.
- `PhysicalSinglePoleRGE` checks a single real light scalar with an even
  Green action and a dimension-six target. It projects the simple poles onto
  the canonical mass, quartic and sextic parameters and compares with
  $\beta^{(2)}/4$ in $d=4-2\epsilon$ using
  [Fuentes-Martín et al., Eq. (42)](https://arxiv.org/pdf/2311.13630#page=8).
  Other sectors report `not_applicable`.

`IndependentOverallPoleCheck` is `partial`. The individual off-shell simple
residues have no independent check. The summary `TwoLoopPoleCheck` refers
to the subtraction residual.

## Basis conversion counting

The hard expansion uses the UV light mass. The physical basis conversion
normalizes the kinetic term and counts the matched EFT mass parameter as soft.
Its square must remain of order $p^2$ after threshold corrections, which can
require tuning the UV light mass. This counting applies to the mass in the
EFT Lagrangian.

`PlanMatching` checks the classical light potential. `RunMatching` repeats
the check on the matched Green potential before basis conversion. A light
tadpole invalidates field-count pruning. A light cubic needs soft weight
at least one and off-diagonal mass terms need weight at least two. For a
genuinely soft light cubic `g3`, set `"ParameterWeights": {"g3": 1}`.
Couplings involving heavy fields may remain hard. An induced hard cubic
or hard mixing requires reconsidering the EFT truncation even when the
tree input passes. The checks use symbolic weights and cannot establish
that the diagonal masses have actually been tuned at a numerical point.
See `Matching.SoftInteractions` in the report.

The field redefinition stops at `MaxDimension` at every loop order. For a
dimension-six target, it uses no dimension-eight or dimension-ten operators.
The two-loop counterterm calculation still requires auxiliary dimension-eight
tree operators and double dimension-six insertions. The tadpole prescription
is independent of this counting.

The output still uses UV parameters. Each remaining loop order can replace
one factor of $m_L^2$ by a threshold of order $h M^2$. At loop order $j$,
the soft weight of a coefficient multiplying a dimension-$d$ operator can
therefore reach `MaxDimension - d + 2 (Loops - j)`. Only UV light masses
benefit from this allowance. Other weighted parameters together must still
satisfy `MaxDimension - d`. For the examples, the upper bounds on powers
of $m_L^2/M^2$ in the physical coefficients are

| Coefficient | One loop | Two loops |
|---|---:|---:|
| `C1` (mass squared) | 3 | 2 |
| `C2` (quartic) | 2 | 1 |
| `C3` (sextic, including the inverse heavy mass squared) | 1 | 0 |

The program uses this prescription for all requests. Omit
`BasisConversionCounting` in new input files. The explicit value `EFTSoftMass`
in earlier requests is accepted as a redundant declaration. Other values
are rejected. Regenerate results obtained with a different prescription.

## Outputs and reconstruction

| File | Contents |
|---|---|
| `green/coefficients.wl` | Clean-symbol Green coefficients truncated to the requested order |
| `physical/basis.wl` | Clean-symbol physical action and the operator normalization |
| `physical/coefficient-map.wl` | Symbolic conversion, Green loop inputs, and precision corrections for the physical coefficients |
| `physical/coefficients.wl` | Clean-symbol matched physical Wilson rules |
| `run-report.json` | Status, input hashes, toolchain, checks, timings and artifact paths |

Internal computations isolate UV, EFT and physical-basis symbols in hashed contexts,
while the four published `.wl` result files strip internal contexts to clean symbols
and pass an automatic `ReconstructPhysicalCoefficients` round-trip check before
publication. Apply the Green rules to the original Green action. Apply the physical
rules to the `Lagrangian` field of the physical basis file.

A run writes `"Status": "running"` before matching. On success it publishes the
four files and records their SHA-256 hashes in `PublishedResultFiles` with
`"Status": "complete"`. A failed run can leave a `"failed"` report alongside
older coefficients. An interrupted kernel can leave the status at `"running"`.
Check the command's exit status and the report for the intended run before
loading files. A failure before matching starts can leave the previous report
untouched.

To replay a completed run from the repository root, set `out` to the directory
that contains its report. Use `"results-example1/"` for the [custom output example](../README.md#quick-start). The shell assignment to `FM2_OUTPUT` applies
only to that command. The following code uses the default directory:

```wolfram
Get["src/wolfram/FeAmMatch2.wl"];
out = "example/example1/output/";
report = Import[out <> "run-report.json", "RawJSON"];
If[AssociationQ[report] && report["Status"] === "complete",
  green = Get[out <> "green/coefficients.wl"];
  map = Get[out <> "physical/coefficient-map.wl"];
  greenForConversion = GreenRulesForConversion[map, green];
  physical = ReconstructPhysicalCoefficients[map, green],
  Print["No completed run in ", out]; Abort[]
];
```

The repository ships four reference `.wl` files per example without a run
report. To replay those files in a clean checkout, use the following code.
Only skip the report check for known reference files.

```wolfram
Get["src/wolfram/FeAmMatch2.wl"];
out = "example/example1/output/";
green = Get[out <> "green/coefficients.wl"];
map = Get[out <> "physical/coefficient-map.wl"];
greenForConversion = GreenRulesForConversion[map, green];
physical = ReconstructPhysicalCoefficients[map, green];
```

For manual conversion, use `greenForConversion`. It reconstructs the finite
Green coefficients used by `ApplyBasisConversion` before the final power-counting
cut, including the additional light-mass terms in `GreenPrecisionCorrections`.
This precision refers to the computed expansion for the same operator basis.
It does not include Laurent poles, positive powers of epsilon or all orders in
the light masses. The two lists can coincide when no extra terms are needed.
Both functions take the original target-order `green` as input. Passing restored
rules back to either function fails the digest check if the rules changed.

For a live `result = RunMatching[task, directory, config]`, use
`result["GreenRulesForConversion"]` for the actual inputs and `result["GreenRules"]`
for the target-order rules. Both use the internal task symbols.
`result["GreenLagrangian"]` continues to use the target-order rules.

Use the map and Green rules from the same run. Version 3 binds the exact Green rules (independent of list order)
to the task, Green basis, tadpole prescription, counting, conversion rules
and extra precision. Regenerate earlier maps. Load the unmodified files in
a fresh kernel before assigning numerical values. To check provenance even
when different tasks give identical Green coefficients, supply the expected
task identity as a third argument to either function, for example
`GreenRulesForConversion[map, green, report["TaskIdentity"]]` or
`ReconstructPhysicalCoefficients[map, green, report["TaskIdentity"]]`.
The digests detect accidental mixing or changes to trusted local files.
The run report records
`Matching.BasisConversionCounting`, `Matching.ConversionMaxDimension`, wall-clock
time and stage events. Nested events can overlap.

## Expansion orders

`PlanMatching[task]` returns a `Precision` budget and a list of channel tasks.
The run report stores their numerical limits in `ExpansionPlan`. The
`momentum_cap` counts powers of external momenta. The `taylor_order` counts
powers of external momenta and light masses together. FORM applies both
limits as it expands each propagator. The `epsilon_order` specifies the
highest Laurent power needed in the matching amplitude. Individual master
integrals may require higher orders when their prefactors have poles.

For a dimension-six calculation through two loops, the bundled models use
the following limits.

| External legs | Momentum cap | Tree and two-loop Taylor order | One-loop Taylor order |
|---|---:|---:|---:|
| 2 | 4 | 4 | 6 |
| 4 | 2 | 2 | 4 |
| 6 | 0 | 0 | 2 |

At one loop a mass threshold in a subsequent insertion can consume two powers
of light mass. The six-point channel therefore keeps the light-mass-squared
term even at zero external momentum. One-loop matching coefficients also
retain the linear term in epsilon for multiplication by a simple pole.
Both reserves disappear for a standalone one-loop calculation. Counterterm
insertions at two loops use the final momentum and Taylor limits. The EFT
pole calculation needs auxiliary tree vertices through dimension eight,
while the physical-basis conversion uses the requested dimension six.

## Graph selection and zero-momentum compression

For UV matching, a bridge is an internal propagator whose removal disconnects
the graph. The 1LPI selection excludes light-field bridges and allows
heavy-field bridges. With `heavy_tadpole_free`, the selector also removes
a heavy bridge if cutting it leaves one component
without physical external legs. Auxiliary sources do not count as physical
legs in this test. The one-loop UV and EFT pole calculations use 1PI graphs
and exclude every propagator bridge.

By default, QGRAF applies the selection rules it can express directly.
The graph helper then checks the generated diagrams. If the graph policy
lists field combinations in `zero_boundary_vertices`, the helper sorts each
combination once per task and counts matching vertices in each diagram,
regardless of field order. It rejects diagrams whose count exceeds
`max_zero_vertices`. The standard cards use an empty list and skip this count.

External momenta may be set to zero when `momentum_order` is zero and
either `taylor_order` is zero or the remaining expansion is flagged as
`zero_external_for_mass_expansion`. For example, the one-loop six-point
channel in the [expansion table](#expansion-orders) keeps the light-mass
correction through Taylor order two at zero external momentum.

Graph compression has a further requirement. After subtracting the free
action, the generator checks the interaction terms once per batch. A single
derivative term with a nonzero coefficient disables compression for the batch.
The graph labels do not identify which legs carry derivatives, so grouping
could combine vertices with different momentum dependence. When compression
is enabled, the helper sums the signed symmetry factors of equivalent graphs
and drops groups whose total weight vanishes.

To inspect individual diagrams, pass `"ZeroMomentumCompression" -> False`
in the Wolfram configuration association. This leaves the external-momentum
prescription in place. Set `"QGRAFPreselection" -> False` to enumerate the
candidates before applying the graph policy in the helper. Both options
default to `True`. The TOML `[run]` table accepts only the three keys listed
in [Parallel runs and recovery](#parallel-runs-and-recovery).

For a fresh run with `FM2_KEEP_WORK=1`, open the task directories under
the `WorkDirectory` recorded in `run-report.json`. The file
`graph-decisions.jsonl` records the decision for each graph emitted by QGRAF.
`zero-momentum-groups.json` records the policy, counts and grouping weights.
`graphs-selected.json` contains the graphs passed to amplitude generation.

## Parallel runs and recovery

The supplied command-line configuration uses the settings below.
A positive Julia count reuses workers. Zero launches a separate Julia process
for each task. The scheduler limits the worker count to the number of pending
tasks and collects results in their original order. Small models may run
faster with one Julia worker. Independent FORM reductions can run in parallel.

Wolfram sends the list of pending tasks to the persistent Julia workers once
per batch. A worker claims a task by atomically creating its claim directory.
After publishing the result marker it can claim another task immediately,
even while the Wolfram kernel is integrating an earlier result. Each batch
has a unique directory. Claims remain valid until every worker has finished.
The kernel validates the graph files before integration. Verified cache hits
and resumed tasks go directly to the integrator. The original indices determine
the summation order. A generation or integration failure cancels the batch
and prevents publication of partial results. With zero persistent workers
each generation request runs synchronously.

`IntegrationsStartedWithGenerationPending` counts integration starts at which
at least one requested task still lacked a response.
`GenerationIntegrationBatch` measures elapsed time for the whole batch.
With persistent workers, `GenerateUVTask` and `GenerateInsertionTask` use the
worker's start and finish times. The kernel may validate files later.
Generation and integration timings can overlap. Do not add them to estimate
elapsed time.

On a fresh run with intermediate reuse disabled, Julia workers start loading
FeAmGen and compiling the task handler while the kernel resolves the basis and
exports the theory. Workers run with Julia's `-O1` setting. The event
`JuliaWorkerReadyWait` measures how long the kernel waits for workers at
dispatch. Each worker keeps just its most recent UFO model in memory.
Reuse requires the same resolved model directory, model name, gauge flag and
names and SHA-256 digests of the UFO Python sources. Each card still has its
own momentum settings, graph selection, amplitude generation and export.
No model object survives the run.

For newly generated tasks, `GenerationTimings` in `run-report.json` records
the process ID, task ID, vertex order, graph count, `ModelReused` and five
durations in seconds. `ModelSeconds` includes source validation.
`QGRAFSeconds` includes model preparation and enumeration.
`SelectionSeconds` includes the graph helper and file conversion.
`AmplitudeSeconds` is zero when no graphs survive selection.
`ExportSeconds` covers the amplitude JSON export. These worker timings
exclude process startup and may overlap across workers.

```toml
[run]
JuliaWorkers = 2
FORMWorkers = 1
ReuseIntermediates = true
```

The Wolfram API accepts the same keys in the configuration association.
Direct kernel calls default to one persistent Julia worker, one FORM worker
and no disk cache. An explicit `"JuliaWorkers"` value takes precedence over
both legacy settings. If the count is absent, `"PersistentJuliaWorker" -> False`
selects zero workers unless `FM2_PERSISTENT_JULIA=1` selects one.

The cache is private to an output directory. Its namespace depends on the
matching task, package sources, external tools and runtime identities. Diagram
keys also include the process card, graph policy and UFO input files, ignoring
the creation date in the FeynRules header. FORM keys include the exact job,
executable and asset fingerprints. Each entry has a content digest that is
checked before and after copying. Missing or damaged entries are recomputed.
New entries are published only after the calculation and output checks succeed.

Only generated amplitudes, selected graph data and FORM result files are reused,
including jobs for the one-loop counterterm diagrams, tensor reduction and vacuum
integrals. Each run rebuilds counterterms, performs the Laurent checks and solves for
the WCs. Cached runs do not regenerate the full Julia diagnostic files.
Use trusted local output directories. For a complete new graph trace, turn off
`ReuseIntermediates` and run without `FM2_RESUME`. The cache can be removed when
no job is running. The `IntermediateCache` report lists worker counts, hits, misses,
rejected entries and write errors. Absent counters are zero.

Set `FM2_OUTPUT` to use an alternate output directory. Successful reruns replace
program outputs from the prior run. A failed run keeps its work directory and
reports the failed stage and available diagnostic files. To reuse its verified
generation checkpoints, fix the failure and run again against the same output
directory with `FM2_RESUME=1`. To retain the detailed work files after success,
run with `FM2_KEEP_WORK=1`. These files include the graph data, integral jobs and
the detailed loop assembly.

If the environment check reports a missing executable or marker file, correct
the indicated entry and repeat the build. For UFO, QGRAF or FORM failures, use
the failed stage and log paths in the report. A saved toolchain check is reused
only while its tool and dependency identities still match.

## Local regression checks

### Standard suite

After building the package, run the suite from the repository root.
The optional first argument gives the check output directory. If omitted,
the script creates a temporary directory.

```bash
bash src/check/run.sh "$(mktemp -d /tmp/fm2-check-XXXXXXXX)"
```

The RGE, map-binding and Green precision tests read `example/example1/output/`
and `example/example2/output/` by default. Wait for both runs to finish.
The map-binding test requires any existing report to have status `complete`
and matching task and coefficient digests. If a default run failed, rerun it
successfully or point the suite at a completed pair. To test custom outputs,
pass both directories explicitly. `FM2_OUTPUT` alone does not select the test inputs.

```bash
FM2_RESULT_1="$PWD/results-example1" FM2_RESULT_2="$PWD/results-example2" \
  bash src/check/run.sh
```

The runner resolves the toolchain, checks Julia worker reuse and the Python
helper contracts, then runs the Wolfram physics tests and the fixtures under
`src/check/`. The latter cover planning, generation queues, additional scalar
channels and local pole calculations. The script stops at the first failure.
The output directory contains `resolved-toolchain.json`, `helper-contracts.json`
and a separate `report.json` in each Wolfram check's subdirectory.

### Individual Wolfram checks

The following commands assume `FEAMMATCH2_WOLFRAM` points to the kernel.
The standard suite includes all six checks below. FeAmMatch2 launches batch
kernels with `-pacletreadonly` to avoid intermittent crashes on exit observed
with Wolfram 14.3 on Apple silicon. Install required paclets before running
these commands. This flag applies only to the launched kernel.

```bash
"$FEAMMATCH2_WOLFRAM" -pacletreadonly -script tests/cache-and-poles.wls
"$FEAMMATCH2_WOLFRAM" -pacletreadonly -script tests/physics-consistency.wls
"$FEAMMATCH2_WOLFRAM" -pacletreadonly -script tests/soft-interactions.wls
"$FEAMMATCH2_WOLFRAM" -pacletreadonly -script tests/soft-mass-rge.wls
"$FEAMMATCH2_WOLFRAM" -pacletreadonly -script tests/map-binding.wls
"$FEAMMATCH2_WOLFRAM" -pacletreadonly -script tests/green-precision.wls
```

Use the same `FM2_RESULT_1` and `FM2_RESULT_2` settings as in the standard suite.
For the precision test, set `FM2_EVIDENCE_1` and `FM2_EVIDENCE_2`
to the respective retained `loop-evidence.wl` files to compare all six inputs
at each loop order against the finite terms before truncation.

For example, after running both examples with `FM2_KEEP_WORK=1`, replace
the two paths below with the output directories that contain `run-report.json`.

```bash
(
  set -e
  export FM2_RESULT_1="$PWD/results-example1"
  export FM2_RESULT_2="$PWD/results-example2"
  evidence() {
    "${FEAMMATCH2_PYTHON:-python3}" -c 'import json, pathlib, sys
out = pathlib.Path(sys.argv[1])
report = json.loads((out / "run-report.json").read_text())
if report.get("Status") != "complete":
    sys.exit(f"No completed run in {out}")
work = report.get("WorkDirectory")
if not work:
    sys.exit("Rerun with FM2_KEEP_WORK=1 to retain loop evidence.")
print(pathlib.Path(work) / "loop-evidence.wl")' "$1"
  }
  FM2_EVIDENCE_1="$(evidence "$FM2_RESULT_1")"
  FM2_EVIDENCE_2="$(evidence "$FM2_RESULT_2")"
  export FM2_EVIDENCE_1 FM2_EVIDENCE_2
  "$FEAMMATCH2_WOLFRAM" -pacletreadonly -script tests/green-precision.wls
)
```

### Retained results and counterterm omissions

Run the omission test separately. It reads the first example's
`run-report.json` from `FM2_OUTPUT` and locates the retained work directory
through its `WorkDirectory` field. Use the same output directory for both
commands. The subshell keeps this setting local to the test.

```bash
(
  set -e
  export FM2_OUTPUT="$(mktemp -d /tmp/fm2-regression-XXXXXX)/example1"
  FM2_KEEP_WORK=1 bash example/example1/run.sh
  "$FEAMMATCH2_WOLFRAM" -pacletreadonly -script tests/counterterm-omissions.wls
)
```

To inspect a retained two-loop run, load the package and read the trusted
local file with `Get`. Set `out` to the example output directory.

```wolfram
Get["src/wolfram/FeAmMatch2.wl"];
out = "results-example1";
report = Import[FileNameJoin[{out, "run-report.json"}], "RawJSON"];
If[AssociationQ[report] && report["Status"] === "complete" &&
   StringQ[report["WorkDirectory"]],
  file = FileNameJoin[{report["WorkDirectory"], "loop-evidence.wl"}];
  two = Get[file];
  one = two["OneLoop"],
  Print["A completed run with FM2_KEEP_WORK=1 is required."]; Abort[]
];
```

When the two-loop result shares the one-loop pole and UV renormalization
records, the file stores them once. `Get` reconstructs the complete
association with the original key order. The restored entries satisfy
`two["LocalDirectionData"] === one["LocalPoleData"]` and
`two["UVTreeCounterterms"]["UV"] === one["UVRenormalization"]`.
Distinct records are written in full.

### Scope of the physics checks

The RGE regression uses the UV potential beta functions and
the physical EFT beta functions in Eq. (42) cited above. It re-expands
the one-loop residual under the enhanced mass shift before imposing the
two-loop soft cut. For the tadpole-free example it includes the running
of the heavy-light cubic before setting its value to zero. This tests
scale dependence for these two models only. Scale-independent finite
parts still require separate comparisons.

The omission test reads trusted local run artifacts, tags the tree-level
dimension-six and dimension-eight vertices and reintegrates the quadratic
insertion graphs. Removing the tags must reproduce the original Laurent
results. Omitting a single dimension-eight insertion, a pair of dimension-six
insertions or the heavy tadpole insertion must leave logarithmic poles in
example 1. Dropping the linear epsilon terms must change the finite matching
result. These sensitivity tests use the same diagram and reduction engines
as the matching run.

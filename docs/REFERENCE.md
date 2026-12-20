# FeAmMatch2 reference

## Tools and configuration

Run the commands in the [quick start](../README.md) from the source directory. In `config.toml`, a nonempty entry takes priority over the corresponding environment variable. Executable discovery then searches the usual commands on `PATH`. A Mathematica package entry identifies its root directory.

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

The launch scripts start the configuration reader using `FEAMMATCH2_PYTHON` or `python3` from `PATH`. Set `FM2_TOOLCHAIN` to select another TOML or legacy JSON configuration file. If TFORM is unspecified, FeAmGen uses serial FORM. A user-supplied physical basis bypasses ABC4EFT in the Wolfram interface. The paper examples use ABC4EFT.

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

The planner derives off-shell channels from the Green operator responses.
FeynRules exports the UFOs, QGRAF enumerates graphs, and the FeAmGen adapter
assembles amplitudes. FORM performs the hard expansion and vacuum normalization.
OPITeR and the sunset recurrences reduce integrals in exact dimension.
The master-integral stage forms the Laurent expansion before matching.
At two loops the matching combines the two-loop UV all-hard amplitude, the
UV one-loop counterterm insertion and the EFT one-loop counterterm direction.
The one-loop terms through order epsilon contribute through products with poles.
The overall EFT two-loop counterterms are inferred along the matching trajectory.
The final conversion normalizes kinetic terms and applies iterative local field
redefinitions through conversion dimension `MaxDimension + 2 * Loops` for
operators with field multiplicity `n <= MaxDimension`. Tree-level higher-dimensional
Green operators are extracted automatically from the classical heavy-field EOM,
one-loop higher-dimensional Green operators (at two loops) are projected from the
already-computed one-loop hard amplitudes, and higher-dimensional physical-basis
operators are generated automatically via ABC4EFT unless an explicit higher-dimensional
physical basis is provided.

## Outputs and reconstruction

| File | Contents |
|---|---|
| `green/coefficients.wl` | Clean-symbol rules for the Wilson symbols in the input Green action |
| `physical/basis.wl` | Clean-symbol physical action and the operator normalization |
| `physical/coefficient-map.wl` | Symbolic conversion, Green loop inputs, precision corrections, and higher-dimensional Green/physical metadata needed at conversion precision |
| `physical/coefficients.wl` | Clean-symbol matched physical Wilson rules |
| `run-report.json` | Status, input hashes, toolchain, checks, timings and artifact paths |

Internal computations isolate UV, EFT and physical-basis symbols in hashed contexts,
while the four published `.wl` result files strip internal contexts to clean symbols
and pass an automatic `ReconstructPhysicalCoefficients` round-trip check before
publication. Apply the Green rules to the original Green action. Apply the physical
rules to the `Lagrangian` field of the physical basis file. The conversion can also
be replayed without generating diagrams:

```wolfram
map = Get["output/physical/coefficient-map.wl"];
green = Get["output/green/coefficients.wl"];
physical = ReconstructPhysicalCoefficients[map, green];
```

Some conversions use extra terms from the Green action before the final
power-counting truncation. The map includes these terms explicitly and keeps the
published Green rules at the requested order. The report records wall-clock
time and stage events. Nested events can overlap.

## Parallel runs and recovery

The optional `[run]` table accepts integer `JuliaWorkers` and `FORMWorkers` values.
A positive Julia count reuses workers; zero starts Julia for each batch.
Independent FORM reductions can run in parallel. For example:

```toml
[run]
JuliaWorkers = 2
FORMWorkers = 2
```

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

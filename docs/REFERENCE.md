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

## Basis conversion counting

The hard expansion uses the UV light mass. The physical basis conversion
normalizes the kinetic term and counts the matched EFT mass parameter as soft.
Its square must remain of order $p^2$ after threshold corrections, which can
require tuning the UV light mass. This counting applies to the mass in the
EFT Lagrangian.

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
| `green/coefficients.wl` | Clean-symbol rules for the Wilson symbols in the input Green action |
| `physical/basis.wl` | Clean-symbol physical action and the operator normalization |
| `physical/coefficient-map.wl` | Symbolic conversion, Green loop inputs, and precision corrections for the physical coefficients |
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
published Green rules at the requested order. The map stores the additional light-mass
terms in `GreenPrecisionCorrections`. Use the map and Green rules from the
same run. Reconstruction accepts only v2 soft-mass maps with a conversion
dimension equal to the target dimension. The run report records
`Matching.BasisConversionCounting`, `Matching.ConversionMaxDimension`, wall-clock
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

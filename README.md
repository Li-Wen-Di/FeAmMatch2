# FeAmMatch2

**FeAmMatch2** is an automated diagrammatic two-loop effective field theory (EFT) matching package based on hard-region expansion. It matches real scalar ultraviolet (UV) theories to low-energy EFT Lagrangians from tree level through two loops (target operators up to dimension six) and outputs analytic Wilson coefficients in both the **Green basis** and a **canonically normalized physical basis**.

For custom model specifications, the Wolfram API, parallel execution and checkpoint recovery, physics conventions, and troubleshooting, see [docs/REFERENCE.md](docs/REFERENCE.md).

---

## Features and Scope

- **End-to-end diagrammatic matching**: Supports off-shell matching at tree level ($L = 0$), one loop ($L = 1$), and two loops ($L = 2$) for target operator dimensions $d_{\max} \in \{4, 5, 6\}$.
- **Two-loop counterterm checks**: Off-shell UV matching retains one-light-particle-irreducible (1LPI) diagrams. The UV and EFT one-loop local counterterms come from one-particle-irreducible (1PI) diagrams. One-loop matching retains the higher low-energy orders and $\mathcal{O}(\epsilon)$ terms needed at two loops. Before extracting the finite part, the package checks logarithmic pole cancellation and projects the remaining poles onto the local Green basis. It infers the overall EFT counterterms along the matching trajectory.
- **Physical basis conversion**: Canonically normalizes the kinetic term and applies local field redefinitions. The conversion counts the matched EFT mass as soft and stops at $d_{\max}$ at every loop order.
- **Scope**: Real scalar UV theories with a single heavy mass threshold and corresponding real scalar EFTs (canonical, diagonal UV free action stationary at the origin; nonderivative renormalizable potential; nonzero reference light masses for two-loop local pole probes).

### Workflow

```text
UV.fr / EFTGreen.fr / request.json
        │
        ▼  FeynRules (UFO export and vertex validation)
        ▼  QGRAF + FeAmGen 1.1.5 (off-shell 1LPI / 1PI diagrams and amplitudes)
        ▼  FORM + OPITeR + sunsetIBP.h (hard expansion, tensor/vacuum reduction, Laurent expansion)
        ▼  Tree / one-loop / two-loop matching (including UV & EFT counterterm responses and O(ε) terms)
        ▼  Green-to-physical conversion (canonical normalization and field redefinitions)
        │
        ▼
output/{green,physical}/*.wl & run-report.json
```

---

## Requirements and Dependencies

Use paths with **ASCII characters only and no spaces** for the package directory, dependency installations, and output directories. Before running the relative script paths below, change into the package root:

```bash
cd "/absolute/path/to/FeAmMatch2"
```

| Component | Requirement | Tested version | `config.toml` key | Environment variable |
|---|---|---|---|---|
| Wolfram Kernel | Required | 14.3 | `WolframExecutable` | `FEAMMATCH2_WOLFRAM` |
| Julia | Required | 1.10.12 | `JuliaExecutable` | `FEAMMATCH2_JULIA` |
| Python | Required | 3.12.13 ($\ge 3.11$; 3.9/3.10 require `tomli`) | `PythonExecutable` | `FEAMMATCH2_PYTHON` |
| FORM | Required | 5.0.2 | `FORMExecutable` | `FEAMMATCH2_FORM` |
| TFORM | Optional | 5.0.0 | `TFORMExecutable` | `FEAMMATCH2_TFORM` |
| QGRAF | Required | 4.0.5 | `QGRAFExecutable` | `FEAMMATCH2_QGRAF` |
| FeynRules | Required | 2.3.49 | `FeynRulesDirectory` | `FEYNRULES_DIRECTORY` |
| ABC4EFT | Required for automatic physical bases | 1.1.0 | `ABC4EFTDirectory` | `FEAMMATCH2_ABC4EFT` |

- **Bundled / managed components**: `FeAmGen 1.1.5` is installed automatically into the `packages/` Julia project by `build.sh`; `OPITeR` and `sunsetIBP.h` are distributed with the package.
- **Resolution priority**: Nonempty entry in `config.toml` > corresponding environment variable > `PATH` (for executables).
- Point `FeynRulesDirectory` to the directory containing `FeynRules.m`, and `ABC4EFTDirectory` to the directory containing `Kernel/init.m`.
- If `TFORM` is left unset, FeAmGen falls back to serial `FORM`. Both bundled examples use automatic physical bases and therefore require ABC4EFT; custom workflows that supply an explicit physical basis do not require ABC4EFT.

---

## Quick Start

### 1. Configure and verify the environment

Edit [config.toml](config.toml) in the package root with any paths that need to be specified (or set the corresponding environment variables), then run:

```bash
bash check-env.sh
```

If any dependency is missing or invalid, the output identifies the exact configuration key or environment variable to set. To use an alternate configuration file, set `FM2_TOOLCHAIN=/path/to/custom.toml`.

### 2. Build the local environment

```bash
bash build.sh
```

This verifies `packages/sunsetIBP.h`, extracts and checks the `OPITeR` integral tables, installs `FeAmGen 1.1.5` and its dependencies into the `packages/` Julia project (creating a local `packages/Manifest.toml`), and runs the full toolchain check.

### 3. Run the bundled two-loop examples

```bash
bash example/example1/run.sh
bash example/example2/run.sh
```

The bundled configuration uses two persistent Julia workers and one FORM worker.
Julia workers claim the next graph task as soon as they finish the previous
one, even during a long FORM integration. The solver checks completed batches
before integration and sums results in the original task order.
The run report records the [expansion orders](docs/REFERENCE.md#expansion-orders)
chosen for each channel.
Set `JuliaWorkers = 1` on memory-constrained machines or `JuliaWorkers = 0` to
launch a separate Julia process for each task. Repeated runs reuse verified
diagram and FORM intermediates in `output/.fm2-cache/`. For a fresh graph trace,
set `ReuseIntermediates = false`, leave `FM2_RESUME` unset and run with
`FM2_KEEP_WORK=1`. See [cache and recovery settings](docs/REFERENCE.md#parallel-runs-and-recovery).

At zero external momentum, the generator can group equivalent diagrams
when all interaction vertices are free of derivatives. The one-loop six-point
channel still retains its light-mass correction. See
[graph selection and zero-momentum compression](docs/REFERENCE.md#graph-selection-and-zero-momentum-compression).

Outputs are written to each example's `output/` directory by default (a successful rerun replaces previous outputs). Set `FM2_OUTPUT` to write to a different directory:

```bash
FM2_OUTPUT="$PWD/results-example1" bash example/example1/run.sh
```

---

## Bundled Examples

Both examples perform dimension-six two-loop matching for a UV theory with one real heavy scalar $H$ (mass $M$) and one real light scalar $\phi$ (mass $m_L$), sharing the Green-basis EFT Lagrangian defined in `example/*/input/EFTGreen.fr`:

$$\mathcal{L}_{\mathrm{EFT}}^{\mathrm{Green}} = \frac{1}{2} Z_G (\partial_\mu \phi)^2 - \frac{1}{2} m_G^2 \phi^2 - \frac{C_{4G}}{4!}\phi^4 - \frac{C_{6G}}{6!}\phi^6 - \frac{C_{DG}}{4!}\phi^3 \Box \phi - \frac{C_{\Box G}}{2}(\Box \phi)^2$$

The corresponding program symbols are `ZG, mG2, C4G, C6G, CDG, CBoxG` (with $1/M^2$ absorbed into the dimension-six coefficients, giving mass dimension $-2$), and the EFT light-field reference propagator mass is denoted `mG`.

The hard expansion uses the UV light mass $m_L$. The physical basis conversion counts the EFT mass as soft. Results remain in UV parameters, including the extra one-loop powers of $m_L^2/M^2$ needed at two loops. Both examples use this prescription without a counting option. See [the counting rules](docs/REFERENCE.md#basis-conversion-counting).

| Example | UV interactions | Request settings |
|---|---|---|
| `example1` | $-\frac{\lambda_0}{4!}\phi^4 - \frac{\lambda_2}{4}H^2\phi^2 - \frac{\lambda_1}{2}H\phi^2 - \frac{\kappa_H}{3!}H^3 - \frac{\lambda_H}{4!}H^4$ | `Loops: 2`, `MaxDimension: 6`, `Tadpole: "MSbar"` |
| `example2` | Sets $\lambda_1 = 0$, cancels heavy-field tadpoles, and assigns soft power-counting weight 1 to $\kappa_H$ | `Loops: 2`, `MaxDimension: 6`, `Tadpole: "heavy_tadpole_free"`, `ParameterWeights: {"kappaH": 1}` |

---

## Output Files and Reading Results

| File | Contents |
|---|---|
| `green/coefficients.wl` | Green-basis Wilson coefficient rules at the requested order for `input/EFTGreen.fr` |
| `physical/basis.wl` | Physical-basis Lagrangian, operator normalizations, and symbol metadata |
| `physical/coefficient-map.wl` | Explicit Green-to-physical conversion rules (including additional light-mass terms needed before truncation) |
| `physical/coefficients.wl` | Final physical-basis Wilson coefficients (`C1, C2, C3, ...`) |
| `run-report.json` | Run status, model and toolchain fingerprints, stage timings, checks, and file index |

To load the results in Wolfram Kernel and replay the physical-basis conversion from the Green-basis coefficients (using `example1`):

```wolfram
Get["src/wolfram/FeAmMatch2.wl"];

out = "example/example1/output/";
green = Get[out <> "green/coefficients.wl"];
map = Get[out <> "physical/coefficient-map.wl"];
greenForConversion = GreenRulesForConversion[map, green];
physical = ReconstructPhysicalCoefficients[map, green];

basis = Get[out <> "physical/basis.wl"];
matchedLagrangian = basis["Lagrangian"] /. physical;
```

- Published `.wl` files use clean symbols directly (`M`, `mL`, `lambda0`, ..., `C1`, `C2`, `C3`, `h`, `mu`, `Clausen2`).
- For manual basis conversion, use `greenForConversion`. It includes the extra light-mass terms needed before the final truncation. A live `RunMatching` result provides the same precision in `result["GreenRulesForConversion"]` and the target order in `result["GreenRules"]`.
- Pass the original `green` to `ReconstructPhysicalCoefficients`. It restores the extra terms internally.
- Use the v3 map together with the unmodified Green rules from the same task. Regenerate older maps. An optional third argument checks the expected task identity. See the [soft-coupling conditions and reconstruction checks](docs/REFERENCE.md#basis-conversion-counting).

---

## Regression Checks

After the build, run the standard suite from the repository root.

```bash
bash src/check/run.sh
```

The suite covers the toolchain helpers, graph generation, matching, pole
checks and basis conversion. The counterterm omission test requires a
retained run of `example1` and runs separately. See the
[regression instructions](docs/REFERENCE.md#local-regression-checks) for
that test and for checking freshly computed coefficients from both examples.

## Repository Layout

```text
FeAmMatch2/
├── config.toml          # Toolchain and runtime configuration template
├── check-env.sh         # Environment and dependency check script
├── build.sh             # OPITeR table extraction and Julia/FeAmGen setup
├── docs/
│   └── REFERENCE.md     # Custom models, Wolfram API, parallel/resume options, physics conventions
├── example/
│   ├── example1/        # Example 1 (with λ1, MSbar tadpoles): inputs, run script, reference outputs
│   └── example2/        # Example 2 (λ1 = 0, heavy_tadpole_free, soft κH): inputs, script, outputs
├── packages/            # Julia project definition, OPITeR and sunsetIBP.h assets, checksum manifest
├── tests/               # Wolfram physics, cache, precision, and counterterm regression tests
└── src/
    ├── wolfram/         # Core matching, renormalization, master-integral, and basis-conversion engine
    ├── julia/           # Off-shell scalar FeAmGen adapter and persistent worker
    ├── python/          # UFO normalization, QGRAF runner, graph compression, FORM jobs, and CLI
    ├── Kernel/          # Wolfram package entry point
    └── check/           # Standard test runner, toolchain checks, and model fixtures
```

# Step-by-step guide: running an RDP benchmark

This guide covers the workflow from a local implementation change to a comparison of benchmark results. Run the commands yourself; this document does not run tests automatically.

## Working directories

| Purpose | Directory |
| --- | --- |
| DecisionProgramming implementation | Your local checkout of `DecisionProgramming.jl` |
| Benchmark environment, configuration and scripts | `benchmarks/rdp/` in the `benchmarks/rdp` branch |

The examples below use the author's Windows directory layout. Adjust these two paths for your computer. Run the PowerShell sections in the same terminal session so these variables remain available.

```powershell
$sourceRepo = "G:\My Drive\Doutorado\Aalto\DecisionProgramming.jl"
$benchmarkRoot = "G:\My Drive\Doutorado\Aalto\DecisionProgramming-RDPBenchmarks\benchmarks\rdp"
```

Recorded experiments used Julia 1.11.1. Optimization runs require Gurobi and a valid license. The RDP and benchmark directories use separate Julia environments.

## 1. Inspect the implementation change — PowerShell

Save your edited files in VS Code. In the PowerShell terminal:

```powershell
Set-Location -LiteralPath $sourceRepo
git branch --show-current
git log -1 --format="%H%n%s"
git status --short
git diff -- src/decision_model.jl
```

Check that the diff contains only the changes you intend to test. If Git opens a pager, press Q to exit.

## 2. Commit and publish the implementation change — PowerShell

Explicitly stage the files that belong to the change. For example:

```powershell
git add -- src/decision_model.jl
git commit -m "Group observable segments before building strategy constraints"
git push
git rev-parse HEAD
```

For subsequent changes, adapt the commit message and the files you stage. Copy the full commit hash. Confirm that the push completes successfully: the benchmark installs the commit published on GitHub.

## 3. Update experiment.toml — PowerShell and editor

```powershell
Set-Location -LiteralPath $benchmarkRoot
code experiment.toml
```

In the existing `[rdp]` section, replace only the value of `commit`:

```toml
commit = "FULL_HASH_OF_THE_NEW_COMMIT"
```

In the existing `[benchmark]` section, check:

```toml
warmup = true
repetitions = 3
```

Do not duplicate the sections. Preserve the remaining fields, instances, seeds and parameters used for the reference run. The Oil and Turbine benchmark scripts use `probability_cut=false`. Save the file.

## 4. Install the commit in the benchmark environment

Editing `experiment.toml` does not install the new implementation. You must also update the package in the benchmark environment.

From the benchmark directory, run in PowerShell:

```powershell
julia --project=.
```

When the `julia>` prompt appears, run the following commands. Use the same hash you entered in `experiment.toml`:

```julia
using Pkg

Base.active_project()

Pkg.add(PackageSpec(
    url = "https://github.com/luizahenriques/DecisionProgramming.jl",
    rev = "FULL_HASH_OF_THE_NEW_COMMIT",
))

Pkg.status()
```

The active project must be the `Project.toml` inside your benchmark directory, rather than the implementation checkout or your global Julia environment.

Check that the manifest records the same commit as the configuration:

```julia
using TOML

config = TOML.parsefile("experiment.toml")
manifest = TOML.parsefile("Manifest.toml")
dp = only(manifest["deps"]["DecisionProgramming"])

println("Configured: ", config["rdp"]["commit"])
println("Installed:  ", get(dp, "repo-rev", ""))
println("Match:      ", get(dp, "repo-rev", "") == config["rdp"]["commit"])
```

The last result must be `true`. Then exit Julia:

```julia
exit()
```

Run `Pkg.add` inside the Julia REPL as shown above. During the original workflow, passing the command through `julia -e` in PowerShell stripped quotation marks and caused a `ParseError`.

To install the environment already recorded in the published manifest without selecting a new RDP commit, use:

```powershell
julia --project=. -e 'using Pkg; Pkg.instantiate()'
```

The New DP loader reads the two model source files stored under `scripts/newdp/ac41d5199e335f27f7c62fc90d440c82003b4f8c/`. Keep these files with the benchmark. Their source repository and commit are credited in the README.

## 5. Run the benchmark — PowerShell

Back in PowerShell, from the benchmark directory:

```powershell
julia --project=. .\scripts\run_benchmark.jl
```

Wait for completion. The run uses the warm-up and repetition settings from `experiment.toml`. Keep measurement conditions consistent with the reference: computer, instances, seeds and parameters.

Results are written to a separate directory for each run:

```text
results/<commit_prefix>/<timestamp>/
```

Check that execution completed without errors and produced `VALIDATED.txt`. If validation fails, investigate before interpreting the timings. Do not create the marker manually.

The comparison script selects validated runs only. Previous results remain preserved.

## 6. Compare total wall-clock time — PowerShell

```powershell
julia --project=. .\scripts\compare_results.jl
```

The default metric is `WallTime_s`. It measures the formulation call; instance generation and validation are excluded.

## 7. Compare construction time — PowerShell

```powershell
julia --project=. .\scripts\compare_results.jl --metric=Construction_s
```

For changes to constraint construction, this metric is more directly related to the modified code. Also inspect the effect on total time. `Construction_s` does not necessarily measure all time outside the solver, and internal phase boundaries differ between the two formulations.

Comparison outputs are written to:

```text
comparisons/<timestamp>/
```

Open the corresponding `summary.csv`. Each comparison execution may create a new directory. Check the report's metric before comparing results.

## 8. Commands for comparing recorded results

Run these commands in the VS Code PowerShell terminal after a benchmark run has completed and passed validation. They read saved results without rerunning the optimization models.

### Total wall-clock time

```powershell
Set-Location -LiteralPath $benchmarkRoot
julia --project=. .\scripts\compare_results.jl --metric=WallTime_s
```

Record the output directory printed at the end. It contains the comparison for this metric.

### Model construction time

```powershell
Set-Location -LiteralPath $benchmarkRoot
julia --project=. .\scripts\compare_results.jl --metric=Construction_s
```

This is the primary comparison for the segment-grouping change. Wait for each command to finish before starting the next one.

### Solver time

```powershell
Set-Location -LiteralPath $benchmarkRoot
julia --project=. .\scripts\compare_results.jl --metric=Solver_s
```

### Find and open reports

Open the directory containing all comparisons:

```powershell
Invoke-Item .\comparisons
```

List summary files from newest to oldest:

```powershell
Get-ChildItem -LiteralPath .\comparisons -Recurse -File -Filter summary.csv |
    Sort-Object LastWriteTime -Descending |
    Select-Object LastWriteTime, FullName
```

Open the newest summary file in the default application:

```powershell
$latestSummary = Get-ChildItem -LiteralPath .\comparisons -Recurse -File -Filter summary.csv |
    Sort-Object LastWriteTime -Descending |
    Select-Object -First 1

if ($null -ne $latestSummary) {
    Invoke-Item -LiteralPath $latestSummary.FullName
} else {
    Write-Host "No summary.csv found under comparisons."
}
```

The newest file corresponds to the last comparison executed, not necessarily total wall-clock time. Check its metric and the directory printed by the script. When sharing results for analysis, provide the `summary.csv` for the intended metric.

## 9. Interpret the comparison

- The script selects the latest validated run for each commit.
- Oil and Turbine are evaluated separately.
- Check equivalence of results before drawing performance conclusions.
- Compare against the reference using the same warm-up and repetition protocol.
- Construction improvements may have a small effect on total time when the solver dominates execution.
- Small timing differences may reflect run-to-run variation. A single measurement is not enough to establish a consistent improvement.
- New DP is measured in each run, rather than treated as a frozen timing reference.

## Version references

| Version | Commit |
| --- | --- |
| V1 | `5f5ab64edcabfb31e243b1b5aa87289e5e7c9ffc` |
| V2 | `b7fb6a1a5229c00cf06b99b9dd72cd9636fc6e91` |
| V3 (formerly V4, renamed) | `0daefc7091e22b2a9f9e87bea7f90b4baa4af5d4` |
| Segment-grouping experiment (V4 in the published comparison) | `cbade2dfbdd79c08093c592ede9551a42632a7ee` |

The commit hash is the definitive version identifier. Always check it in the report. Excluded experiments remain in the historical results even when omitted from comparison plots.

## Troubleshooting

Actual script error messages are quoted unchanged below so they can be matched against the console output.

| Message or situation | Cause and action |
| --- | --- |
| `O commit instalado do RDP difere de experiment.toml.` | The configured and installed RDP commits differ. Repeat step 4 using exactly the hash in `experiment.toml`. |
| `ParseError` with an unquoted `url=https://...` | Quotation marks were lost between PowerShell and Julia. Run `Pkg.add` inside the Julia REPL as in step 4. |
| `using Pkg` fails in PowerShell | This is Julia code. Run it after opening the REPL and seeing the `julia>` prompt. |
| `Pkg.add` cannot find the commit | Check the hash, repository URL and successful completion of `git push`. |
| The active environment is the global Julia environment or the Aalto environment | Exit the REPL, change to the benchmark directory in PowerShell and run `julia --project=.`. |

## Workflow summary

Save implementation changes → inspect diff → commit → push → copy hash → update `experiment.toml` → install the same hash in the benchmark environment → run benchmark → check validation → generate comparisons.

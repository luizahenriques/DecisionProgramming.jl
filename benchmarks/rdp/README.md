# RDP vs New DP — Reproducible Benchmarks

Benchmark experiments organized by Luiza Henriques during her research
visit to Aalto University.

This directory documents the implementation and performance evaluation
of Reformulated Decision Programming (RDP) in DecisionProgramming.jl,
compared with the New DP implementation ran by @toubinaattori/Decision-Programming-new-formulation

## Scope

- Oil Wildcatter and turbine examples.
- Shared instance generation with recorded random seeds.
- Expected-value comparisons on the original utility scale.
- RDP probability-mass validation.
- Preparation, construction, solver and wall-clock timings.
- Historical results across RDP implementation revisions.

The current experiment uses warm-up runs and three measured repetitions,
as configured in `experiment.toml`. Historical runs retain their own settings.

## Contents

- `scripts/`: instance generation, execution, validation and comparison.
- `data/`: instance settings and seeds.
- `results/`: recorded runs, validation results, metadata and source snapshots.
- `comparisons/`: generated summaries and plots.
- `experiment.toml`: selected commits and experiment settings.
- `Project.toml` and `Manifest.toml`: Julia environment.
- [BENCHMARK_GUIDE.md](BENCHMARK_GUIDE.md): detailed setup and execution instructions in English.
- [IMPLEMENTATION_NOTES.txt](IMPLEMENTATION_NOTES.txt): notes on the implementation changes.

## Requirements

- Julia 1.11.1, used for the recorded experiments.
- Gurobi with a valid license for optimization runs.
- Internet access to install the recorded dependencies.

## Run

From this directory:

```powershell
julia --project=. -e 'using Pkg; Pkg.instantiate()'
julia --project=. scripts/run_benchmark.jl
```

Each execution creates a new results directory and preserves the
configuration and scripts used. A `VALIDATED.txt` marker is written only
after all comparisons pass.

To generate comparisons from recorded results:

```powershell
julia --project=. scripts/compare_results.jl
```

Timing results depend on the machine, software environment and experiment
settings. Consult each run's metadata before comparing measurements.

## Implementations and credits

- RDP implementation and benchmark work: Luiza Henriques.
- DecisionProgramming.jl: https://github.com/gamma-opt/DecisionProgramming.jl
- New DP implementation: https://github.com/toubinaattori/Decision-Programming-new-formulation

The New DP loader uses source files from commit
`ac41d5199e335f27f7c62fc90d440c82003b4f8c`.
Those source files belong to the referenced project.

The current RDP experiment targets commit
`cbade2dfbdd79c08093c592ede9551a42632a7ee`.
Historical results identify their respective commits and configurations.

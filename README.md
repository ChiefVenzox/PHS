# PHS

**Evolving Intelligence, Not Parameter Count.**

**Experimental Research — V0.1 — Under Active Development**

PHS studies whether reusable computational structures can acquire capabilities while reducing repeated work, storage growth and unnecessary accelerator use. It is a Swift research prototype, not a general intelligence system or a completed architecture. Project owner: **ChiefVenzox**, the GitHub account designated for this repository in the project directive.

## Original foundation

The owner's original notes preserve `A₆₄ + g = C` and `C₃₂₊₃₂ + S × T₆₄ = E`; subscripts are bit widths. The precise meanings of `+` and `×` remain open. The six original directional frames are Up `1`, Right `01`, Diagonal `010`, Back `10`, Line `0100`, Double line `1010`. The owner selection rule is `Bmax=max(B₁,…,Bₙ)` and `K={Nᵢ:Bmax−Bᵢ≤8}`. The [original source and handwritten diagrams](Original/) are preserved separately from experimental interpretations.

## Seven components

| Component | Research role |
|---|---|
| PHS-T | Independent ordered representation and tokenizer |
| PHS-O | Highest-scoring valid output and eight-point learning set |
| PHS-AI | Computational cycle and task acquisition |
| PHS-Sync | Directional symbols and experimental route semantics |
| PHS-Compute | Native Swift CPU and optional MLX numerical aggregation |
| PHS-Evolution | Reproduction, combination and reuse of structures |
| PHS-Lab | Controls, ablations, benchmarks and failure records |

See [architecture](ARCHITECTURE.md) for implementation boundaries.

## Current evidence

The V0.1 grid hypothesis evaluates 258 routes, with 128/128 on its fixed sealed bit-grid task and 61/128 on a changed objective without retraining. Two learned route pieces compose to solve a related task; ordinary sequential composition achieves the same output. An experimental shared-prefix execution plan preserves all candidate scores while reducing attempted primitive steps from 98,496 to 31,104 and CPU median scoring time from 2.492 to 0.722667 ms on one fixed workload (21 Release runs). This is measured computational reuse, not proof of new mathematical learning. A warm related-task search used 2 final candidates versus 42 cold, after 12 candidates were evaluated on prior subtasks.

Sustained PHFE storage grew from 12,860 to 1,655,211 bytes after 10,000 identical observations. The sustainability objective is therefore still open. A measured backend policy selected CPU over optional MLX for the current scoring workload. The original temporal and directional meanings, intrinsic truth without labels, broader task transfer, resource-safe observation admission and evolution beyond ordinary sequence remain unresolved.

## Build and reproduce

macOS Swift 6, Release configuration:

```sh
swift run -c release PHS
swift run -c release PHS --structural
swift run -c release PHS --adaptive
swift run -c release PHS --sustained
swift run -c release PHS --policy
```

MLX is optional. On macOS with Xcode and MLX Swift 0.29.1 available:

```sh
PHS_MLX=1 xcodebuild -scheme PHS -configuration Release -destination 'platform=macOS' -derivedDataPath .mlx-build build
.mlx-build/Build/Products/Release/PHS --gpu --structural
.mlx-build/Build/Products/Release/PHS --policy
```

CPU builds do not need the MLX dependency. No pretrained model, gradient optimizer, external tokenizer or evolutionary learning engine is used. See [reproduction details](Research/V0.1/Structural_2026-12-01/REPRODUCIBILITY.md), [current technical report](Research/V0.1/Structural_2026-12-01/PHS_V01_TECHNICAL_REPORT.md), [experiment ledger](Research/V0.1/Structural_2026-12-01/EXPERIMENT_RESULTS.json) and [open questions](Research/V0.1/Structural_2026-12-01/OPEN_MATHEMATICAL_QUESTIONS.md). Historical iterations remain under `Research/V0.1/`.

No software license is granted in this repository. A license requires an explicit owner decision.

# World Streaming

## Overview

Regional world streaming architecture designed to support
an expandable open world while preserving gameplay systems
and reducing rendering workload.

Status: implemented and experimentally validated.

## Architecture

- Spatial partitioning into 36-meter chunks.
- Regional MultiMesh batching.
- Independent player and drone observers.
- Dynamic chunk loading and activation.
- Automatic deactivation and unloading.
- Predictive loading based on observer movement.
- Spatial hysteresis and retention policies.
- Regional state persistence in memory.
- Visual handoff between original and streamed geometry.
- Hierarchical level of detail (HLOD).
- Retry policies and lifecycle recovery.

## HLOD

Three regional detail levels:

| Level | Distance | Representation |
|---|---:|---|
| Full | Below 72 m | Original geometry |
| Simplified | From 72 m | Reduced geometry |
| Distant | From 144 m | Further reduced geometry |

Distance hysteresis: 8 meters.

Detail selection considers the nearest enabled observer.
Original geometry and collision bodies remain preserved.

Geometry source data is retained independently of the
rendering backend to support automated headless testing.

## Validation

Environment:

- Debian Linux x86_64
- Godot 4.7.2
- Intel HD Graphics 4000
- OpenGL Compatibility
- 1280x720 with VSync

Results:

- 101/101 automated test suites passed.
- 71/71 dedicated HLOD checks passed.
- Project import and startup passed.
- Headless and OpenGL HLOD validation passed.
- 25 city regions registered.
- Up to 11 simultaneously simplified regions observed.

## Benchmark

Preliminary manual gameplay comparison:

| Metric | Without HLOD | With HLOD |
|---|---:|---:|
| Lowest interval average FPS | 51.62 | 52.72 |
| Worst interval P95 | 23.37 ms | 20.12 ms |

The benchmark used different manual gameplay trajectories.
Results do not establish a causal performance improvement.

## Execution

Enable world streaming:

    godot --path . -- --enable-world-streaming

Enable all experimental streaming features:

    godot --path . -- \
        --enable-world-streaming \
        --enable-visual-handoff \
        --enable-world-unloading \
        --enable-world-prediction \
        --enable-world-hlod

Enable performance monitoring:

    --benchmark

Run automated validation:

    python3 tools/ci/run_tests.py

## Known Limitations

- Streaming features remain experimental and opt-in.
- Original city geometry is generated at startup.
- Regional scenes are retained in memory.
- Persistence does not currently write to disk.
- HLOD uses instance reduction rather than merged meshes.
- Dimension-based filtering may remove thin visual details.
- Distant HLOD was not observed during gameplay benchmarks.
- Memory reduction has not been demonstrated.
- Final visual validation remains pending.
- Windows and macOS validation remains pending.

## Development Status

The planned streaming architecture is implemented.

Further optimization should be driven by measured
performance bottlenecks and visual requirements.

The next development focus is environmental textures
and material quality.

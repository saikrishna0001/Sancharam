# Budgets

Budgets are gates (PLAN.md section 8). All numbers are **proposals** until measured in Phase 0 and signed off at the Phase 0 gate. Measure with the F3 debug overlay, the Godot profiler and monitors.

## Performance budgets

Web column: kept for history only; the Web demo is dropped (D-21).

| Metric | Desktop (macOS) | Web demo |
| --- | --- | --- |
| Frame rate | 60 FPS at 1080p on the baseline Mac | 30 FPS or better at 720p in Chrome/Firefox |
| Frame time | up to 16.6 ms; physics up to 3 ms; scripts up to 4 ms | up to 33 ms |
| Draw calls | up to 1,500 | up to 600 |
| Visible triangles | up to 1.5 M | up to 400 k |
| VRAM | up to 512 MB | up to 128 MB |
| Download | installed size about 1 GB or less | 60 MB or less compressed |
| Startup | up to 10 s to menu | up to 20 s on broadband |
| Dynamic lights | 1 sun + up to 4 local | 1 sun + up to 2 local |
| Memory growth | under 5% over 30 minutes | under 5% over 30 minutes |

## Asset triangle budgets

| Asset | Budget |
| --- | --- |
| Character | up to 3k |
| Motorbike | up to 6k |
| Car | up to 8k |
| Bus / truck | up to 12k |
| Trailer | up to 6k |
| Building | up to 1.5k |
| Tree | up to 300 (LOD or impostor at distance) |
| Rock | up to 100 |
| Bush | up to 80 |
| Ground plant (fern, flower patch) | up to 60 |
| Prop | up to 300 |
| Grass blade | 1 |

## Hardware baselines

Profile plugged in, at a fixed window size and render scale. The weaker Mac is the performance baseline; the stronger one is the dev machine.

| Machine | Chip | Cores (CPU / GPU) | RAM | macOS | Display | Role |
| --- | --- | --- | --- | --- | --- | --- |
| MacBook Air (Mac17,4) | Apple M5 | 10 (4 super + 6 efficiency) / see About This Mac | 16 GB | 27.3 | Built-in Liquid Retina, 2880x1864 | dev machine (baseline until the second Mac is recorded) |
| Second Mac | TBD | TBD | TBD | TBD | TBD | TBD |

Note: the MacBook Air is fanless, so long profiling runs can throttle. Record whether a measurement was taken cold or after 10 minutes.

## Measurements

| Date | Build | Machine | Scene | Resolution | FPS | Frame ms | Draw calls | Primitives | VRAM | Notes |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 2026-12-25 | editor run, debug, Godot 4.8 | MacBook Air M5 | look_dev (`--bench=8`, orbiting) | 1920x1080 | 119.5 (vsync, 120 Hz panel) / 507 uncapped | 8.37 / 1.97 (worst 18.8 / 7.5) | 201 | 130 k | 87.4 MiB | cold run, plugged in unknown; Compatibility on OpenGL 4.1 over Metal |
| 2026-12-25 | editor run, debug, Forward+ (look v1) | MacBook Air M5 | look_dev v1 (`--bench=8`, orbiting) | 1920x1080 | 129 uncapped | 7.73 (worst 33.0) | 767 | 534 k | 526 MiB | shadow map 4096 (8192 used 656 MiB); SSAO+SSIL+glow on |
| 2026-12-27 | editor run, debug, Forward+ (wp/2.5-views: feet, neck, weight, spray, cameras, test grounds) | MacBook Air M5 | main valley (`--bench=10`, walking circle) | 1920x1080 | 68.9 uncapped | 14.5 (worst 18.7) | 1,653 | 1.14 M | 462 MiB | over the 1,500 draw-call budget: the walking camera now looks 17 deg down (more grass and flowers in view; 1,546 at the old 12 deg); test grounds 3 calls |
| 2026-12-27 | editor run, debug, Forward+ (wp/2.5b-draw-calls) | MacBook Air M5 | main valley (`--bench=10`, walking circle) | 1920x1080 | 69.7 uncapped | 14.4 (worst 18.0) | 1,366 | 1.12 M | 462 MiB | within budget at the 17 deg view: repeated scatter variants share a MultiMesh, flowers cast no shadows; cooled down first; about 55-60 FPS when throttled, old build the same |
| 2026-12-28 | editor run, debug, Forward+ (wp/2.5f-handling: arcade handling, motion blur) | MacBook Air M5 | main valley (`--bench=10`, walking circle) | 1920x1080 | 147.7 uncapped | 6.77 (worst 28.5) | 1,366 | 1.12 M | 334 MiB | cool machine; motion blur is off on foot. Blur at speed (lab high-speed lane, 1080p): GPU 2.29 -> 2.43 ms (+0.13 ms) |
| 2026-12-28 | editor run, debug, Forward+ (wp/2.5h-lights-camera: lamps, camera ring, rock hulls) | MacBook Air M5 | main valley (`--bench=10`, walking circle); night with every beam on | 1920x1080 | 69.9 / night 71.1 uncapped | 14.3 (worst 18.6) / 14.1 | 1,411 / night 1,592 | 1.12 M / 1.25 M | 462 MiB | +45 calls for the lamp meshes; beams add none at night (only the driven one casts shadows); night base 1,596 from the street lamps' shadows, over budget, for the performance pass |
| 2026-12-28 | editor run, debug, Forward+ (wp/2.5i-lights-auto: a beam per headlight, automatic lights) | MacBook Air M5 | main valley (`--bench=10`); night with every beam on; night driving the pickup (two shadowed beams) | 1920x1080 | 70.0 / night 70.2 / driving 68.3-69.3 uncapped | 14.3 (worst 18.3) / 14.3 (worst 17.0) | 1,411 / 1,592 / 1,145-1,197 | 1.12 M / 1.25 M | 462 MiB | the pickup's second shadowed beam costs about 1-2 FPS and 120-170 calls while driving at night; parked vehicles' beams unshadowed |
